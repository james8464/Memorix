import SwiftUI

/// Central namespace for context menu actions used by AllDecksView
public enum AllDecksActions {}

public extension Notification.Name 
{
    static let allDecksDataDidChange = Notification.Name("AllDecksDataDidChange")
}

public extension Notification.Name {
    static let startFlashcardMode = Notification.Name("startFlashcardMode")
}

public extension AllDecksActions 
{
    // utility to print not implemented message in debug
    static func notImplemented(_ message: String = "") 
    {
        #if DEBUG
        print("[AllDecksActions] Not implemented: \(message)")
        #endif
    }

    // posts a notification to refresh deck data
    static func notifyDataChanged()
    {
        NotificationCenter.default.post(name: .allDecksDataDidChange, object: nil)
        // Also clean up any unused media files after changes
        MediaStore.cleanupUnusedMediaInBackground()
    }

    // gets the current user's root folder URL
    static func resolveUserRoot() -> URL? 
    {
        guard let username = UserSession.currentUsername else { return nil }
        return DatabaseManager.userFolderURL(username: username)
    }

    // finds a folder URL by name under the given root directory
    static func findFolderURL(named name: String, under root: URL) -> URL? 
    {
        if root.lastPathComponent == name { return root }
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey]
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else 
        {
            return nil
        }
        for case let url as URL in enumerator 
        {
            if let values = try? url.resourceValues(forKeys: Set(keys)),
               values.isDirectory == true,
               url.lastPathComponent == name 
            {
                return url
            }
        }
        return nil
    }

    // finds a set file URL by matching filename without extension
    static func findSetFileURL(named name: String, under root: URL) -> URL? 
    {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isRegularFileKey]
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else 
        {
            return nil
        }
        for case let url as URL in enumerator 
        {
            if let values = try? url.resourceValues(forKeys: Set(keys)),
               values.isRegularFile == true,
               url.deletingPathExtension().lastPathComponent == name 
            {
                return url
            }
        }
        return nil
    }
}
