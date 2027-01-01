import SwiftUI
import AppKit
import QuartzCore

@MainActor
final class DropZone: NSView {
    let item: FolderItem
    let mode: RouteMode
    let host: NSHostingView<TargetCard>
    var accept: (([URL], FolderItem, RouteMode) -> Bool)?
    let light: CardLight
    weak var rail: SelectionRail?

    init(item: FolderItem, mode: RouteMode) {
        self.item = item
        self.mode = mode
        let light = CardLight()
        self.light = light
        host = NSHostingView(rootView: TargetCard(item: item, mode: mode, light: light))
        super.init(frame: NSRect(x: 0, y: 0, width: 310, height: 64))
        host.frame = bounds
        addSubview(host)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    private func operation(for sender: NSDraggingInfo) -> NSDragOperation {
        guard item.status == .available, NSEvent.modifierFlags.contains(.command) else { return [] }
        let board = sender.draggingPasteboard
        guard board.types?.contains(.fileURL) == true, board.pasteboardItems?.isEmpty == false else {
            return []
        }
        let point = convert(sender.draggingLocation, from: nil)
        guard NSBezierPath(roundedRect: bounds, xRadius: 18, yRadius: 18).contains(point) else {
            return []
        }
        let mask = sender.draggingSourceOperationMask
        if mask.contains(.generic) { return .generic }
        return mask.contains(mode.operation) ? mode.operation : []
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        draggingUpdated(sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        let result = operation(for: sender)
        if result.isEmpty {
            rail?.clear(self)
        } else {
            let point = convert(sender.draggingLocation, from: nil)
            let next = UnitPoint(x: point.x / bounds.width, y: 1 - point.y / bounds.height)
            if abs(next.x - light.pointer.x) * bounds.width >= 1 ||
                abs(next.y - light.pointer.y) * bounds.height >= 1 {
                light.pointer = next
            }
            if !light.active { light.contact = next }
            rail?.select(self)
        }
        return result
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { rail?.clear(self) }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        !operation(for: sender).isEmpty
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard !operation(for: sender).isEmpty else { return false }
        guard let urls = sender.draggingPasteboard.readObjects(
                forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]
              ) as? [URL], !urls.isEmpty,
              urls.count == sender.draggingPasteboard.pasteboardItems?.count,
              urls.allSatisfy({ $0.isFileURL }) else {
            return false
        }
        return accept?(urls, item, mode) ?? false
    }
}

@MainActor
final class SelectionRail: NSView {
    private weak var owner: DropZone?
    private let rim = CAShapeLayer()
    private var lastExit = -Double.infinity

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        setAccessibilityElement(false)
        rim.bounds = NSRect(x: 0, y: 0, width: 310, height: 64)
        rim.path = CGPath(roundedRect: rim.bounds.insetBy(dx: 1, dy: 1),
                          cornerWidth: 17, cornerHeight: 17, transform: nil)
        rim.fillColor = nil
        rim.opacity = 0
        layer?.addSublayer(rim)
    }

    required init?(coder: NSCoder) { nil }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func select(_ zone: DropZone) {
        guard owner !== zone else { return }
        let now = CACurrentMediaTime()
        let glide = owner != nil || now - lastExit < 0.20
        owner?.light.releaseContact()
        owner = zone
        zone.light.active = true
        let from = rim.presentation()?.position ?? rim.position
        let to = CGPoint(x: zone.frame.midX, y: zone.frame.midY)
        let strong = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        rim.strokeColor = (strong ? NSColor.labelColor : NSColor.controlAccentColor).cgColor
        rim.lineWidth = strong ? 3 : 2
        rim.contentsScale = window?.backingScaleFactor ?? 2
        rim.position = to
        rim.opacity = 1
        rim.removeAnimation(forKey: "fade")
        rim.removeAnimation(forKey: "slide")
        if glide && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let move = CABasicAnimation(keyPath: "position")
            move.fromValue = NSValue(point: from)
            move.toValue = NSValue(point: to)
            move.duration = RouteMotion.glideSeconds
            move.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            rim.add(move, forKey: "slide")
        }
        CATransaction.commit()
    }

    func clear(_ zone: DropZone) {
        guard owner === zone else { return }
        owner = nil
        zone.light.releaseContact()
        lastExit = CACurrentMediaTime()
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.09)
        rim.opacity = 0
        CATransaction.commit()
    }
}
