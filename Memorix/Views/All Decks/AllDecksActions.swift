import SwiftUI
import AppKit
import Foundation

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
    
    // gets the file URL for a selected set by name
    static func getSetFileURL(for setName: String, username: String?) -> URL?
    {
        guard let root = resolveUserRoot()
        else { return nil }
        return findSetFileURL(named: setName, under: root)
    }
    
    // shares a flashcard set using macOS sharing services
    static func shareSet(_ setName: String, username: String?, from view: NSView? = nil)
    {
        guard let fileURL = getSetFileURL(for: setName, username: username),
              FileManager.default.fileExists(atPath: fileURL.path)
        else
        {
            #if DEBUG
            print("[AllDecksActions] Cannot share: file not found for set \(setName)")
            #endif
            return
        }
        
        DispatchQueue.main.async
        {
            let sharingPicker = NSSharingServicePicker(items: [fileURL])
            if let view = view
            {
                sharingPicker.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
            }
            else if let window = NSApplication.shared.keyWindow,
                    let contentView = window.contentView
            {
                let rect = NSRect(x: window.frame.midX, y: window.frame.midY, width: 0, height: 0)
                sharingPicker.show(relativeTo: rect, of: contentView, preferredEdge: .minY)
            }
        }
    }
    
    // exports a flashcard set to a location chosen by the user
    static func exportSet(_ setName: String, username: String?)
    {
        guard let sourceURL = getSetFileURL(for: setName, username: username),
              FileManager.default.fileExists(atPath: sourceURL.path)
        else
        {
            #if DEBUG
            print("[AllDecksActions] Cannot export: file not found for set \(setName)")
            #endif
            return
        }
        
        DispatchQueue.main.async
        {
            let savePanel = NSSavePanel()
            savePanel.allowedContentTypes = [.json]
            savePanel.nameFieldStringValue = "\(setName).json"
            savePanel.canCreateDirectories = true
            savePanel.title = "Export Flashcard Set"
            
            savePanel.begin { response in
                if response == .OK, let destinationURL = savePanel.url
                {
                    do
                    {
                        try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
                        #if DEBUG
                        print("[AllDecksActions] Exported set to \(destinationURL.path)")
                        #endif
                    }
                    catch
                    {
                        #if DEBUG
                        print("[AllDecksActions] Failed to export: \(error.localizedDescription)")
                        #endif
                    }
                }
            }
        }
    }
    
    // presents password prompt for locking/unlocking an item
    static func promptLockUnlock(itemType: String, itemName: String, username: String?)
    {
        guard let username = username else { return }
        
        let isLocked = ItemLockManager.isLocked(itemType: itemType, itemName: itemName, username: username)
        let title = isLocked ? "Unlock \(itemType == "set" ? "Set" : "Folder")" : "Lock \(itemType == "set" ? "Set" : "Folder")"
        let message = isLocked 
            ? "Enter the password to unlock \"\(itemName)\""
            : "Enter a password to lock \"\(itemName)\""
        
        class WindowBox { var window: NSWindow? }
        let box = WindowBox()
        
        let content = PasswordPromptView(
            title: title,
            message: message,
            isForUnlock: isLocked,
            onConfirm: { password in
            if let w = box.window { w.sheetParent?.endSheet(w); w.close() }
            
            if isLocked
            {
                // Unlock (password already verified in view)
                if ItemLockManager.unlockItem(itemType: itemType, itemName: itemName, password: password, username: username)
                {
                    Sound.success()
                    notifyDataChanged()
                }
                else
                {
                    Sound.error()
                    rr_showInfo(title: "Unlock Failed", message: "Failed to unlock the item. Please try again.")
                }
            }
            else
            {
                // Lock
                if ItemLockManager.lockItem(itemType: itemType, itemName: itemName, password: password, username: username)
                {
                    Sound.success()
                    notifyDataChanged()
                }
                else
                {
                    Sound.error()
                    rr_showInfo(title: "Lock Failed", message: "Failed to lock the item. Please try again.")
                }
            }
        },
        onCancel: {
            if let w = box.window { w.sheetParent?.endSheet(w); w.close() }
        },
        verifyPassword: isLocked ? { password in
            ItemLockManager.verifyPassword(itemType: itemType, itemName: itemName, password: password, username: username)
        } : nil
        )
        
        let hosting = NSHostingController(rootView: content)
        let window = NSWindow(contentViewController: hosting)
        window.title = title
        window.setContentSize(NSSize(width: 400, height: isLocked ? 280 : 360))
        window.styleMask = [NSWindow.StyleMask.titled, NSWindow.StyleMask.closable]
        window.isReleasedWhenClosed = false
        box.window = window
        
        if let key = NSApp.keyWindow
        {
            key.beginSheet(window, completionHandler: nil)
        }
        else
        {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
    
    // locks or unlocks a flashcard set (legacy function - kept for compatibility)
    static func lockSet(_ setName: String, username: String?)
    {
        promptLockUnlock(itemType: "set", itemName: setName, username: username)
    }
    
    // checks if an item is locked and prompts for password if needed
    static func requireUnlockIfLocked(itemType: String, itemName: String, username: String?, onUnlocked: @escaping () -> Void)
    {
        guard let username = username else { return }
        
        if !ItemLockManager.isLocked(itemType: itemType, itemName: itemName, username: username)
        {
            // Not locked, proceed directly
            onUnlocked()
            return
        }
        
        // Item is locked, show password prompt
        class WindowBox { var window: NSWindow? }
        let box = WindowBox()
        
        let content = PasswordPromptView(
            title: "Unlock Required",
            message: "This \(itemType == "set" ? "set" : "folder") is locked. Enter the password to continue.",
            isForUnlock: true,
            onConfirm: { password in
                if let w = box.window { w.sheetParent?.endSheet(w); w.close() }
                
                // Password already verified in the view, just execute the callback
                Sound.success()
                onUnlocked()
            },
            onCancel: {
                if let w = box.window { w.sheetParent?.endSheet(w); w.close() }
            },
            verifyPassword: { password in
                ItemLockManager.verifyPassword(itemType: itemType, itemName: itemName, password: password, username: username)
            }
        )
        
        let hosting = NSHostingController(rootView: content)
        let window = NSWindow(contentViewController: hosting)
        window.title = "Unlock Required"
        window.setContentSize(NSSize(width: 400, height: 280))
        window.styleMask = [NSWindow.StyleMask.titled, NSWindow.StyleMask.closable]
        window.isReleasedWhenClosed = false
        box.window = window
        
        if let key = NSApp.keyWindow
        {
            key.beginSheet(window, completionHandler: nil)
        }
        else
        {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
