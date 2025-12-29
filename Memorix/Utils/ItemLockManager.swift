// humanised

import Foundation
import SQLite3

public struct ItemLockManager
{
    private static let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    public static func isLocked(itemType: String, itemName: String, username: String) -> Bool
    {
        if isDirectlyLocked(itemType: itemType, itemName: itemName, username: username)
        {
            return true
        }
        
        if itemType == "set"
        {
            return isLockedByParentFolder(setName: itemName, username: username)
        }
        
        return isLockedByParentFolder(folderName: itemName, username: username)
    }
    
    private static func isDirectlyLocked(itemType: String, itemName: String, username: String) -> Bool
    {
        guard let _userId = getUserId(for: username)
        else
        {
            return false
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            return false
        }
        
        defer { sqlite3_close(_db) }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var _stmt: OpaquePointer?
        let _sql = "SELECT password_hash FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
        
        var _isLocked = false
        
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, Int64(_userId))
            sqlite3_bind_text(_stmt, 2, (itemType as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 3, (itemName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _isLocked = true
            }
            
            sqlite3_finalize(_stmt)
        }
        
        return _isLocked
    }
    
    // check if a set is locked by any parent folder
    private static func isLockedByParentFolder(setName: String, username: String) -> Bool
    {
        let _root = DatabaseManager.userFolderURL(username: username)
        
        guard let _setURL = findSetFileURLForParentCheck(named: setName, under: _root)
        else
        {
            return false
        }
        
        let _pathComponents = _setURL.pathComponents
        let _rootComponents = _root.pathComponents
        
        guard _pathComponents.count > _rootComponents.count
        else
        {
            return false
        }
        
        // walk up the folder tree checking each parent
        var _currentPath = _root
        
        for _i in _rootComponents.count..<(_pathComponents.count - 1)
        {
            _currentPath = _currentPath.appendingPathComponent(_pathComponents[_i], isDirectory: true)
            let _folderName = _pathComponents[_i]
            
            if isDirectlyLocked(itemType: "folder", itemName: _folderName, username: username)
            {
                return true
            }
        }
        
        return false
    }
    
    // check if a folder is locked by any parent folder
    private static func isLockedByParentFolder(folderName: String, username: String) -> Bool
    {
        let _root = DatabaseManager.userFolderURL(username: username)
        
        guard let _folderURL = findFolderURLForParentCheck(named: folderName, under: _root)
        else
        {
            return false
        }
        
        let _pathComponents = _folderURL.pathComponents
        let _rootComponents = _root.pathComponents
        
        guard _pathComponents.count > _rootComponents.count
        else
        {
            return false
        }
        
        // check each parent folder up the tree
        var _currentPath = _root
        
        for _i in _rootComponents.count..<(_pathComponents.count - 1)
        {
            _currentPath = _currentPath.appendingPathComponent(_pathComponents[_i], isDirectory: true)
            let _folderName = _pathComponents[_i]
            
            if isDirectlyLocked(itemType: "folder", itemName: _folderName, username: username)
            {
                return true
            }
        }
        
        return false
    }
    
    // find the set file so we can check its parent folders
    private static func findSetFileURLForParentCheck(named name: String, under root: URL) -> URL?
    {
        let _fileManager = FileManager.default
        
        if let _enumerator = _fileManager.enumerator(
            at: root,
            includingPropertiesForKeys:
            [
                .isRegularFileKey
            ],
            options:
            [
                .skipsHiddenFiles
            ]
        )
        {
            for case let _url as URL in _enumerator
            {
                var _isFile = false
                do
                {
                    if let _fileValue = try _url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile
                    {
                        _isFile = _fileValue
                    }
                }
                    catch
                    {
                        // if file check fails, assume it's not a file
                    }
                
                if _isFile
                {
                    if _url.pathExtension.lowercased() == "json"
                    {
                        if _url.deletingPathExtension().lastPathComponent == name
                        {
                            return _url
                        }
                    }
                }
            }
        }
        
        return nil
    }
    
    private static func findFolderURLForParentCheck(named name: String, under root: URL) -> URL?
    {
        return findFolderURL(named: name, under: root)
    }
    
    // lock an item with a password
    public static func lockItem(itemType: String, itemName: String, password: String, username: String) -> Bool
    {
        guard let _userId = getUserId(for: username)
        else
        {
            return false
        }
        
        // folders lock all their children recursively
        if itemType == "folder"
        {
            return lockFolderRecursively(folderName: itemName, password: password, username: username)
        }
        
        // sets just get locked directly
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            return false
        }
        
