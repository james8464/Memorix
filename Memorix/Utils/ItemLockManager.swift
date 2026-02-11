import Foundation
import SQLite

// item lock helpers
public struct ItemLockManager
{

    // checks whether is locked
    public static func isLocked(itemType: String, itemName: String, username: String) -> Bool //OBJECTIVE FS-3.4
    {
        // check direct lock first
        if isDirectlyLocked(itemType: itemType, itemName: itemName, username: username)
        {
            return true
        }

        // check parent folder lock
        if itemType == "set"
        {
            return isLockedByParentFolder(setName: itemName, username: username)
        }

        // check parent folder lock for folders
        return isLockedByParentFolder(folderName: itemName, username: username)
    }

    // checks whether is directly locked
    private static func isDirectlyLocked(itemType: String, itemName: String, username: String) -> Bool
    {
        // get user id
        guard let _userId = getUserId(for: username)
        else
        {
            return false
        }

        do
        {
            // check database for direct lock
            let _database: Connection = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            let _sql: String =
                """
                SELECT 1
                FROM locked_items
                WHERE user_id=? AND item_type=? AND item_name=?
                LIMIT 1;
                """

            // run lock lookup
            let _statement = try _database.prepare(_sql, Int64(_userId), itemType, itemName)
            return _statement.makeIterator().next() != nil
        }
        catch
        {
            return false
        }
    }

    // checks whether is locked by parent folder
    private static func isLockedByParentFolder(setName: String, username: String) -> Bool
    {
        // find set file location
        let _root = DatabaseManager.userFolderURL(username: username)

        guard let _setURL = findSetFileURLForParentCheck(named: setName, under: _root)
        else
        {
            return false
        }

        // get path components
        let _pathComponents = _setURL.pathComponents
        let _rootComponents = _root.pathComponents

        // check if set is inside user folder

        // check each parent folder
        var _currentPath = _root

        for _i in _rootComponents.count..<(_pathComponents.count - 1)
        {
            _currentPath = _currentPath.appendingPathComponent(_pathComponents[_i], isDirectory: true)
            let _folderName = _pathComponents[_i]

            // check this parent folder
            if isDirectlyLocked(itemType: "folder", itemName: _folderName, username: username)
            {
                return true
            }
        }

        return false
    }

    // checks whether is locked by parent folder
    private static func isLockedByParentFolder(folderName: String, username: String) -> Bool
    {
        // find user root folder
        let _root = DatabaseManager.userFolderURL(username: username)

        guard let _folderURL = findFolderURLForParentCheck(named: folderName, under: _root)
        else
        {
            return false
        }

        let _pathComponents = _folderURL.pathComponents
        let _rootComponents = _root.pathComponents

        // check each parent folder
        var _currentPath = _root

        for _i in _rootComponents.count..<(_pathComponents.count - 1)
        {
            _currentPath = _currentPath.appendingPathComponent(_pathComponents[_i], isDirectory: true)
            let _folderName = _pathComponents[_i]

            // check this parent folder
            if isDirectlyLocked(itemType: "folder", itemName: _folderName, username: username)
            {
                return true
            }
        }

        return false
    }

