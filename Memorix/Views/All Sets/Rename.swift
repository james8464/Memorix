// humanised

import SwiftUI
import Foundation
import SQLite3
import AppKit

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(
    -1,
    to: sqlite3_destructor_type.self
)

extension AllSetsActions
{
    static func rename(_ node: Node)
    {
        if !Thread.isMainThread
        {
            DispatchQueue.main.async
            {
                AllSetsActions.rename(node)
            }
            return
        }
        guard let _root = rr_resolveUserRoot(),
              let username = UserSession.currentUsername
        else
        {
            notImplemented("No current user session; cannot rename")
            return
        }
        
        let itemType: String
        let itemName: String
        switch node
        {
        case .folder(let folder):
            itemType = "folder"
            itemName = folder.name
        case .set(let set):
            itemType = "set"
            itemName = set.name
        }
        
        requireUnlockIfLocked(itemType: itemType, itemName: itemName, username: username)
        {
            performRename(node: node, root: _root)
        }
    }
    
    private static func performRename(node: Node, root: URL)
    {
        switch node
        {
        case .folder(let folder):
            guard let _currentUrl = rr_findFolderURL(
                named: folder.name,
                under: root
            ) else
            {
                rr_showInfo(
                    title: "Folder Not Found",
                    message: "Could not locate the folder to rename"
                )
                return
            }
            if _currentUrl.standardizedFileURL == root.standardizedFileURL
            {
                rr_showInfo(
                    title: "Not Allowed",
                    message: "You can't rename your main user folder"
                )
                return
            }
            let _parentUrl = _currentUrl.deletingLastPathComponent()
            let _newName = rr_promptForName(
                title: "Rename Folder",
                informativeText: "Enter a new name for the folder",
                defaultText: folder.name
            )
            guard let _entered = _newName else { return }
            let _trimmed = _entered
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard rr_isValidFolderName(_trimmed) else
            {
                rr_showInfo(
                    title: "Invalid Name",
                    message: "Please enter a valid folder name Names cannot be empty, '.', '..', or contain '/' or ':'"
                )
                return
            }
            let _destUrl = _parentUrl
                .appendingPathComponent(_trimmed, isDirectory: true)
            if FileOperations.fileExists(at: _destUrl)
            {
                rr_showInfo(
                    title: "Name Taken",
                    message: "A folder named ‘\(_trimmed)’ already exists in this location"
                )
                return
            }
            do
            {
                try FileOperations.moveItem(
                    from: _currentUrl,
                    to: _destUrl
                )
            }
            catch
            {
                rr_showInfo(
                    title: "Rename Failed",
                    message: "Could not rename the folder \(error.localizedDescription)"
                )
                return
            }
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
            }
            var _db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
            {
                notifyDataChanged()
                return
            }
            defer
            {
                if let _db
                {
                    sqlite3_close(_db)
                }
            }
            _ = sqlite3_exec(
                _db,
                "PRAGMA foreign_keys = ON;",
                nil,
                nil,
                nil
            )
            guard let _username = UserSession.currentUsername,
                  let _userId = rr_dbUserId(for: _username, db: _db) else
            {
                notifyDataChanged()
                return
            }
            let _oldComponents = rr_relativeComponents(
                of: _currentUrl,
                under: root
            )
            if let _folderId = rr_dbFindFolderId(
                userId: _userId,
                components: _oldComponents,
                db: _db
            )
            {
                rr_dbUpdateFolderName(
                    folderId: _folderId,
                    newName: _trimmed,
                    db: _db
                )
            }
            rr_dbUpdateSetPaths(
                oldPrefix: _currentUrl.path,
                newPrefix: _destUrl.path,
                db: _db
            )
            notifyDataChanged()
        case .set(let set):
            guard let _currentUrl = rr_findSetFileURL(
                named: set.name,
                under: root
            ) else
            {
                rr_showInfo(
                    title: "Set Not Found",
                    message: "Could not locate the flashcard set to rename"
                )
                return
            }
            let _parentUrl = _currentUrl.deletingLastPathComponent()
            let _newName = rr_promptForName(
                title: "Rename Flashcard Set",
                informativeText: "Enter a new name for the set",
                defaultText: set.name
            )
            guard let _entered = _newName else { return }
            let _trimmed = _entered
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard rr_isValidSetName(_trimmed) else
            {
                rr_showInfo(
                    title: "Invalid Name",
                    message: "Please enter a valid set name Names cannot be empty, '.', '..', or contain '/' or ':'"
                )
                return
            }
            let _destUrl = _parentUrl
                .appendingPathComponent(_trimmed)
                .appendingPathExtension("json")
            if FileOperations.fileExists(at: _destUrl)
            {
                rr_showInfo(
                    title: "Name Taken",
                    message: "A flashcard set named ‘\(_trimmed)’ already exists in this folder"
                )
                return
            }
            do
            {
                try FileOperations.moveItem(
                    from: _currentUrl,
                    to: _destUrl
                )
            }
            catch
            {
                rr_showInfo(
                    title: "Rename Failed",
                    message: "Could not rename the set \(error.localizedDescription)"
                )
                return
            }
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
            }
            var _db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
            {
                notifyDataChanged()
                return
            }
            defer
            {
                if let _db
                {
                    sqlite3_close(_db)
                }
            }
            let _updateSql = "UPDATE flashcard_sets SET name=?, file_path=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path=?;"
            var _stmt: OpaquePointer?
            if sqlite3_prepare_v2(_db, _updateSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_text(
                    _stmt,
                    1,
                    (_trimmed as NSString).utf8String,
                    -1,
                    SQLITE_TRANSIENT
                )
                sqlite3_bind_text(
                    _stmt,
                    2,
                    (_destUrl.path as NSString).utf8String,
                    -1,
                    SQLITE_TRANSIENT
                )
                sqlite3_bind_text(
                    _stmt,
                    3,
                    (_currentUrl.path as NSString).utf8String,
                    -1,
                    SQLITE_TRANSIENT
                )
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
            
            // update search_nodes
            guard let _username = UserSession.currentUsername,
                  let _userId = SetPersistence.dbUserId(for: _username, db: _db) else
            {
                notifyDataChanged()
                return
            }
            si_updateSetNodeName(userId: _userId, oldName: set.name, newName: _trimmed, db: _db)
            
            notifyDataChanged()
        }
    }
}