        defer
        {
            sqlite3_close(_db)
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let _passwordHash = PasswordHash.hash(password: password)
        
        var _stmt: OpaquePointer?
        let _sql = """
            INSERT OR REPLACE INTO locked_items (user_id, item_type, item_name, password_hash)
            VALUES (?, ?, ?, ?);
        """
        
        var _success = false
        
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, Int64(_userId))
            sqlite3_bind_text(_stmt, 2, (itemType as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 3, (itemName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 4, (_passwordHash as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(_stmt) == SQLITE_DONE
            {
                _success = true
            }
            
            sqlite3_finalize(_stmt)
        }
        
        return _success
    }
    
    // lock folder and all its children recursively
    private static func lockFolderRecursively(folderName: String, password: String, username: String) -> Bool
    {
        let _root = DatabaseManager.userFolderURL(username: username)
        
        guard let _folderURL = findFolderURL(named: folderName, under: _root)
        else
        {
            return false
        }
        
        let _passwordHash = PasswordHash.hash(password: password)
        
        guard let _userId = getUserId(for: username)
        else
        {
            return false
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            return false
        }
        
        defer
        {
            sqlite3_close(_db)
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let _fileManager = FileManager.default
        var _allItems: [(type: String, name: String)] = []
        
        // find all sets and subfolders
        if let _enumerator = _fileManager.enumerator(
            at: _folderURL,
            includingPropertiesForKeys:
            [
                .isDirectoryKey,
                .isRegularFileKey
            ],
            options:
            [
                .skipsHiddenFiles
            ]
        )
        {
            for case let _url as URL in _enumerator
            {
                // skip userSettings files
                if _url.lastPathComponent.lowercased() == "usersettings" || _url.lastPathComponent.lowercased() == "usersettings.json"
                {
                    continue
                }
                
                var _isDir = false
                do
                {
                    if let _dirValue = try _url.resourceValues(forKeys: [URLResourceKey.isDirectoryKey]).isDirectory
                    {
                        _isDir = _dirValue
                    }
                }
                catch
                {
                    // if directory check fails, assume it's not a directory
                }
                
                if _isDir
                {
                    let _name = _url.lastPathComponent
                    _allItems.append((type: "folder", name: _name))
                }
                else if _url.pathExtension.lowercased() == "json"
                {
                    let _name = _url.deletingPathExtension().lastPathComponent
                    _allItems.append((type: "set", name: _name))
                }
            }
        }
        
        // include the parent folder itself
        _allItems.insert((type: "folder", name: folderName), at: 0)
        
        // lock everything with the same password
        let _sql = """
            INSERT OR REPLACE INTO locked_items (user_id, item_type, item_name, password_hash)
            VALUES (?, ?, ?, ?);
        """
        
        var _success = true
        
        for _item in _allItems
        {
            var _stmt: OpaquePointer?
            
            if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, Int64(_userId))
                sqlite3_bind_text(_stmt, 2, (_item.type as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(_stmt, 3, (_item.name as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(_stmt, 4, (_passwordHash as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                if sqlite3_step(_stmt) != SQLITE_DONE
                {
                    _success = false
                }
                
                sqlite3_finalize(_stmt)
            }
            else
            {
                _success = false
            }
        }
        
        return _success
    }
    
    // find a folder by name within the root directory
    private static func findFolderURL(named name: String, under root: URL) -> URL?
    {
        let _fileManager = FileManager.default
        
        if let _enumerator = _fileManager.enumerator(
            at: root,
            includingPropertiesForKeys:
            [
                .isDirectoryKey
            ],
            options:
            [
                .skipsHiddenFiles
            ]
        )
        {
            for case let _url as URL in _enumerator
            {
                var _isDir = false
                do
                {
                    if let _dirValue = try _url.resourceValues(forKeys: [URLResourceKey.isDirectoryKey]).isDirectory
                    {
                        _isDir = _dirValue
                    }
                }
                catch
                {
                    // if directory check fails, assume it's not a directory
                }
                
                if _isDir && _url.lastPathComponent == name
                {
                    return _url
                }
            }
        }
        
        return nil
    }
    
    // unlock an item by verifying password
    public static func unlockItem(itemType: String, itemName: String, password: String, username: String) -> Bool
    {
        guard let _userId = getUserId(for: username)
        else
        {
            return false
        }
        
        // folders unlock all children recursively
        if itemType == "folder"
        {
            return unlockFolderRecursively(folderName: itemName, password: password, username: username)
        }
        
        // sets can be directly locked or locked by parent
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            return false
        }
        
        defer
        {
            sqlite3_close(_db)
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        // check for direct lock first
        var _stmt: OpaquePointer?
        let _sql = "SELECT password_hash FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
        
        var _storedHash: String?
        
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, Int64(_userId))
            sqlite3_bind_text(_stmt, 2, (itemType as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 3, (itemName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _storedHash = String(cString: sqlite3_column_text(_stmt, 0))
            }
            
            sqlite3_finalize(_stmt)
        }
        
        // if directly locked, verify password and remove lock
        if let _hash = _storedHash
        {
            if PasswordHash.verify(password: password, stored: _hash)
            {
                var _deleteStmt: OpaquePointer?
                let _deleteSQL = "DELETE FROM locked_items WHERE user_id=? AND item_type=? AND item_name=?;"
                
                if sqlite3_prepare_v2(_db, _deleteSQL, -1, &_deleteStmt, nil) == SQLITE_OK
                {
                    sqlite3_bind_int64(_deleteStmt, 1, Int64(_userId))
                    sqlite3_bind_text(_deleteStmt, 2, (itemType as NSString).utf8String, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(_deleteStmt, 3, (itemName as NSString).utf8String, -1, SQLITE_TRANSIENT)
                    _ = sqlite3_step(_deleteStmt)
                    sqlite3_finalize(_deleteStmt)
                }
                
                return true
            }
        }
        
        // not directly locked, check if parent folder is locked
        if itemType == "set"
        {
            return verifyParentFolderPassword(setName: itemName, password: password, username: username)
        }
        
        return false
    }
    
    // unlock folder and all children that share the same password
    private static func unlockFolderRecursively(folderName: String, password: String, username: String) -> Bool
    {
        let _root = DatabaseManager.userFolderURL(username: username)
        
        guard let _folderURL = findFolderURL(named: folderName, under: _root)
        else
        {
            return false
        }
        
        guard let _userId = getUserId(for: username)
        else
        {
            return false
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            return false
        }
        
        defer
        {
            sqlite3_close(_db)
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        // verify the folder's password first
        var _verifyStmt: OpaquePointer?
        let _verifySQL = "SELECT password_hash FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
        var _storedHash: String?
        
        if sqlite3_prepare_v2(_db, _verifySQL, -1, &_verifyStmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_verifyStmt, 1, Int64(_userId))
            sqlite3_bind_text(_verifyStmt, 2, ("folder" as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_verifyStmt, 3, (folderName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(_verifyStmt) == SQLITE_ROW
            {
                _storedHash = String(cString: sqlite3_column_text(_verifyStmt, 0))
            }
            
            sqlite3_finalize(_verifyStmt)
        }
        
        guard let _hash = _storedHash
        else
        {
            return false
        }
        
        if !PasswordHash.verify(password: password, stored: _hash)
        {
            return false
        }
        
        let _fileManager = FileManager.default
        var _allItems: [(type: String, name: String)] = []
        
        // find all children
        if let _enumerator = _fileManager.enumerator(
            at: _folderURL,
            includingPropertiesForKeys:
            [
                .isDirectoryKey,
                .isRegularFileKey
            ],
            options:
            [
                .skipsHiddenFiles
            ]
        )
        {
            for case let _url as URL in _enumerator
            {
                // skip userSettings
                if _url.lastPathComponent.lowercased() == "usersettings" || _url.lastPathComponent.lowercased() == "usersettings.json"
                {
                    continue
                }
                
                var _isDir = false
                do
                {
                    if let _dirValue = try _url.resourceValues(forKeys: [URLResourceKey.isDirectoryKey]).isDirectory
                    {
                        _isDir = _dirValue
                    }
                }
                catch
                {
                    // if directory check fails, assume it's not a directory
                }
                
                if _isDir
                {
                    let _name = _url.lastPathComponent
                    _allItems.append((type: "folder", name: _name))
                }
                else if _url.pathExtension.lowercased() == "json"
                {
                    let _name = _url.deletingPathExtension().lastPathComponent
                    _allItems.append((type: "set", name: _name))
                }
            }
        }
        
        // include the parent folder
        _allItems.insert((type: "folder", name: folderName), at: 0)
        
        // only unlock items with the exact same password hash
        let _deleteSQL = "DELETE FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? AND password_hash=?;"
        
        for _item in _allItems
        {
            var _stmt: OpaquePointer?
            
            if sqlite3_prepare_v2(_db, _deleteSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, Int64(_userId))
                sqlite3_bind_text(_stmt, 2, (_item.type as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(_stmt, 3, (_item.name as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(_stmt, 4, (_hash as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
        }
        
        return true
    }
    
    // verify password against parent folder (for sets locked by parent)
    private static func verifyParentFolderPassword(setName: String, password: String, username: String) -> Bool
    {
        let _root = DatabaseManager.userFolderURL(username: username)
        
        guard let _setURL = findSetFileURLForParentCheck(named: setName, under: _root)
        else
        {
            return false
        }
        
        guard let _userId = getUserId(for: username)
        else
        {
            return false
        }
        
        let _pathComponents = _setURL.pathComponents
        let _rootComponents = _root.pathComponents
        
        guard _pathComponents.count > _rootComponents.count
        else
        {
            return false
        }
        
        // walk up the tree checking each parent folder
        for _i in (_rootComponents.count..<(_pathComponents.count - 1)).reversed()
        {
            let _folderName = _pathComponents[_i]
            
            var _db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
            else
            {
                continue
            }
            
            defer
            {
                sqlite3_close(_db)
            }
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
            var _stmt: OpaquePointer?
            let _sql = "SELECT password_hash FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
            
            if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, Int64(_userId))
                sqlite3_bind_text(_stmt, 2, ("folder" as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(_stmt, 3, (_folderName as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    let _storedHash = String(cString: sqlite3_column_text(_stmt, 0))
                    sqlite3_finalize(_stmt)
                    
                    if PasswordHash.verify(password: password, stored: _storedHash)
                    {
                        return true
                    }
                }
                else
                {
                    sqlite3_finalize(_stmt)
                }
            }
        }
        
        return false
    }
    
    // verify password without unlocking (checks direct lock or parent)
    public static func verifyPassword(itemType: String, itemName: String, password: String, username: String) -> Bool
    {
        guard let _userId = getUserId(for: username)
        else
        {
            return false
        }
        
        // check direct lock first
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            return false
        }
        
        defer
        {
            sqlite3_close(_db)
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var _stmt: OpaquePointer?
        let _sql = "SELECT password_hash FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
        
        var _storedHash: String?
        
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, Int64(_userId))
            sqlite3_bind_text(_stmt, 2, (itemType as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 3, (itemName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _storedHash = String(cString: sqlite3_column_text(_stmt, 0))
            }
            
            sqlite3_finalize(_stmt)
        }
        
        if let _hash = _storedHash
        {
            return PasswordHash.verify(password: password, stored: _hash)
        }
        
        // not directly locked, check parent folder
        if itemType == "set"
        {
            return verifyParentFolderPassword(setName: itemName, password: password, username: username)
        }
        
        // folders can also be locked by parent
        return verifyParentFolderPassword(folderName: itemName, password: password, username: username)
    }
    
    // verify password against parent folder (for folders locked by parent)
    private static func verifyParentFolderPassword(folderName: String, password: String, username: String) -> Bool
    {
        let _root = DatabaseManager.userFolderURL(username: username)
        
        guard let _folderURL = findFolderURLForParentCheck(named: folderName, under: _root)
        else
        {
            return false
        }
        
        guard let _userId = getUserId(for: username)
        else
        {
            return false
        }
        
        let _pathComponents = _folderURL.pathComponents
        let _rootComponents = _root.pathComponents
        
        guard _pathComponents.count > _rootComponents.count
        else
        {
            return false
        }
        
        // check each parent folder from closest to root
        for _i in (_rootComponents.count..<(_pathComponents.count - 1)).reversed()
        {
            let _parentFolderName = _pathComponents[_i]
            
            var _db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
            else
            {
                continue
            }
            
            defer
            {
                sqlite3_close(_db)
            }
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
            var _stmt: OpaquePointer?
            let _sql = "SELECT password_hash FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
            
            if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, Int64(_userId))
                sqlite3_bind_text(_stmt, 2, ("folder" as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(_stmt, 3, (_parentFolderName as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    let _storedHash = String(cString: sqlite3_column_text(_stmt, 0))
                    sqlite3_finalize(_stmt)
                    
                    if PasswordHash.verify(password: password, stored: _storedHash)
                    {
                        return true
                    }
                }
                else
                {
                    sqlite3_finalize(_stmt)
                }
            }
        }
        
        return false
    }
    
    // get user ID from username
    private static func getUserId(for username: String) -> Int?
    {
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            return nil
        }
        
        defer
        {
            sqlite3_close(_db)
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var _stmt: OpaquePointer?
        let _sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        
        var _userId: Int?
        
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _userId = Int(sqlite3_column_int64(_stmt, 0))
            }
            
            sqlite3_finalize(_stmt)
        }
        
        return _userId
    }
}

