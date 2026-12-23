import Foundation

struct FolderRecord: Codable, Equatable, Identifiable {
    let id: UUID
    var bookmark: Data
    var customName: String?
    var lastKnownName: String
    var lastKnownPath: String?

    init(bookmark: Data, name: String) {
        id = UUID()
        self.bookmark = bookmark
        customName = nil
        lastKnownName = name
        lastKnownPath = nil
    }
}

enum FolderStatus: String {
    case available = "可用"
    case unavailable = "位置不可用"
    case permissionDenied = "需要授权"
    case readOnly = "只读"
}

struct FolderItem: Identifiable {
    var record: FolderRecord
    var url: URL?
    var status: FolderStatus = .unavailable
    var resourceID: NSObject?
    var needsRenewal = false

    var id: UUID { record.id }

    var displayName: String {
        record.customName ?? record.lastKnownName
    }

    var canOpen: Bool {
        url != nil && (status == .available || status == .readOnly)
    }
}
