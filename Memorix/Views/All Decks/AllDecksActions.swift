import SwiftUI

/// Central namespace for context menu actions used by AllDecksView
public enum AllDecksActions {}

public extension Notification.Name
{
    static let allDecksDataDidChange = Notification.Name(
        "AllDecksDataDidChange"
    )
}

public extension Notification.Name
{
    static let startFlashcardMode = Notification.Name(
        "startFlashcardMode"
    )
}

public extension AllDecksActions
{
    // prints a not implemented message in debug builds
    static func notImplemented(_ message: String = "")
    {
        #if DEBUG
        print("[AllDecksActions] Not implemented: \(message)")
        #endif
    }

    // posts a notification to refresh deck data and cleans unused media
    static func notifyDataChanged()
    {
        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: .allDecksDataDidChange,
                object: nil
            )
        }
        // Perform any heavy cleanup work off the main thread
        DispatchQueue.global(qos: .utility).async {
            MediaStore.cleanupUnusedMediaInBackground()
        }
    }

    // gets the current user's root folder url
    static func resolveUserRoot() -> URL?
    {
        return UserSession.getCurrentUserRoot()
    }

    // finds a folder url by name under the given root directory
    static func findFolderURL(named name: String, under root: URL) -> URL?
    {
        if root.lastPathComponent == name { return root }
        let _fm = FileManager.default
        let _keys: [URLResourceKey] = [.isDirectoryKey]
        guard let _enumerator = _fm.enumerator(
            at: root,
            includingPropertiesForKeys: _keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else
        {
            return nil
        }
        for case let _url as URL in _enumerator
        {
            if let _values = try? _url.resourceValues(forKeys: Set(_keys)),
               _values.isDirectory == true,
               _url.lastPathComponent == name
            {
                return _url
            }
        }
        return nil
    }

    // finds a set file url by matching filename without extension
    static func findSetFileURL(named name: String, under root: URL) -> URL?
    {
        let _fm = FileManager.default
        let _keys: [URLResourceKey] = [.isRegularFileKey]
        guard let _enumerator = _fm.enumerator(
            at: root,
            includingPropertiesForKeys: _keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else
        {
            return nil
        }
        for case let _url as URL in _enumerator
        {
            if let _values = try? _url.resourceValues(forKeys: Set(_keys)),
               _values.isRegularFile == true,
               _url.deletingPathExtension().lastPathComponent == name
            {
                return _url
            }
        }
        return nil
    }
}
