import AppKit

@MainActor
final class DragMonitor {
    private let store: FolderStore
    private weak var controller: AppController?
    private var timer: Timer?
    private var panel: NSPanel?
    private var baseline = NSPasteboard(name: .drag).changeCount
    private var shown = false
    private var releaseTime: TimeInterval?

    init(store: FolderStore, controller: AppController) {
        self.store = store
        self.controller = controller
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        hide()
    }

    func start() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func hide() {
        panel?.orderOut(nil)
        panel = nil
    }

    private func tick() {
        guard let controller else { return }
        let board = NSPasteboard(name: .drag)
        if NSEvent.pressedMouseButtons & 1 == 0 {
            baseline = board.changeCount
            shown = false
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
        guard NSEvent.modifierFlags.contains(.command), !controller.busy else { hide(); return }
        if shown {
            if board.types?.contains(.fileURL) != true ||
                CGEventSource.keyState(.combinedSessionState, key: 53) { hide() }
            return
        }
        guard board.changeCount != baseline,
              NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder",
              board.types?.contains(.fileURL) == true, board.pasteboardItems?.isEmpty == false,
              store.loadError == nil, !store.folders.isEmpty else { return }
        shown = true
        controller.dismissToast()
        show(at: NSEvent.mouseLocation, mode: controller.mode)
    }

    private func show(at point: NSPoint, mode: RouteMode) {
        guard let area = NSScreen.screens.first(where: { $0.frame.contains(point) })?.visibleFrame else { return }
        let height = min(CGFloat(store.folders.count) * 72 + 8, area.height - 16)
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
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        let total = CGFloat(store.folders.count) * 72 + 8
        let list = NSView(frame: NSRect(x: 0, y: 0, width: 326, height: total))
        for (index, item) in store.folders.enumerated() {
            let zone = DropZone(item: item, mode: mode)
            zone.frame.origin = NSPoint(x: 8, y: total - CGFloat(index + 1) * 72)
            zone.accept = { [weak self] source, target, action in
                guard let self, self.panel != nil, let controller = self.controller,
                      NSEvent.modifierFlags.contains(.command),
                      !CGEventSource.keyState(.combinedSessionState, key: 53) else { return false }
                return controller.accept(source, target: target, action: action)
            }
            list.addSubview(zone)
        }
        scroll.documentView = list
        scroll.contentView.scroll(to: NSPoint(x: 0, y: total - height))
        window.contentView = scroll
        panel = window
        window.orderFrontRegardless()
        print("[FileRoute] 面板已显示 · " + mode.rawValue)
    }
}
