import Foundation
import SQLite3

/// Manages password-based locking for flashcard sets and folders
public struct ItemLockManager
{
    private static let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    
    // checks if an item is locked (directly or via parent folder)
    public static func isLocked(itemType: String, itemName: String, username: String) -> Bool
    {
        // First check if the item itself is directly locked
        if isDirectlyLocked(itemType: itemType, itemName: itemName, username: username)
        {
            return true
        }
        
        // If it's a set, check if any parent folder is locked
        if itemType == "set"
        {
            return isLockedByParentFolder(setName: itemName, username: username)
        }
        
        // If it's a folder, check if any parent folder is locked
        return isLockedByParentFolder(folderName: itemName, username: username)
    }
    
    // checks if an item is directly locked (not checking parent folders)
    private static func isDirectlyLocked(itemType: String, itemName: String, username: String) -> Bool
    {
        guard let _userId = getUserId(for: username) else { return false }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return false }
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
    
    // checks if a set is locked by any parent folder
    private static func isLockedByParentFolder(setName: String, username: String) -> Bool
    {
        let root = DatabaseManager.userFolderURL(username: username)
        guard let setURL = findSetFileURLForParentCheck(named: setName, under: root) else
        {
            return false
        }
        
        // Build path from root to the set's parent folder
        let pathComponents = setURL.pathComponents
        let rootComponents = root.pathComponents
        
        guard pathComponents.count > rootComponents.count else { return false }
        
        // Check each folder in the path from root to parent
        var currentPath = root
        for i in rootComponents.count..<(pathComponents.count - 1) // Exclude the set file itself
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
    
    // checks if a folder is locked by any parent folder
    private static func isLockedByParentFolder(folderName: String, username: String) -> Bool
    {
        let root = DatabaseManager.userFolderURL(username: username)
        guard let folderURL = findFolderURLForParentCheck(named: folderName, under: root) else
        {
            return false
        }
        
        // Build path from root to this folder's parent
        let pathComponents = folderURL.pathComponents
        let rootComponents = root.pathComponents
        
        guard pathComponents.count > rootComponents.count else { return false }
        
        // Check each folder in the path from root to parent (excluding the folder itself)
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
    
    // helper to find set file URL for parent checking
    private static func findSetFileURLForParentCheck(named name: String, under root: URL) -> URL?
    {
        let fileManager = FileManager.default
        if let enumerator = fileManager.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])
        {
            for case let url as URL in enumerator
            {
                let isFile = (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) ?? false
                if isFile && url.pathExtension.lowercased() == "json" && url.deletingPathExtension().lastPathComponent == name
                {
                    return url
                }
            }
        }
        return nil
    }
    
    // helper to find folder URL for parent checking
    private static func findFolderURLForParentCheck(named name: String, under root: URL) -> URL?
    {
        return findFolderURL(named: name, under: root)
    }
    
    // locks an item with a password
    public static func lockItem(itemType: String, itemName: String, password: String, username: String) -> Bool
    {
        guard let _userId = getUserId(for: username) else { return false }
        
        // If locking a folder, recursively lock all children
        if itemType == "folder"
        {
            return lockFolderRecursively(folderName: itemName, password: password, username: username)
        }
        
        // For sets, just lock the item directly
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return false }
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
    
    // recursively locks a folder and all its children (sets and subfolders)
    private static func lockFolderRecursively(folderName: String, password: String, username: String) -> Bool
    {
        let root = DatabaseManager.userFolderURL(username: username)
        guard let folderURL = findFolderURL(named: folderName, under: root) else { return false }
        
        let passwordHash = PasswordHash.hash(password: password)
        guard let userId = getUserId(for: username) else { return false }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return false }
        defer { sqlite3_close(db) }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let fileManager = FileManager.default
        var allItems: [(type: String, name: String)] = []
        