// resolves the root folder for the current user
extension AllSetsActions
{
    static func rr_resolveUserRoot() -> URL?
    {
        guard let _username = UserSession.currentUsername else
        {
            return nil
        }
        return DatabaseManager.userFolderURL(username: _username)
    }

    // finds a folder URL by name under a root
    static func rr_findFolderURL(named name: String, under root: URL) -> URL?
    {
        if root.lastPathComponent == name
        {
            return root
        }
        let _fm = FileManager.default
        let _keys: Set<URLResourceKey> = [.isDirectoryKey]
        guard let _enumerator = _fm.enumerator(
            at: root,
            includingPropertiesForKeys: Array(_keys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else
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
            if let _values = _values,
               _values.isDirectory == true,
               _url.lastPathComponent == name
            {
                return _url
            }
        }
        return nil
    }

    // finds a set file URL by name under a root
    static func rr_findSetFileURL(named name: String, under root: URL) -> URL?
    {
        let _fm = FileManager.default
        let _keys: Set<URLResourceKey> = [.isRegularFileKey]
        guard let _enumerator = _fm.enumerator(
            at: root,
            includingPropertiesForKeys: Array(_keys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else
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
            if let _values = _values,
               _values.isRegularFile == true
            {
                if _url.deletingPathExtension().lastPathComponent == name
                {
                    return _url
                }
            }
        }
        return nil
    }

    // checks if a folder name is valid
    static func rr_isValidFolderName(_ name: String) -> Bool
    {
        let _trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if _trimmed.isEmpty
        {
            return false
        }
        if _trimmed.contains("/") || _trimmed.contains(":")
        {
            return false
        }
        if _trimmed == "." || _trimmed == ".."
        {
            return false
        }
        return true
    }

    // checks if a set name is valid
    static func rr_isValidSetName(_ name: String) -> Bool
    {
        rr_isValidFolderName(name)
    }

    // shows an info alert to the user
    static func rr_showInfo(title: String, message: String)
    {
        Sound.error()
        let _alert = NSAlert()
        _alert.alertStyle = .informational
        _alert.messageText = title
        _alert.informativeText = message
        _alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        _ = _alert.runModal()
    }

    // prompts the user for a new name
    static func rr_promptForName(
        title: String,
        informativeText: String,
        defaultText: String
    ) -> String?
    {
        let _alert = NSAlert()
        _alert.alertStyle = .informational
        _alert.messageText = title
        _alert.informativeText = informativeText
        _alert.addButton(withTitle: "OK")
        _alert.addButton(withTitle: "Cancel")
        let _textField = NSTextField(string: defaultText)
        _textField.frame = NSRect(x: 0, y: 0, width: 260, height: 24)
        _alert.accessoryView = _textField
        NSApp.activate(ignoringOtherApps: true)
        let _response = _alert.runModal()
        if _response == .alertFirstButtonReturn
        {
            return _textField.stringValue
        }
        else
        {
            return nil
        }
    }

    // gets the user id from the database
    static func rr_dbUserId(for username: String, db: OpaquePointer?) -> Int?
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
        sqlite3_bind_text(
            _stmt,
            1,
            (username as NSString).utf8String,
            -1,
            SQLITE_TRANSIENT
        )
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            return Int(sqlite3_column_int64(_stmt, 0))
        }
        return nil
    }

