import SwiftUI

/// Central namespace for context menu actions used by AllDecksView.
///
/// Each action is split into its own extension file for organization.
public enum AllDecksActions {}

public extension Notification.Name {
    static let allDecksDataDidChange = Notification.Name("AllDecksDataDidChange")
}

// MARK: - Shared helpers
public extension AllDecksActions {
    /// Simple utility to present not-implemented alerts in development.
    static func notImplemented(_ message: String = "") {
        #if DEBUG
        print("[AllDecksActions] Not implemented: \(message)")
        #endif
    }

    /// Post a change notification so views can refresh their data.
    static func notifyDataChanged() {
        NotificationCenter.default.post(name: .allDecksDataDidChange, object: nil)
    }
}

// MARK: - Example action stubs
public extension AllDecksActions {
    /// Stub for a context menu action to rename a deck.
    static func renameDeck() {
        // Implement rename deck logic here
        notImplemented("renameDeck action")
    }

    /// Stub for a context menu action to delete a deck.
    static func deleteDeck() {
        // Implement delete deck logic here
        notImplemented("deleteDeck action")
    }

    /// Stub for a context menu action to share a deck.
    static func shareDeck() {
        // Implement share deck logic here
        notImplemented("shareDeck action")
    }
}