        // Enumerate all items recursively
        if let enumerator = fileManager.enumerator(at: folderURL, includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey], options: [.skipsHiddenFiles])
        {
            for case let url as URL in enumerator
            {
                // Skip userSettings
                if url.lastPathComponent.lowercased() == "usersettings" || url.lastPathComponent.lowercased() == "usersettings.json"
                {
                    continue
                }
                
                let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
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
        
        // Also add the parent folder itself
        allItems.insert((type: "folder", name: folderName), at: 0)
        
        // Lock all items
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
    
    // helper to find folder URL by name
    private static func findFolderURL(named name: String, under root: URL) -> URL?
    {
        let fileManager = FileManager.default
        if let enumerator = fileManager.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
        {
            for case let url as URL in enumerator
            {
                let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDir && url.lastPathComponent == name
                {
                    return url
                }
            }
        }
        return nil
    }
    
    // unlocks an item by verifying password
    public static func unlockItem(itemType: String, itemName: String, password: String, username: String) -> Bool
    {
        guard let _userId = getUserId(for: username) else { return false }
        
        // If unlocking a folder, recursively unlock all children
        if itemType == "folder"
        {
            return unlockFolderRecursively(folderName: itemName, password: password, username: username)
        }
        
        // For sets, check if directly locked or locked by parent
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return false }
        defer { sqlite3_close(_db) }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        // First check if directly locked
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
        
        // If directly locked, verify and unlock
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
        
        // If not directly locked, check parent folder
        if itemType == "set"
        {
            return verifyParentFolderPassword(setName: itemName, password: password, username: username)
        }
        
        return false
    }
    
    // recursively unlocks a folder and all its children
    private static func unlockFolderRecursively(folderName: String, password: String, username: String) -> Bool
    {
        let root = DatabaseManager.userFolderURL(username: username)
        guard let folderURL = findFolderURL(named: folderName, under: root) else { return false }
        
        guard let userId = getUserId(for: username) else { return false }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return false }
        defer { sqlite3_close(db) }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        // First verify the folder's password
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
        
        guard let hash = storedHash, PasswordHash.verify(password: password, stored: hash) else
        {
            return false
        }
        
        let fileManager = FileManager.default
        var allItems: [(type: String, name: String)] = []
        
        // Enumerate all items recursively
        if let enumerator = fileManager.enumerator(at: folderURL, includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey], options: [.skipsHiddenFiles])
        {
            for case let url as URL in enumerator
            {
                // Skip userSettings
                if url.lastPathComponent.lowercased() == "usersettings" || url.lastPathComponent.lowercased() == "usersettings.json"
                {
                    continue
                }
                
                let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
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
        
        // Also add the parent folder itself
        allItems.insert((type: "folder", name: folderName), at: 0)
        
        // Unlock all items (only those that have this exact password hash)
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
    
    // verifies password against parent folder (for sets locked by parent)
    private static func verifyParentFolderPassword(setName: String, password: String, username: String) -> Bool
    {
        let root = DatabaseManager.userFolderURL(username: username)
        guard let setURL = findSetFileURLForParentCheck(named: setName, under: root) else
        {
            return false
        }
        
        guard let userId = getUserId(for: username) else { return false }
        
        // Find the parent folder path
        let pathComponents = setURL.pathComponents
        let rootComponents = root.pathComponents
        
        guard pathComponents.count > rootComponents.count else { return false }
        
        // Check each parent folder from closest to root
        for i in (rootComponents.count..<(pathComponents.count - 1)).reversed()
        {
            let folderName = pathComponents[i]
            
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { continue }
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
    
    // verifies password without unlocking (checks direct lock or parent folder lock)
    public static func verifyPassword(itemType: String, itemName: String, password: String, username: String) -> Bool
    {
        guard let _userId = getUserId(for: username) else { return false }
        
        // First check if directly locked
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return false }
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
        
        // If not directly locked, check parent folder (for sets)
        if itemType == "set"
        {
            return verifyParentFolderPassword(setName: itemName, password: password, username: username)
        }
        
        // For folders, check parent folder
        return verifyParentFolderPassword(folderName: itemName, password: password, username: username)
    }
    
    // verifies password against parent folder (for folders locked by parent)
    private static func verifyParentFolderPassword(folderName: String, password: String, username: String) -> Bool
    {
        let root = DatabaseManager.userFolderURL(username: username)
        guard let folderURL = findFolderURLForParentCheck(named: folderName, under: root) else
        {
            return false
        }
        
        guard let userId = getUserId(for: username) else { return false }
        
        // Find the parent folder path
        let pathComponents = folderURL.pathComponents
        let rootComponents = root.pathComponents
        
        guard pathComponents.count > rootComponents.count else { return false }
        
        // Check each parent folder from closest to root
        for i in (rootComponents.count..<(pathComponents.count - 1)).reversed()
        {
            let parentFolderName = pathComponents[i]
            
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { continue }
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
    
    // gets user ID from username
    private static func getUserId(for username: String) -> Int?
    {
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return nil }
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

