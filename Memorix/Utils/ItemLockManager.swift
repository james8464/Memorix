import Foundation
import SQLite3

// handles password locking for sets and folders
public struct ItemLockManager
{
    // sqlite needs this for string binding
    private static let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    // check if item is locked (directly or by parent)
    public static func isLocked(itemType: String, itemName: String, username: String) -> Bool
    {
        // check direct lock first
        if isDirectlyLocked(itemType: itemType, itemName: itemName, username: username)
        {
            return true
        }
        
        // sets can be locked by parent folders
        if itemType == "set"
        {
            return isLockedByParentFolder(setName: itemName, username: username)
        }
        
        // folders can also be locked by parent
        return isLockedByParentFolder(folderName: itemName, username: username)
    }
    
    // check if item has a direct lock (ignoring parent folders)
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
        let root = DatabaseManager.userFolderURL(username: username)
        
        guard let setURL = findSetFileURLForParentCheck(named: setName, under: root)
        else
        {
            return false
        }
        
        let pathComponents = setURL.pathComponents
        let rootComponents = root.pathComponents
        
        guard pathComponents.count > rootComponents.count
        else
        {
            return false
        }
        
        // walk up the folder tree checking each parent
        var currentPath = root
        
        for i in rootComponents.count..<(pathComponents.count - 1)
        {
            currentPath = currentPath.appendingPathComponent(pathComponents[i], isDirectory: true)
            let folderName = pathComponents[i]
            
            if isDirectlyLocked(itemType: "folder", itemName: folderName, username: username)
            {
                return true
            }
        }
        
