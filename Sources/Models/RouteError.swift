import Foundation

enum RouteError: LocalizedError {
    case invalidStore
    case failedVerification
    case cannotAccess
    case notFolder
    case cannotOpen

    var errorDescription: String? {
        switch self {
        case .invalidStore:
            return "配置格式异常或记录编号重复。原数据已保留，请先检查备份。"
        case .failedVerification:
            return "保存后无法核对数据。请重新载入并检查配置。"
        case .cannotAccess:
            return "无法访问该位置。请检查磁盘连接和访问权限，或重新授权。"
        case .notFolder:
            return "目标不是可访问的文件夹。"
        case .cannotOpen:
            return "Finder 无法打开该位置，请检查文件夹是否仍然存在。"
        }
    }
}