    // finds set file urlfor parent check
    private static func findSetFileURLForParentCheck(named name: String, under root: URL) -> URL?
    {
        // search for json files
        let _fileManager = FileManager.default

        // walk files under root
        let _enumeratorKeys: [URLResourceKey] = [.isRegularFileKey]
        let _enumeratorOptions: FileManager.DirectoryEnumerationOptions = [.skipsHiddenFiles]
        if let _enumerator = _fileManager.enumerator(at: root, includingPropertiesForKeys: _enumeratorKeys, options: _enumeratorOptions)
        {
            for case let _url as URL in _enumerator
            {
                // check if this is a json file with matching name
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
                    // assume not a file if check fails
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

    // finds folder urlfor parent check
    private static func findFolderURLForParentCheck(named name: String, under root: URL) -> URL?
    {
        return findFolderURL(named: name, under: root)
    }

    // locks item
    public static func lockItem(itemType: String, itemName: String, password: String, username: String) -> Bool //OBJECTIVE FS-3.1
    {
        // get user id
        guard let _userId = getUserId(for: username)
        else
        {
            return false
        }

        // folders lock all children
        if itemType == "folder"
        {
            return lockFolderRecursively(folderName: itemName, password: password, username: username)
        }

        // sets get locked directly
        let _passwordHash = PasswordHash.hash(password: password)
        let _sql: String =
            """
            INSERT OR REPLACE INTO locked_items (user_id, item_type, item_name, password_hash)
            VALUES (?, ?, ?, ?);
            """

        do
        {
            let _database: Connection = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            // write lock entry
            try _database.run(_sql, Int64(_userId), itemType, itemName, _passwordHash)
            return true
        }
        catch
        {
            return false
        }
    }


    // locks folder recursively
    private static func lockFolderRecursively(folderName: String, password: String, username: String) -> Bool //OBJECTIVE FS-3.2
    {
        // find folder location
        let _root = DatabaseManager.userFolderURL(username: username)

        guard let _folderURL = findFolderURL(named: folderName, under: _root)
        else
        {
            return false
        }

        // hash password
        let _passwordHash = PasswordHash.hash(password: password)

        // get user id
        guard let _userId = getUserId(for: username)
        else
        {
            return false
        }

        // collect all items to lock
        let _fileManager = FileManager.default
        var _allItems: [(type: String, name: String)] = []

        // find all sets and folders
        let _enumeratorKeys: [URLResourceKey] = [.isDirectoryKey, .isRegularFileKey]
        let _enumeratorOptions: FileManager.DirectoryEnumerationOptions = [.skipsHiddenFiles]
        if let _enumerator = _fileManager.enumerator(at: _folderURL, includingPropertiesForKeys: _enumeratorKeys, options: _enumeratorOptions)
        {
            for case let _url as URL in _enumerator
            {
                // skip usersettings files
                let _lowerName = _url.lastPathComponent.lowercased()
                if _lowerName == "usersettings" || _lowerName == "usersettings.json"
                {
                    continue
                }

                // check if folder or json file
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
                    // assume not directory if check fails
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

        // include parent folder
        _allItems.insert((type: "folder", name: folderName), at: 0)

        // lock with same password
        let _sql: String =
            """
            INSERT OR REPLACE INTO locked_items (user_id, item_type, item_name, password_hash)
            VALUES (?, ?, ?, ?);
            """

        do
        {
            let _database: Connection = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            var _success = true

            // lock each collected item
            for _item in _allItems
            {
                do {
                    try _database.run(_sql, Int64(_userId), _item.type, _item.name, _passwordHash)
                }
                catch {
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

    // finds folder url
    private static func findFolderURL(named name: String, under root: URL) -> URL?
    {
        let _fileManager = FileManager.default

        if let _enumerator = _fileManager.enumerator(at: root, includingPropertiesForKeys: [ .isDirectoryKey ], options: [ .skipsHiddenFiles ])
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
                    // assume not directory if check fails
                }

                if _isDir && _url.lastPathComponent == name
                {
                    return _url
                }
            }
        }

        return nil
    }

    // unlocks item
    public static func unlockItem(itemType: String, itemName: String, password: String, username: String) -> Bool //OBJECTIVE FS-3.4
    {
        // get user id
        guard let _userId = getUserId(for: username)
        else
        {
            return false
        }

        // folders unlock all children
        if itemType == "folder"
        {
            return unlockFolderRecursively(folderName: itemName, password: password, username: username)
        }

        do
        {
            // check database
            let _database: Connection = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            // check direct lock first
            let _selectSQL: String =
                """
                SELECT password_hash
                FROM locked_items
                WHERE user_id=? AND item_type=? AND item_name=?
                LIMIT 1;
                """

            let _selectStatement = try _database.prepare(_selectSQL, Int64(_userId), itemType, itemName)

            var _storedHash: String? = nil
            if let _row = _selectStatement.makeIterator().next()
            {
                _storedHash = _row[0] as? String
            }

            // if directly locked, verify password and remove lock
            if let _hash = _storedHash
            {
                if PasswordHash.verify(password: password, stored: _hash)
                {
                    let _deleteSQL: String =
                        """
                        DELETE FROM locked_items
                        WHERE user_id=? AND item_type=? AND item_name=?;
                        """

                    // remove lock entry
                    _ = try _database.run(_deleteSQL, Int64(_userId), itemType, itemName)
                    return true
                }
                return false
            }

            // check parent folder if not directly locked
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

    // unlocks folder recursively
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

        do
        {
            let _database: Connection = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            // verify folder password first
            let _verifySQL: String =
                """
                SELECT password_hash
                FROM locked_items
                WHERE user_id=? AND item_type=? AND item_name=?
                LIMIT 1;
                """

            let _verifyStatement = try _database.prepare(_verifySQL, Int64(_userId), "folder", folderName)

            guard let _verifyRow = _verifyStatement.makeIterator().next()
            else
            {
                return false
            }

            guard let _hash = _verifyRow[0] as? String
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

            // walk folder contents
            if let _enumerator = _fileManager.enumerator(at: _folderURL, includingPropertiesForKeys: [ .isDirectoryKey, .isRegularFileKey ], options: [ .skipsHiddenFiles ])
            {
                for case let _url as URL in _enumerator
                {
                    // skip usersettings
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
                        // assume not directory if check fails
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

            // include parent folder
            _allItems.insert((type: "folder", name: folderName), at: 0)

            // unlock items with same password hash
            let _deleteSQL: String =
                """
                DELETE FROM locked_items
                WHERE user_id=? AND item_type=? AND item_name=? AND password_hash=?;
                """

            for _item in _allItems
            {
                do {
                    _ = try _database.run(_deleteSQL, Int64(_userId), _item.type, _item.name, _hash)
                }
                catch {
                    _ = error
                }
            }

            return true
        }
        catch
        {
            return false
        }
    }


    // processes verify parent folder password
    private static func verifyParentFolderPassword(setName: String, password: String, username: String) -> Bool
    {
        // find set file location
        let _root = DatabaseManager.userFolderURL(username: username)

        guard let _setURL = findSetFileURLForParentCheck(named: setName, under: _root)
        else
        {
            return false
        }

        // get user id
        guard let _userId = getUserId(for: username)
        else
        {
            return false
        }

        // get path components
        let _pathComponents = _setURL.pathComponents
        let _rootComponents = _root.pathComponents

        // check if set is inside user folder

        do
        {
            let _database: Connection = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            // check each parent folder
            for _i in (_rootComponents.count..<(_pathComponents.count - 1)).reversed()
            {
                let _folderName = _pathComponents[_i]

                let _sql: String =
                    """
                    SELECT password_hash
                    FROM locked_items
                    WHERE user_id=? AND item_type=? AND item_name=?
                    LIMIT 1;
                    """

                let _statement = try _database.prepare(_sql, Int64(_userId), "folder", _folderName)

                if let _row = _statement.makeIterator().next(), let _storedHash = _row[0] as? String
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


    // processes verify password
    public static func verifyPassword(itemType: String, itemName: String, password: String, username: String) -> Bool //OBJECTIVE FS-3.5
    {
        // get user id
        guard let _userId = getUserId(for: username)
        else
        {
            return false
        }

        do
        {
            // check database
            let _database: Connection = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            // check direct lock first
            let _sql: String =
                """
                SELECT password_hash
                FROM locked_items
                WHERE user_id=? AND item_type=? AND item_name=?
                LIMIT 1;
                """

            let _statement = try _database.prepare(_sql, Int64(_userId), itemType, itemName)

            if let _row = _statement.makeIterator().next(), let _storedHash = _row[0] as? String
            {
                return PasswordHash.verify(password: password, stored: _storedHash)
            }

            // fall back to parent folder check
            if itemType == "set"
            {
                return verifyParentFolderPassword(setName: itemName, password: password, username: username)
            }

            // folders can also be locked by parent
            return verifyParentFolderPassword(folderName: itemName, password: password, username: username)
        }
        catch
        {
            // fallback to parent checks if database fails
            if itemType == "set"
            {
                return verifyParentFolderPassword(setName: itemName, password: password, username: username)
            }
            return verifyParentFolderPassword(folderName: itemName, password: password, username: username)
        }
    }

    // processes verify parent folder password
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

        do
        {
            let _database: Connection = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            // check each parent folder from closest to root
            for _i in (_rootComponents.count..<(_pathComponents.count - 1)).reversed()
            {
                let _parentFolderName = _pathComponents[_i]

                let _sql: String =
                    """
                    SELECT password_hash
                    FROM locked_items
                    WHERE user_id=? AND item_type=? AND item_name=?
                    LIMIT 1;
                    """

                let _statement = try _database.prepare(_sql, Int64(_userId), "folder", _parentFolderName)

                if let _row = _statement.makeIterator().next(), let _storedHash = _row[0] as? String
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

    // gets user id
    private static func getUserId(for username: String) -> Int?
    {
        do
        {
            // query database for user id
            let _database: Connection = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            let _sql: String =
                """
                SELECT id
                FROM users
                WHERE username=?
                LIMIT 1;
                """

            let _statement = try _database.prepare(_sql, username)

            // decode id from row
            if let _row = _statement.makeIterator().next()
            {
                if let _v = _row[0] as? Int64
                {
                    return Int(_v)
                }
                if let _v = _row[0] as? Int
                {
                    return _v
                }
            }
            return nil
        }
        catch
        {
            return nil
        }
    }
}