        return false
    }
    
    // check if a folder is locked by any parent folder
    private static func isLockedByParentFolder(folderName: String, username: String) -> Bool
    {
        let root = DatabaseManager.userFolderURL(username: username)
        
        guard let folderURL = findFolderURLForParentCheck(named: folderName, under: root)
        else
        {
            return false
        }
        
        let pathComponents = folderURL.pathComponents
        let rootComponents = root.pathComponents
        
        guard pathComponents.count > rootComponents.count
        else
        {
            return false
        }
        
        // check each parent folder up the tree
        var currentPath = root
        
        for i in rootComponents.count..<(pathComponents.count - 1)
        {
            currentPath = currentPath.appendingPathComponent(pathComponents[i], isDirectory: true)
            let folderName = pathComponents[i]
            
            if isDirectlyLocked(itemType: "folder", itemName: folderName, username: username)
            {
                return true
            }
        }
        
        return false
    }
    
    // find the set file so we can check its parent folders
    private static func findSetFileURLForParentCheck(named name: String, under root: URL) -> URL?
    {
        let fileManager = FileManager.default
        
        if let enumerator = fileManager.enumerator(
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
            for case let url as URL in enumerator
            {
                let isFile = (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) ?? false
                
                if isFile
                {
                    if url.pathExtension.lowercased() == "json"
                    {
                        if url.deletingPathExtension().lastPathComponent == name
                        {
                            return url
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
        
        defer { sqlite3_close(_db) }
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
        let root = DatabaseManager.userFolderURL(username: username)
        
        guard let folderURL = findFolderURL(named: folderName, under: root)
        else
        {
            return false
        }
        
        let passwordHash = PasswordHash.hash(password: password)
        
        guard let userId = getUserId(for: username)
        else
        {
            return false
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK
        else
        {
            return false
        }
        
        defer { sqlite3_close(db) }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let fileManager = FileManager.default
        var allItems: [(type: String, name: String)] = []
        
        // find all sets and subfolders
        if let enumerator = fileManager.enumerator(
            at: folderURL,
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
            for case let url as URL in enumerator
            {
                // skip userSettings files
                if url.lastPathComponent.lowercased() == "usersettings" || url.lastPathComponent.lowercased() == "usersettings.json"
                {
                    continue
                }
                
                let isDir = (try? url.resourceValues(forKeys: [URLResourceKey.isDirectoryKey]).isDirectory) ?? false
                
                if isDir
                {
                    let name = url.lastPathComponent
                    allItems.append((type: "folder", name: name))
                }
                else if url.pathExtension.lowercased() == "json"
                {
                    let name = url.deletingPathExtension().lastPathComponent
                    allItems.append((type: "set", name: name))
                }
            }
        }
        
        // include the parent folder itself
        allItems.insert((type: "folder", name: folderName), at: 0)
        
        // lock everything with the same password
        let sql = """
            INSERT OR REPLACE INTO locked_items (user_id, item_type, item_name, password_hash)
            VALUES (?, ?, ?, ?);
        """
        
        var success = true
        
        for item in allItems
        {
            var stmt: OpaquePointer?
            
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(stmt, 1, Int64(userId))
                sqlite3_bind_text(stmt, 2, (item.type as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 3, (item.name as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 4, (passwordHash as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                if sqlite3_step(stmt) != SQLITE_DONE
                {
                    success = false
                }
                
                sqlite3_finalize(stmt)
            }
            else
            {
                success = false
            }
        }
        
        return success
    }
    
    // find a folder by name within the root directory
    private static func findFolderURL(named name: String, under root: URL) -> URL?
    {
        let fileManager = FileManager.default
        
        if let enumerator = fileManager.enumerator(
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
            for case let url as URL in enumerator
            {
                let isDir = (try? url.resourceValues(forKeys: [URLResourceKey.isDirectoryKey]).isDirectory) ?? false
                
                if isDir && url.lastPathComponent == name
                {
                    return url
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
        
        defer { sqlite3_close(_db) }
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
        let root = DatabaseManager.userFolderURL(username: username)
        
        guard let folderURL = findFolderURL(named: folderName, under: root)
        else
        {
            return false
        }
        
        guard let userId = getUserId(for: username)
        else
        {
            return false
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK
        else
        {
            return false
        }
        
        defer { sqlite3_close(db) }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        // verify the folder's password first
        var verifyStmt: OpaquePointer?
        let verifySQL = "SELECT password_hash FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
        var storedHash: String?
        
        if sqlite3_prepare_v2(db, verifySQL, -1, &verifyStmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(verifyStmt, 1, Int64(userId))
            sqlite3_bind_text(verifyStmt, 2, ("folder" as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(verifyStmt, 3, (folderName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(verifyStmt) == SQLITE_ROW
            {
                storedHash = String(cString: sqlite3_column_text(verifyStmt, 0))
            }
            
            sqlite3_finalize(verifyStmt)
        }
        
        guard let hash = storedHash
        else
        {
            return false
        }
        
        if !PasswordHash.verify(password: password, stored: hash)
        {
            return false
        }
        
        let fileManager = FileManager.default
        var allItems: [(type: String, name: String)] = []
        
        // find all children
        if let enumerator = fileManager.enumerator(
            at: folderURL,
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
            for case let url as URL in enumerator
            {
                // skip userSettings
                if url.lastPathComponent.lowercased() == "usersettings" || url.lastPathComponent.lowercased() == "usersettings.json"
                {
                    continue
                }
                
                let isDir = (try? url.resourceValues(forKeys: [URLResourceKey.isDirectoryKey]).isDirectory) ?? false
                
                if isDir
                {
                    let name = url.lastPathComponent
                    allItems.append((type: "folder", name: name))
                }
                else if url.pathExtension.lowercased() == "json"
                {
                    let name = url.deletingPathExtension().lastPathComponent
                    allItems.append((type: "set", name: name))
                }
            }
        }
        
        // include the parent folder
        allItems.insert((type: "folder", name: folderName), at: 0)
        
        // only unlock items with the exact same password hash
        let deleteSQL = "DELETE FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? AND password_hash=?;"
        
        for item in allItems
        {
            var stmt: OpaquePointer?
            
            if sqlite3_prepare_v2(db, deleteSQL, -1, &stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(stmt, 1, Int64(userId))
                sqlite3_bind_text(stmt, 2, (item.type as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 3, (item.name as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 4, (hash as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                _ = sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
        }
        
        return true
    }
    
    // verify password against parent folder (for sets locked by parent)
    private static func verifyParentFolderPassword(setName: String, password: String, username: String) -> Bool
    {
        let root = DatabaseManager.userFolderURL(username: username)
        
        guard let setURL = findSetFileURLForParentCheck(named: setName, under: root)
        else
        {
            return false
        }
        
        guard let userId = getUserId(for: username)
        else
        {
            return false
        }
        
        let pathComponents = setURL.pathComponents
        let rootComponents = root.pathComponents
        
        guard pathComponents.count > rootComponents.count
        else
        {
            return false
        }
        
        // walk up the tree checking each parent folder
        for i in (rootComponents.count..<(pathComponents.count - 1)).reversed()
        {
            let folderName = pathComponents[i]
            
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK
            else
            {
                continue
            }
            
            defer { sqlite3_close(db) }
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
            var stmt: OpaquePointer?
            let sql = "SELECT password_hash FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
            
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(stmt, 1, Int64(userId))
                sqlite3_bind_text(stmt, 2, ("folder" as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 3, (folderName as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                if sqlite3_step(stmt) == SQLITE_ROW
                {
                    let storedHash = String(cString: sqlite3_column_text(stmt, 0))
                    sqlite3_finalize(stmt)
                    
                    if PasswordHash.verify(password: password, stored: storedHash)
                    {
                        return true
                    }
                }
                else
                {
                    sqlite3_finalize(stmt)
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
        
        defer { sqlite3_close(_db) }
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
        let root = DatabaseManager.userFolderURL(username: username)
        
        guard let folderURL = findFolderURLForParentCheck(named: folderName, under: root)
        else
        {
            return false
        }
        
        guard let userId = getUserId(for: username)
        else
        {
            return false
        }
        
        let pathComponents = folderURL.pathComponents
        let rootComponents = root.pathComponents
        
        guard pathComponents.count > rootComponents.count
        else
        {
            return false
        }
        
        // check each parent folder from closest to root
        for i in (rootComponents.count..<(pathComponents.count - 1)).reversed()
        {
            let parentFolderName = pathComponents[i]
            
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK
            else
            {
                continue
            }
            
            defer { sqlite3_close(db) }
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
            var stmt: OpaquePointer?
            let sql = "SELECT password_hash FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
            
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(stmt, 1, Int64(userId))
                sqlite3_bind_text(stmt, 2, ("folder" as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 3, (parentFolderName as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                if sqlite3_step(stmt) == SQLITE_ROW
                {
                    let storedHash = String(cString: sqlite3_column_text(stmt, 0))
                    sqlite3_finalize(stmt)
                    
                    if PasswordHash.verify(password: password, stored: storedHash)
                    {
                        return true
                    }
                }
                else
                {
                    sqlite3_finalize(stmt)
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
        
        defer { sqlite3_close(_db) }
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

