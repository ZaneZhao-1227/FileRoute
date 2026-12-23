import AppKit
import SwiftUI

@MainActor
final class ToastPresenter: NSObject {
    var onUndo: (() -> Void)?
    private var toast: NSPanel?
    private var dismiss: Task<Void, Never>?

    func hide() {
        dismiss?.cancel()
        dismiss = nil
        toast?.orderOut(nil)
        toast = nil
    }

    @objc private func clickUndo(_ sender: NSButton) {
        print("[FileRoute] 已按下撤销")
        guard let window = sender.window, window === toast, window.isVisible else { return }
        sender.isEnabled = false
        onUndo?()
    }

    func show(_ message: String, canUndo: Bool, warning: Bool = false) {
        hide()
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { return }
        let frame = screen.visibleFrame
        let rect = NSRect(x: frame.midX - 178, y: frame.minY + 30, width: 356, height: 54)
        let window = UndoPanel(contentRect: rect, styleMask: [.nonactivatingPanel, .borderless],
                             backing: .buffered, defer: false)
        window.level = .floating
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let duration: TimeInterval = canUndo ? 4 : (warning ? 6 : 2)
        let end = ProcessInfo.processInfo.systemUptime + duration
        let container = NSView(frame: NSRect(origin: .zero, size: rect.size))
        let content = NSHostingView(rootView:
            HStack(spacing: 10) {
                Image(systemName: warning ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(warning ? Color.orange : Color.green)
                Text(message).lineLimit(warning ? 2 : 1).truncationMode(.middle)
                Spacer(minLength: 0)
                if canUndo {
                    HStack(spacing: 6) {
                        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { _ in
                            let fraction = min(1.0, max(0.0, (end - ProcessInfo.processInfo.systemUptime) / duration))
                            ZStack {
                                Circle().stroke(Color.accentColor.opacity(0.18), lineWidth: 2.5)
                                Circle().trim(from: 0, to: CGFloat(fraction))
                                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                                Image(systemName: "arrow.uturn.backward")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                        }.frame(width: 26, height: 26)
                        Text("撤销").font(.headline)
                    }.foregroundStyle(Color.accentColor).frame(width: 72)
                }
            }.padding(.horizontal, 16).frame(width: 356, height: 54)
                .background(.regularMaterial, in: Capsule())
                .accessibilityHidden(canUndo)
        )
        content.frame = container.bounds
        container.addSubview(content)
        if canUndo {
            let button = FirstClickButton(frame: NSRect(x: 260, y: 4, width: 88, height: 46))
            button.title = ""
            button.isTransparent = true
            button.isBordered = false
            button.setAccessibilityLabel(message + "，撤销移动")
            button.target = self
            button.action = #selector(clickUndo(_:))
            container.addSubview(button)
            window.undoButton = button
        }
        window.isMovable = false
        window.ignoresMouseEvents = !canUndo
        window.contentView = container
        toast = window
        window.orderFrontRegardless()
        dismiss = Task { @MainActor [weak self, weak window] in
            let remaining = max(0, end - ProcessInfo.processInfo.systemUptime)
            try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
            guard !Task.isCancelled, let self, let window, self.toast === window else { return }
            window.orderOut(nil)
            self.toast = nil
        }
    }

}

@MainActor
final class UndoPanel: NSPanel {
    weak var undoButton: NSButton?

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, let button = undoButton, button.isEnabled,
           button.bounds.contains(button.convert(event.locationInWindow, from: nil)) {
            if let action = button.action { _ = button.sendAction(action, to: button.target) }
            return
        }
        super.sendEvent(event)
    }
}

@MainActor
final class FirstClickButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
