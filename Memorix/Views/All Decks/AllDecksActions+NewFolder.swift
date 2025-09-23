import SwiftUI

extension AllDecksActions {
    /// Create a new folder inside the provided folder node.
    static func newFolder(in node: Node) {
        guard case .folder = node else {
            notImplemented("newFolder can only be used on folders")
            return
        }
        // TODO: Implement folder creation logic and persistence
        notImplemented("Create new folder in \(node)")
    }
}
