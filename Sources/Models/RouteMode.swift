import AppKit

enum RouteMode: String, CaseIterable {
    case copy = "复制"
    case move = "移动"

    var operation: NSDragOperation { self == .copy ? .copy : .move }
}
