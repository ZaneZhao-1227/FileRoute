import AppKit
import QuartzCore

@MainActor
final class DragMonitor {
    private let store: FolderStore
    private weak var controller: AppController?
    private var timer: Timer?
    private var panel: NSPanel?
    private var retiring: NSPanel?
    private var accepted = false
    private var baseline = NSPasteboard(name: .drag).changeCount
    private var mouseMonitor: Any?
    private var tracking = false
    private var blockedUntilMouseUp = false
    private var lastProbe: TimeInterval = 0
    private var releaseTime: TimeInterval?

    init(store: FolderStore, controller: AppController) {
        self.store = store
        self.controller = controller
    }

    func stop() {
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
        mouseMonitor = nil
        timer?.invalidate()
        timer = nil
        tracking = false
        blockedUntilMouseUp = false
        releaseTime = nil
        hide()
        retiring?.orderOut(nil)
        retiring = nil
    }

    func start() {
        guard timer == nil else { return }
        baseline = NSPasteboard(name: .drag).changeCount
        schedule(tracking: false)
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self, self.timer != nil else { return }
                if event.type == .leftMouseDragged {
                    guard self.panel == nil, !self.blockedUntilMouseUp,
                          NSEvent.modifierFlags.contains(.command),
                          CACurrentMediaTime() - self.lastProbe >= 1.0 / 120.0 else { return }
                }
                self.tick()
            }
        }
    }

    private func schedule(tracking active: Bool) {
        if timer != nil && tracking == active { return }
        timer?.invalidate()
        tracking = active
        let interval: TimeInterval = active ? 1.0 / 90.0 : 0.05
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func hide() {
        guard let window = panel else { return }
        panel = nil
        retiring?.orderOut(nil)
        retiring = window
        window.ignoresMouseEvents = true
        let duration = accepted ? RouteMotion.dropSeconds : RouteMotion.cancelSeconds
        if accepted && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
           let layer = window.contentView?.layer {
            let scale = CABasicAnimation(keyPath: "transform.scale")
            scale.fromValue = 1.0
            scale.toValue = 0.965
            scale.duration = duration
            let center = CABasicAnimation(keyPath: "position")
            let x = layer.bounds.midX - layer.anchorPoint.x * layer.bounds.width
            let y = layer.bounds.midY - layer.anchorPoint.y * layer.bounds.height
            center.fromValue = NSValue(point: layer.position)
            center.toValue = NSValue(point: CGPoint(x: layer.position.x + 0.035 * x,
                                                    y: layer.position.y + 0.035 * y))
            center.duration = duration
            let shrink = CAAnimationGroup()
            shrink.animations = [scale, center]
            shrink.duration = duration
            shrink.fillMode = .forwards
            shrink.isRemovedOnCompletion = false
            layer.add(shrink, forKey: "drop")
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().alphaValue = 0
        } completionHandler: { [weak self, weak window] in
            Task { @MainActor in
                guard let self, let window, self.retiring === window else { return }
                window.orderOut(nil)
                self.retiring = nil
            }
        }
    }

    private func tick() {
        guard let controller else { return }
        let down = NSEvent.pressedMouseButtons & 1 != 0
        if !down {
            schedule(tracking: false)
            baseline = NSPasteboard(name: .drag).changeCount
            blockedUntilMouseUp = false
            if panel != nil {
                let now = ProcessInfo.processInfo.systemUptime
                if let releaseTime {
                    if now - releaseTime > 0.18 { hide() }
                } else { releaseTime = now }
            }
            return
        }
        if releaseTime != nil { hide() }
        releaseTime = nil
        if blockedUntilMouseUp { return }
        lastProbe = CACurrentMediaTime()
        if !tracking {
            guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder" else { return }
            schedule(tracking: true)
        }
        if CGEventSource.keyState(.combinedSessionState, key: 53) {
            blockedUntilMouseUp = true
            schedule(tracking: false)
            hide()
            return
        }
        guard NSEvent.modifierFlags.contains(.command), !controller.busy else {
            hide()
            return
        }
        let board = NSPasteboard(name: .drag)
        if panel != nil {
            if board.types?.contains(.fileURL) != true { hide() }
            return
        }
        guard board.changeCount != baseline,
              NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder",
              board.types?.contains(.fileURL) == true, board.pasteboardItems?.isEmpty == false,
              store.loadError == nil, !store.folders.isEmpty else { return }
        controller.dismissToast()
        show(at: NSEvent.mouseLocation, mode: controller.mode)
    }

    private func show(at point: NSPoint, mode: RouteMode) {
        guard let area = NSScreen.screens.first(where: { $0.frame.contains(point) })?.visibleFrame else { return }
        let total = CGFloat(store.folders.count) * 72 + 8
        let height = min(total, area.height - 16)
        let x = point.x - 350 >= area.minX ? point.x - 350 : point.x + 24
        let rect = NSRect(x: max(area.minX, min(x, area.maxX - 326)),
                          y: max(area.minY + 8, min(point.y - height / 2, area.maxY - height - 8)),
                          width: 326, height: height)
        let window = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        window.level = .floating
        window.ignoresMouseEvents = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let scroll = NSScrollView(frame: NSRect(origin: .zero, size: rect.size))
        scroll.wantsLayer = true
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        let list = NSView(frame: NSRect(x: 0, y: 0, width: 326, height: total))
        let rail = SelectionRail(frame: list.bounds)
        for (index, item) in store.folders.enumerated() {
            let zone = DropZone(item: item, mode: mode)
            zone.rail = rail
            zone.frame.origin = NSPoint(x: 8, y: total - CGFloat(index + 1) * 72)
            zone.accept = { [weak self, weak window] source, target, action in
                guard let self, let window, self.panel === window,
                      !self.accepted, !self.blockedUntilMouseUp, let controller = self.controller,
                      NSEvent.modifierFlags.contains(.command),
                      !CGEventSource.keyState(.combinedSessionState, key: 53) else { return false }
                let result = controller.accept(source, target: target, action: action)
                self.accepted = result
                return result
            }
            list.addSubview(zone)
        }
        list.addSubview(rail)
        scroll.documentView = list
        scroll.contentView.scroll(to: NSPoint(x: 0, y: total - height))
        window.contentView = scroll
        retiring?.orderOut(nil)
        retiring = nil
        accepted = false
        panel = window
        window.orderFrontRegardless()
    }
}
