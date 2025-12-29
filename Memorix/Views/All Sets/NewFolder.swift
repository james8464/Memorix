// humanised

import SwiftUI
import Foundation
import SQLite3
import AppKit

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension AllSetsActions
{
    static func newFolder(in node: Node)
    {
        let _presentPrompt: () -> Void =
        {
            let _alert = NSAlert()
            _alert.alertStyle = .informational
            _alert.messageText = "New Folder"
            _alert.informativeText = "Enter a name for the new folder"
            _alert.addButton(withTitle: "Create")
            _alert.addButton(withTitle: "Cancel")
            let _textField = NSTextField(string: "New Folder")
            _textField.frame = NSRect(x: 0, y: 0, width: 260, height: 24)
            _alert.accessoryView = _textField
            NSApp.activate(ignoringOtherApps: true)
            let _response = _alert.runModal()
            if _response == .alertFirstButtonReturn
            {
                let _name = _textField.stringValue
                createFolder(named: _name, in: node)
            }
        }
        if Thread.isMainThread
        {
            _presentPrompt()
        }
        else
        {
            DispatchQueue.main.async
            {
                _presentPrompt()
            }
        }
    }

    static func createFolder(named enteredName: String, in node: Node)
    {
        if !Thread.isMainThread
        {
            DispatchQueue.main.async
            {
                AllSetsActions.createFolder(named: enteredName, in: node)
            }
            return
        }
        guard let root = UserSession.getCurrentUserRoot() else
        {
            return
        }
        let parentURL: URL
        switch node
        {
        case .folder(let folder):
            guard let url = nf_findFolderURL(named: folder.name, under: root) else
            {
                return
            }
            parentURL = url
        case .set(let set):
            guard let setURL = nf_findSetFileURL(named: set.name, under: root) else
            {
                return
            }
            parentURL = setURL.deletingLastPathComponent()
        }
        let name = enteredName.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        if !nf_isValidFolderName(name)
        {
            Sound.error()
            nf_showInfo(title: "Invalid Name", message: "Please enter a valid folder name Names cannot be empty, '.', '..', or contain '/' or ':'")
            return
        }
        let newURL = parentURL.appendingPathComponent(name, isDirectory: true)
        let fm = FileManager.default
        var isDir: ObjCBool = false
        if fm.fileExists(atPath: newURL.path, isDirectory: &isDir)
        {
            Sound.error()
            nf_showInfo(title: "Name Taken", message: "A folder named '\(name)' already exists in this location")
            return
        }
        do
        {
            try fm.createDirectory(at: newURL, withIntermediateDirectories: true)
        }
        catch
        {
            return
        }
        guard let username = UserSession.currentUsername else
        {
            return
        }
        nf_dbInsertFolder(at: newURL, underRoot: root, username: username)
        AllSetsActions.notifyDataChanged()
    }

    // finds a folder URL by name under a root
    private static func nf_findFolderURL(named name: String, under root: URL) -> URL?
    {
        if root.lastPathComponent == name
        {
            return root
        }
        let _fm = FileManager.default
        let _keys: Set<URLResourceKey> = [.isDirectoryKey]
        guard let _enumerator = _fm.enumerator(at: root, includingPropertiesForKeys: Array(_keys), options: [.skipsHiddenFiles, .skipsPackageDescendants]) else
        {
            return nil
        }
        for case let _url as URL in _enumerator
        {
            var _values: URLResourceValues? = nil
            do
            {
                _values = try _url.resourceValues(forKeys: _keys)
            }
            catch
            {
            }
            if let _values = _values
            {
                if _values.isDirectory == true && _url.lastPathComponent == name
                {
                    return _url
                }
            }
        }
        return nil
    }

    // finds a set file URL by name under a root
    private static func nf_findSetFileURL(named name: String, under root: URL) -> URL?
    {
        let _fm = FileManager.default
        let _keys: Set<URLResourceKey> = [.isRegularFileKey]
        guard let _enumerator = _fm.enumerator(at: root, includingPropertiesForKeys: Array(_keys), options: [.skipsHiddenFiles, .skipsPackageDescendants]) else
        {
            return nil
        }
        for case let _url as URL in _enumerator
        {
            var _values: URLResourceValues? = nil
            do
            {
                _values = try _url.resourceValues(forKeys: _keys)
            }
            catch
            {
            }
            if let _values = _values
            {
                if _values.isRegularFile == true
                {
                    if _url.deletingPathExtension().lastPathComponent == name
                    {
                        return _url
                    }
                }
            }
        }
        return nil
    }

    // checks if a folder name is valid
    private static func nf_isValidFolderName(_ name: String) -> Bool
    {
        let _trimmed = name.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        if _trimmed.isEmpty
        {
            return false
        }
        if _trimmed.contains("/")
        {
            return false
        }
        if _trimmed.contains(":")
        {
            return false
        }
        if _trimmed == "."
        {
            return false
        }
        if _trimmed == ".."
        {
            return false
        }
        return true
    }

    // shows an info alert to the user
    @discardableResult
    private static func nf_showInfo(title: String, message: String) -> NSApplication.ModalResponse
    {
        let _alert = NSAlert()
        _alert.alertStyle = .informational
        _alert.messageText = title
        _alert.informativeText = message
        _alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        return _alert.runModal()
    }

    // inserts a folder into the database
    private static func nf_dbInsertFolder(at url: URL, underRoot root: URL, username: String)
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            return
        }
        defer
        {
            if let _db = _db
            {
                sqlite3_close(_db)
            }
        }
        guard let _userId = nf_dbUserId(for: username, db: _db) else
        {
            return
        }
        let _rootPath: String = root.path.hasSuffix("/") ? root.path : root.path + "/"
        let _rel = url.path.replacingOccurrences(of: _rootPath, with: "")
        let _components = _rel.split(separator: "/").map { String($0) }
        if _components.isEmpty
        {
            return
        }
        var _parentId: Int? = nil
        for _name in _components
        {
            if _name.isEmpty
            {
                continue
            }
            guard let _id = nf_dbFindOrCreateFolder(userId: _userId, parentId: _parentId, name: _name, db: _db) else
            {
                return
            }
            _parentId = _id
        }
    }

    // gets the user id from the database
    private static func nf_dbUserId(for username: String, db: OpaquePointer?) -> Int?
    {
        let _sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return nil
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }
        sqlite3_bind_text(_stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            return Int(sqlite3_column_int64(_stmt, 0))
        }
        return nil
    }

    // finds or creates a folder row in the database
    private static func nf_dbFindOrCreateFolder(userId: Int, parentId: Int?, name: String, db: OpaquePointer?) -> Int?
    {
        let _selectSQL: String
        if parentId == nil
        {
            _selectSQL = "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;"
        }
        else
        {
            _selectSQL = "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
        }
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _selectSQL, -1, &_stmt, nil) == SQLITE_OK else
        {
            return nil
        }
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
        if let _pid = parentId
        {
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(_pid))
            sqlite3_bind_text(_stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        }
        else
        {
            sqlite3_bind_text(_stmt, 2, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        }
        var _foundId: Int? = nil
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            _foundId = Int(sqlite3_column_int64(_stmt, 0))
        }
        sqlite3_finalize(_stmt)
        if let _id = _foundId
        {
            return _id
        }

        let _nextFolderId = DatabaseManager.nextAvailableId(db: db, table: "folders") ?? 1

        let _insertSQL: String
        if parentId == nil
        {
            _insertSQL = "INSERT INTO folders (id, user_id, name, parent_id) VALUES (?,?,?,NULL);"
        }
        else
        {
            _insertSQL = "INSERT INTO folders (id, user_id, name, parent_id) VALUES (?,?,?,?);"
        }
        guard sqlite3_prepare_v2(db, _insertSQL, -1, &_stmt, nil) == SQLITE_OK else
        {
            return nil
        }
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_nextFolderId))
        sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
        sqlite3_bind_text(_stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if let _pid = parentId
        {
            sqlite3_bind_int64(_stmt, 4, sqlite3_int64(_pid))
        }
        if sqlite3_step(_stmt) != SQLITE_DONE
        {
            sqlite3_finalize(_stmt)
            return nil
        }
        sqlite3_finalize(_stmt)
        return Int(_nextFolderId)
    }
}
