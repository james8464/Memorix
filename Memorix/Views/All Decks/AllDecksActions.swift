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
        Task { @MainActor in
            NotificationCenter.default.post(name: .allDecksDataDidChange, object: nil)
        }
    }

    /// Resolve the current user's root folder inside Application Support/appData
    static func resolveUserRoot() -> URL? {
        guard let username = UserSession.currentUsername else { return nil }
        return DatabaseManager.userFolderURL(username: username)
    }

    /// Recursively find a folder URL by name under the given root.
    static func findFolderURL(named name: String, under root: URL) -> URL? {
        if root.lastPathComponent == name { return root }
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isDirectoryKey]
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return nil
        }
        for case let url as URL in enumerator {
            if let values = try? url.resourceValues(forKeys: keys),
               values.isDirectory == true,
               url.lastPathComponent == name {
                return url
            }
        }
        return nil
    }

    /// Recursively find a set file URL by matching the filename without its extension.
    static func findSetFileURL(named name: String, under root: URL) -> URL? {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isRegularFileKey]
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return nil
        }
        for case let url as URL in enumerator {
            if let values = try? url.resourceValues(forKeys: keys),
               values.isRegularFile == true {
                if url.deletingPathExtension().lastPathComponent == name {
                    return url
                }
            }
        }
        return nil
    }
}
