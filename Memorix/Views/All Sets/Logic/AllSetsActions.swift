import SwiftUI
import AppKit
import Foundation

public enum AllSetsActions {}

public extension Notification.Name
{
    static let allSetsDataDidChange = Notification.Name("AllSetsDataDidChange")
    static let startFlashcardMode = Notification.Name("startFlashcardMode")
    static let startQuizMode = Notification.Name("startQuizMode")
    static let startBlocksMode = Notification.Name("startBlocksMode")
    static let startTicTacToeMode = Notification.Name("startTicTacToeMode")
    static let startMemoryLadderMode = Notification.Name("startMemoryLadderMode")
}

public extension AllSetsActions
{
    // placeholder for unimplemented functionality
    static func notImplemented(_ message: String = "")
    {
    }

    // posts notification that all sets data has changed
    static func notifyDataChanged()
    {
        DispatchQueue.main.async
        {
            NotificationCenter.default.post(name: .allSetsDataDidChange, object: nil)
        }
        // perform any heavy cleanup work off the main thread
        DispatchQueue.global(qos: .utility).async
        {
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
        if root.lastPathComponent == name
        {
            return root
        }
        let _fm = FileManager.default
        let _keys: [URLResourceKey] = [.isDirectoryKey]
        guard let _enumerator = _fm.enumerator(at: root, includingPropertiesForKeys: _keys, options: [.skipsHiddenFiles, .skipsPackageDescendants]) else
        {
            return nil
        }
        for case let _url as URL in _enumerator
        {
            var _values: URLResourceValues? = nil
            do
            {
                _values = try _url.resourceValues(forKeys: Set(_keys))
            }
            catch
            {
                // do nothing
            }
            if let _values = _values, _values.isDirectory == true, _url.lastPathComponent == name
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
        guard let _enumerator = _fm.enumerator(at: root, includingPropertiesForKeys: _keys, options: [.skipsHiddenFiles, .skipsPackageDescendants]) else
        {
            return nil
        }
        for case let _url as URL in _enumerator
        {
            var _values: URLResourceValues? = nil
            do
            {
                _values = try _url.resourceValues(forKeys: Set(_keys))
            }
            catch
            {
            }
            if let _values = _values, _values.isRegularFile == true, _url.deletingPathExtension().lastPathComponent == name
            {
                return _url
            }
        }
        return nil
    }
    
    // gets the file URL for a selected set by name
    static func getSetFileURL(for setName: String, username: String?) -> URL?
    {
        guard let _root = resolveUserRoot()
        else
        {
            return nil
        }
        return findSetFileURL(named: setName, under: _root)
    }
    
    // shares a flashcard set using macOS sharing services
    static func shareSet(_ setName: String, username: String?, from view: NSView? = nil) //OBJECTIVE FS-4.3
    {
        guard let _fileURL = getSetFileURL(for: setName, username: username), FileManager.default.fileExists(atPath: _fileURL.path)
        else
        {
            return
        }
        
        DispatchQueue.main.async
        {
            let _sharingPicker = NSSharingServicePicker(items: [_fileURL])
            if let _view = view
            {
                _sharingPicker.show(relativeTo: _view.bounds, of: _view, preferredEdge: .minY)
            }
            else if let _window = NSApplication.shared.keyWindow, let _contentView = _window.contentView
            {
                let _rect = NSRect(x: _window.frame.midX, y: _window.frame.midY, width: 0, height: 0)
                _sharingPicker.show(relativeTo: _rect, of: _contentView, preferredEdge: .minY)
            }
        }
    }
    
    // exports a flashcard set to a location chosen by the user
    static func exportSet(_ setName: String, username: String?) //OBJECTIVE FS-4.2
    {
        guard let _sourceURL = getSetFileURL(for: setName, username: username), FileManager.default.fileExists(atPath: _sourceURL.path)
        else
        {
            return
        }
        
        DispatchQueue.main.async
        {
            // configure save panel for json export
            let _savePanel = NSSavePanel()
            _savePanel.allowedContentTypes = [.json]
            _savePanel.nameFieldStringValue = "\(setName).json"
            _savePanel.canCreateDirectories = true
            _savePanel.title = "Export Flashcard Set"

            _savePanel.begin
            { _response in
                if _response == .OK, let _destinationURL = _savePanel.url
                {
                    do
                    {
                        try FileManager.default.copyItem(at: _sourceURL, to: _destinationURL)
                    }
                    catch
                    {
                    }
                }
            }
        }
    }
    
    // presents password prompt for locking/unlocking an item
    static func promptLockUnlock(itemType: String, itemName: String, username: String?) //OBJECTIVE FS-3.3
    {
        guard let _username = username else
        {
            return
        }

        // determine if item is currently locked
        let _isLocked = ItemLockManager.isLocked(itemType: itemType, itemName: itemName, username: _username)
        let _itemTypeName: String
        if itemType == "set"
        {
            _itemTypeName = "Set"
        }
        else
        {
            _itemTypeName = "Folder"
        }

        let _title: String
        if _isLocked
        {
            _title = "Unlock \(_itemTypeName)"
        }
        else
        {
            _title = "Lock \(_itemTypeName)"
        }

        let _message: String
        if _isLocked
        {
            _message = "Enter the password to unlock \"\(itemName)\""
        }
        else
        {
            _message = "Enter a password to lock \"\(itemName)\""
        }

        let _verifyPassword: ((String) -> Bool)?
        if _isLocked
        {
            _verifyPassword =
            { _password in
                ItemLockManager.verifyPassword(itemType: itemType, itemName: itemName, password: _password, username: _username)
            }
        }
        else
        {
            _verifyPassword = nil
        }

        // create window container for modal dialogue
        class WindowBox { var window: NSWindow? }
        let _box = WindowBox()

        // create password prompt view with handlers
        let _content = PasswordPromptView(title: _title, message: _message, isForUnlock: _isLocked, onConfirm:
        { _password in
                if let _w = _box.window
                {
                    _w.sheetParent?.endSheet(_w)
                    _w.close()
                }

                if _isLocked
                {
                    // unlock password already verified in view
                    if ItemLockManager.unlockItem(itemType: itemType, itemName: itemName, password: _password, username: _username)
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
                    if ItemLockManager.lockItem(itemType: itemType, itemName: itemName, password: _password, username: _username)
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
            }, onCancel:
            {
                if let _w = _box.window
                {
                    _w.sheetParent?.endSheet(_w)
                    _w.close()
                }
            }, verifyPassword: _verifyPassword
        )

        // create and configure modal window
        let _hosting = NSHostingController(rootView: _content)
        let _window = NSWindow(contentViewController: _hosting)
        _window.title = _title
        let _windowHeight: CGFloat
        if _isLocked
        {
            _windowHeight = 280
        }
        else
        {
            _windowHeight = 360
        }
        _window.setContentSize(NSSize(width: 400, height: _windowHeight))
        _window.styleMask = [NSWindow.StyleMask.titled, NSWindow.StyleMask.closable]
        _window.isReleasedWhenClosed = false
        _box.window = _window

        // display window as modal sheet or standalone
        if let _key = NSApp.keyWindow
        {
            _key.beginSheet(_window, completionHandler: nil)
        }
        else
        {
            _window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
    
    // locks or unlocks a flashcard set (legacy function - kept for compatibility)
    static func lockSet(_ setName: String, username: String?)
    {
        promptLockUnlock(itemType: "set", itemName: setName, username: username)
    }
    
    // checks if an item is locked and prompts for password if needed
    static func requireUnlockIfLocked(itemType: String, itemName: String, username: String?, onUnlocked: @escaping () -> Void) //OBJECTIVE FS-3.3
    {
        guard let _username = username else
        {
            return
        }
        
        if !ItemLockManager.isLocked(itemType: itemType, itemName: itemName, username: _username)
        {
            // not locked, proceed directly
            onUnlocked()
            return
        }
        
        // item is locked, show password prompt
        class WindowBox { var window: NSWindow? }
        let _box = WindowBox()
        
        let _itemLabel: String
        if itemType == "set"
        {
            _itemLabel = "set"
        }
        else
        {
            _itemLabel = "folder"
        }
        let _message = "This \(_itemLabel) is locked. Enter the password to continue."
        let _content = PasswordPromptView(title: "Unlock Required", message: _message, isForUnlock: true, onConfirm:
        { _password in
                if let _w = _box.window
                {
                    _w.sheetParent?.endSheet(_w)
                    _w.close()
                }
                
                Sound.success()
                onUnlocked()
            }, onCancel:
            {
                if let _w = _box.window
                {
                    _w.sheetParent?.endSheet(_w)
                    _w.close()
                }
            }, verifyPassword:
            { _password in
                ItemLockManager.verifyPassword(itemType: itemType, itemName: itemName, password: _password, username: _username)
            }
        )
        
        let _hosting = NSHostingController(rootView: _content)
        let _window = NSWindow(contentViewController: _hosting)
        _window.title = "Unlock Required"
        _window.setContentSize(NSSize(width: 400, height: 280))
        _window.styleMask = [NSWindow.StyleMask.titled, NSWindow.StyleMask.closable]
        _window.isReleasedWhenClosed = false
        _box.window = _window
        
        if let _key = NSApp.keyWindow
        {
            _key.beginSheet(_window, completionHandler: nil)
        }
        else
        {
            _window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
