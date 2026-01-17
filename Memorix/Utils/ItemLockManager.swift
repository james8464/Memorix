// humanised

import Foundation
import SQLite

public struct ItemLockManager
{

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
        guard let _userId = getUserId(for: username) else
        {
            return false
        }

        do
        {
            let db = try Connection(DatabaseManager.databaseURL.path)
            try db.run("PRAGMA foreign_keys = ON;")

            let sql = "SELECT 1 FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
            let stmt = try db.prepare(sql, Int64(_userId), itemType, itemName)
            return stmt.makeIterator().next() != nil
        }
        catch
        {
            return false
        }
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
        guard let _userId = getUserId(for: username) else
        {
            return false
        }

        // folders lock all their children recursively
        if itemType == "folder"
        {
            return lockFolderRecursively(folderName: itemName, password: password, username: username)
        }

        // sets just get locked directly
        let _passwordHash = PasswordHash.hash(password: password)
        let sql = """
            INSERT OR REPLACE INTO locked_items (user_id, item_type, item_name, password_hash)
            VALUES (?, ?, ?, ?);
        """

        do
        {
            let db = try Connection(DatabaseManager.databaseURL.path)
            try db.run("PRAGMA foreign_keys = ON;")
            try db.run(sql, Int64(_userId), itemType, itemName, _passwordHash)
            return true
        }
        catch
        {
            return false
        }
    }
    
    // lock folder and all its children recursively
    private static func lockFolderRecursively(folderName: String, password: String, username: String) -> Bool
    {
        let _root = DatabaseManager.userFolderURL(username: username)

        guard let _folderURL = findFolderURL(named: folderName, under: _root) else
        {
            return false
        }

        let _passwordHash = PasswordHash.hash(password: password)

        guard let _userId = getUserId(for: username) else
        {
            return false
        }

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

        do
        {
            let db = try Connection(DatabaseManager.databaseURL.path)
            try db.run("PRAGMA foreign_keys = ON;")

            var _success = true
            for _item in _allItems
            {
                do
                {
                    try db.run(_sql, Int64(_userId), _item.type, _item.name, _passwordHash)
                }
                catch
                {
                    _success = false
                }
            }
            return _success
        }
        catch
        {
            return false
        }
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
        guard let _userId = getUserId(for: username) else
        {
            return false
        }

        // folders unlock all children recursively
        if itemType == "folder"
        {
            return unlockFolderRecursively(folderName: itemName, password: password, username: username)
        }

        do
        {
            let db = try Connection(DatabaseManager.databaseURL.path)
            try db.run("PRAGMA foreign_keys = ON;")

            // check for direct lock first
            let selectSQL = "SELECT password_hash FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
            let selectStmt = try db.prepare(selectSQL, Int64(_userId), itemType, itemName)

            var _storedHash: String? = nil
            if let row = selectStmt.makeIterator().next()
            {
                _storedHash = row[0] as? String
            }

            // if directly locked, verify password and remove lock
            if let _hash = _storedHash
            {
                if PasswordHash.verify(password: password, stored: _hash)
                {
                    let deleteSQL = "DELETE FROM locked_items WHERE user_id=? AND item_type=? AND item_name=?;"
                    _ = try db.run(deleteSQL, Int64(_userId), itemType, itemName)
                    return true
                }
                return false
            }

            // not directly locked, check if parent folder is locked
            if itemType == "set"
            {
                return verifyParentFolderPassword(setName: itemName, password: password, username: username)
            }

            return false
        }
        catch
        {
            return false
        }
    }
    
    // unlock folder and all children that share the same password
    private static func unlockFolderRecursively(folderName: String, password: String, username: String) -> Bool
    {
        let _root = DatabaseManager.userFolderURL(username: username)

        guard let _folderURL = findFolderURL(named: folderName, under: _root) else
        {
            return false
        }

        guard let _userId = getUserId(for: username) else
        {
            return false
        }

        do
        {
            let db = try Connection(DatabaseManager.databaseURL.path)
            try db.run("PRAGMA foreign_keys = ON;")

            // verify the folder's password first
            let verifySQL = "SELECT password_hash FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
            let verifyStmt = try db.prepare(verifySQL, Int64(_userId), "folder", folderName)

            guard let verifyRow = verifyStmt.makeIterator().next() else
            {
                return false
            }

            guard let _hash = verifyRow[0] as? String else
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
            let deleteSQL = "DELETE FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? AND password_hash=?;"

            for _item in _allItems
            {
                _ = try? db.run(deleteSQL, Int64(_userId), _item.type, _item.name, _hash)
            }

            return true
        }
        catch
        {
            return false
        }
    }
    
    // verify password against parent folder (for sets locked by parent)
    private static func verifyParentFolderPassword(setName: String, password: String, username: String) -> Bool
    {
        let _root = DatabaseManager.userFolderURL(username: username)

        guard let _setURL = findSetFileURLForParentCheck(named: setName, under: _root) else
        {
            return false
        }

        guard let _userId = getUserId(for: username) else
        {
            return false
        }

        let _pathComponents = _setURL.pathComponents
        let _rootComponents = _root.pathComponents

        guard _pathComponents.count > _rootComponents.count else
        {
            return false
        }

        do
        {
            let db = try Connection(DatabaseManager.databaseURL.path)
            try db.run("PRAGMA foreign_keys = ON;")

            // walk up the tree checking each parent folder
            for _i in (_rootComponents.count..<(_pathComponents.count - 1)).reversed()
            {
                let _folderName = _pathComponents[_i]

                let sql = "SELECT password_hash FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
                let stmt = try db.prepare(sql, Int64(_userId), "folder", _folderName)

                if let row = stmt.makeIterator().next(), let _storedHash = row[0] as? String
                {
                    if PasswordHash.verify(password: password, stored: _storedHash)
                    {
                        return true
                    }
                }
            }

            return false
        }
        catch
        {
            return false
        }
    }
    
    // verify password without unlocking (checks direct lock or parent)
    public static func verifyPassword(itemType: String, itemName: String, password: String, username: String) -> Bool
    {
        guard let _userId = getUserId(for: username) else
        {
            return false
        }

        do
        {
            let db = try Connection(DatabaseManager.databaseURL.path)
            try db.run("PRAGMA foreign_keys = ON;")

            // check direct lock first
            let sql = "SELECT password_hash FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
            let stmt = try db.prepare(sql, Int64(_userId), itemType, itemName)

            if let row = stmt.makeIterator().next(), let _storedHash = row[0] as? String
            {
                return PasswordHash.verify(password: password, stored: _storedHash)
            }

            // not directly locked, check parent folder
            if itemType == "set"
            {
                return verifyParentFolderPassword(setName: itemName, password: password, username: username)
            }

            // folders can also be locked by parent
            return verifyParentFolderPassword(folderName: itemName, password: password, username: username)
        }
        catch
        {
            // fall back to parent checks (keeps behaviour forgiving if DB open fails)
            if itemType == "set"
            {
                return verifyParentFolderPassword(setName: itemName, password: password, username: username)
            }
            return verifyParentFolderPassword(folderName: itemName, password: password, username: username)
        }
    }
    
    // verify password against parent folder (for folders locked by parent)
    private static func verifyParentFolderPassword(folderName: String, password: String, username: String) -> Bool
    {
        let _root = DatabaseManager.userFolderURL(username: username)

        guard let _folderURL = findFolderURLForParentCheck(named: folderName, under: _root) else
        {
            return false
        }

        guard let _userId = getUserId(for: username) else
        {
            return false
        }

        let _pathComponents = _folderURL.pathComponents
        let _rootComponents = _root.pathComponents

        guard _pathComponents.count > _rootComponents.count else
        {
            return false
        }

        do
        {
            let db = try Connection(DatabaseManager.databaseURL.path)
            try db.run("PRAGMA foreign_keys = ON;")

            // check each parent folder from closest to root
            for _i in (_rootComponents.count..<(_pathComponents.count - 1)).reversed()
            {
                let _parentFolderName = _pathComponents[_i]

                let sql = "SELECT password_hash FROM locked_items WHERE user_id=? AND item_type=? AND item_name=? LIMIT 1;"
                let stmt = try db.prepare(sql, Int64(_userId), "folder", _parentFolderName)

                if let row = stmt.makeIterator().next(), let _storedHash = row[0] as? String
                {
                    if PasswordHash.verify(password: password, stored: _storedHash)
                    {
                        return true
                    }
                }
            }

            return false
        }
        catch
        {
            return false
        }
    }
    
    // get user ID from username
    private static func getUserId(for username: String) -> Int?
    {
        do
        {
            let db = try Connection(DatabaseManager.databaseURL.path)
            try db.run("PRAGMA foreign_keys = ON;")

            let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
            let stmt = try db.prepare(sql, username)

            if let row = stmt.makeIterator().next()
            {
                if let v = row[0] as? Int64 { return Int(v) }
                if let v = row[0] as? Int { return v }
            }
            return nil
        }
        catch
        {
            return nil
        }
    }
}

