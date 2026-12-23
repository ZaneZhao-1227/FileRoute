import SwiftUI
import AppKit

@MainActor
final class DropZone: NSView {
    let item: FolderItem
    let mode: RouteMode
    let host: NSHostingView<TargetCard>
    var accept: (([URL], FolderItem, RouteMode) -> Bool)?
    private var inside = false

    init(item: FolderItem, mode: RouteMode) {
        self.item = item
        self.mode = mode
        host = NSHostingView(rootView: TargetCard(item: item, mode: mode, active: false))
        super.init(frame: NSRect(x: 0, y: 0, width: 310, height: 64))
        host.frame = bounds
        addSubview(host)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) { nil }

    private var lastMessage = ""

    private func trace(_ text: String) {
        guard lastMessage != text else { return }
        lastMessage = text
        print("[FileRoute] " + text)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    private func operation(for sender: NSDraggingInfo) -> NSDragOperation {
        guard item.status == .available else {
            trace("目录不可用 · " + item.status.rawValue)
            return []
        }
        guard NSEvent.modifierFlags.contains(.command) else {
            trace("未检测到 Command")
            return []
        }
        let board = sender.draggingPasteboard
        guard board.types?.contains(.fileURL) == true, board.pasteboardItems?.isEmpty == false else {
            trace("需要文件 URL")
            return []
        }
        let point = convert(sender.draggingLocation, from: nil)
        guard NSBezierPath(roundedRect: bounds, xRadius: 18, yRadius: 18).contains(point) else {
            trace("指针在卡片外")
            return []
        }
        let mask = sender.draggingSourceOperationMask
        let description = "mask=" + String(mask.rawValue) + " · " + mode.rawValue
        if mask.contains(.generic) {
            trace("允许通用拖放 · " + description)
            return .generic
        }
        if mask.contains(mode.operation) {
            trace("允许拖放 · " + description)
            return mode.operation
        }
        trace("来源未提供兼容操作 · " + description)
        return []
    }

    private func highlight(_ on: Bool) {
        guard inside != on else { return }
        inside = on
        host.rootView = TargetCard(item: item, mode: mode, active: on)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        trace("进入卡片")
        return draggingUpdated(sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        let result = operation(for: sender)
        highlight(!result.isEmpty)
        return result
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { highlight(false) }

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
            trace("投放失败 · 无法读取文件 URL")
            return false
        }
        let accepted = accept?(urls, item, mode) ?? false
        trace(accepted ? "已接收投放" : "投放未被接收")
        return accepted
    }
}
