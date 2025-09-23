import SwiftUI

extension AllDecksActions {
    /// Create a new flashcard set inside the provided folder node.
    static func newFlashcardSet(in node: Node) {
        guard case .folder = node else {
            notImplemented("newFlashcardSet can only be used on folders")
            return
        }
        // TODO: Implement new flashcard set creation logic and persistence
        notImplemented("Create new flashcard set in \(node)")
    }
}