    // gets relative path components of a url under a root
    static func rr_relativeComponents(of url: URL, under root: URL) -> [String]
    {
        SetPersistence.relativeComponents(of: url, under: root)
    }

    // finds a folder id in the database
    static func rr_dbFindFolderId(
        userId: Int,
        components: [String],
        db: OpaquePointer?
    ) -> Int?
    {
        var _parent: Int32? = nil
        for _name in components
        {
            if _name.isEmpty
            {
                continue
            }
            let _sql: String
            if _parent == nil
            {
                _sql = "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;"
            }
            else
            {
                _sql = "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
            }
            var _stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
            {
                return nil
            }
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if let _p = _parent
            {
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(_p))
                sqlite3_bind_text(
                    _stmt,
                    3,
                    (_name as NSString).utf8String,
                    -1,
                    SQLITE_TRANSIENT
                )
            }
            else
            {
                sqlite3_bind_text(
                    _stmt,
                    2,
                    (_name as NSString).utf8String,
                    -1,
                    SQLITE_TRANSIENT
                )
            }
            let _step = sqlite3_step(_stmt)
            if _step == SQLITE_ROW
            {
                _parent = sqlite3_column_int(_stmt, 0)
            }
            else
            {
                sqlite3_finalize(_stmt)
                return nil
            }
            sqlite3_finalize(_stmt)
        }
        if let _parent
        {
            return Int(_parent)
        }
        else
        {
            return nil
        }
    }

    // updates a folder name in the database
    static func rr_dbUpdateFolderName(
        folderId: Int,
        newName: String,
        db: OpaquePointer?
    )
    {
        let _sql = "UPDATE folders SET name=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }
        sqlite3_bind_text(
            _stmt,
            1,
            (newName as NSString).utf8String,
            -1,
            SQLITE_TRANSIENT
        )
        sqlite3_bind_int64(_stmt, 2, sqlite3_int64(folderId))
        _ = sqlite3_step(_stmt)
    }

    // updates set file paths in the database after a folder rename
    static func rr_dbUpdateSetPaths(
        oldPrefix: String,
        newPrefix: String,
        db: OpaquePointer?
    )
    {
        let _likePrefix: String
        if oldPrefix.hasSuffix("/")
        {
            _likePrefix = oldPrefix + "%"
        }
        else
        {
            _likePrefix = oldPrefix + "/%"
        }
        let _sql = "UPDATE flashcard_sets SET file_path = REPLACE(file_path, ?, ?), updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path LIKE ?;"
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }
        sqlite3_bind_text(
            _stmt,
            1,
            (oldPrefix as NSString).utf8String,
            -1,
            SQLITE_TRANSIENT
        )
        sqlite3_bind_text(
            _stmt,
            2,
            (newPrefix as NSString).utf8String,
            -1,
            SQLITE_TRANSIENT
        )
        sqlite3_bind_text(
            _stmt,
            3,
            (_likePrefix as NSString).utf8String,
            -1,
            SQLITE_TRANSIENT
        )
        _ = sqlite3_step(_stmt)
    }
}
