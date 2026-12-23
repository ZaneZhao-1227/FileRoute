import Foundation

@MainActor
final class ScopedAccess {
    private var held: [URL] = []

    func replace(with urls: [URL]) {
        let next = urls.filter { $0.startAccessingSecurityScopedResource() }
        release()
        held = next
    }

    func release() {
        for url in held { url.stopAccessingSecurityScopedResource() }
        held.removeAll()
    }
}
