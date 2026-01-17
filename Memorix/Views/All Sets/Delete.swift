// humanised

import SwiftUI
import SQLite3
import Foundation

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension AllSetsActions
{
    static func delete(_ node: Node, selectionPath: [Node], skipPasswordCheck: Bool = false)
    {
        guard let _root = resolveUserRoot(),
              let _username = UserSession.currentUsername
        else
        {
            notImplemented("No current user session; cannot delete")
            return
        }

        if skipPasswordCheck
        {
            performDelete(node: node, selectionPath: selectionPath, root: _root)
            return
        }
        
        let _itemType: String
        let _itemName: String
        switch node
        {
        case .folder(let _folder):
            _itemType = "folder"
            _itemName = _folder.name
        case .set(let _set):
            _itemType = "set"
            _itemName = _set.name
        }
        
        requireUnlockIfLocked(itemType: _itemType, itemName: _itemName, username: _username)
        {
            performDelete(node: node, selectionPath: selectionPath, root: _root)
        }
    }
    
    private static func performDelete(node: Node, selectionPath: [Node], root: URL)
    {
        let _fileManager = FileManager.default

        switch node
        {
        case .folder(_):
            let _folderURL = buildFolderURL(from: selectionPath, under: root)
            guard let _url = _folderURL else
            {
                Sound.error()
                rr_showInfo(title: "Delete Failed", message: "Could not locate the folder to delete.")
                return
            }

            if _url.standardizedFileURL == root.standardizedFileURL
            {
                Sound.error()
                rr_showInfo(title: "Not Allowed", message: "You can't delete your main user folder.")
                return
            }

            do
            {
                var _resourceValues = URLResourceValues()
                _resourceValues.isUserImmutable = false
                var _folderURL = _url
                do
                {
                    try _folderURL.setResourceValues(_resourceValues)
                }
                catch
                {
                }
                
                let _folderPath = _url.path
                var _attributes: [FileAttributeKey: Any]? = nil
                do
                {
                    _attributes = try FileManager.default.attributesOfItem(atPath: _folderPath)
                }
                catch
                {
                }
                if let _currentPerms = _attributes?[.posixPermissions] as? NSNumber
                {
                    let _currentValue = _currentPerms.uintValue
                    let _writeBit: UInt = 0o200
                    let _newPerms = _currentValue | _writeBit
                    let _newPermsNumber = NSNumber(value: _newPerms)
                    do
                    {
                        try FileManager.default.setAttributes([.posixPermissions: _newPermsNumber], ofItemAtPath: _folderPath)
                    }
                    catch
                    {
                        // if setting attributes fails, just continue
                    }
                }
                
                try _fileManager.removeItem(at: _url)
                dbDeleteFolderHierarchy(at: _url)
                si_deleteFolderSubtree(folderURL: _url)
                
                AllSetsActions.notifyDataChanged()
                Sound.delete()
            }
            catch
            {
                Sound.error()
                rr_showInfo(title: "Delete Failed", message: "Failed to delete folder: \(error.localizedDescription)")
            }

        case .set(let _set):
            // build the exact path to the set being deleted using the selection path
            let _setURL = buildSetURL(from: selectionPath, under: root)
            
            if let _url = _setURL
            {
                // verify file exists
                if !_fileManager.fileExists(atPath: _url.path)
                {
                    Sound.error()
                    rr_showInfo(title: "Delete Failed", message: "Set file not found at expected location.")
                return
            }

            do
            {
                    // check and remove file attributes that might prevent deletion
                    var _resourceValues = URLResourceValues()
                    _resourceValues.isUserImmutable = false
                    var _fileURL = _url
                    do
                    {
                        try _fileURL.setResourceValues(_resourceValues)
                    }
                    catch
                    {
                        // if setting resource values fails, just continue
                    }
                    
                    // also try to make file writable via POSIX permissions
                    let _filePath = _url.path
                    var _attributes: [FileAttributeKey: Any]? = nil
                    do
                    {
                        _attributes = try FileManager.default.attributesOfItem(atPath: _filePath)
                    }
                    catch
                    {
                    }
                    if let _currentPerms = _attributes?[.posixPermissions] as? NSNumber
                    {
                        let _newPerms = _currentPerms.uintValue | 0o200 // add write permission for owner
                        do
                        {
                            try FileManager.default.setAttributes([.posixPermissions: NSNumber(value: _newPerms)], ofItemAtPath: _filePath)
                        }
                        catch
                        {
                        }
                    }
                    
                try _fileManager.removeItem(at: _url)
                deleteFlashcardSetRecord(filePath: _url.path)
                si_deleteSetNode(fileURL: _url)
                    
                AllSetsActions.notifyDataChanged()
                Sound.delete()
            }
            catch
            {
                    Sound.error()
                    rr_showInfo(title: "Delete Failed", message: "Failed to delete set: \(error.localizedDescription)")
                }
            }
            else
        {
                // fallback to name-based search if selection path doesn't work
                guard let _fallbackUrl = findSetFileURL(named: _set.name, under: root) else
            {
                Sound.error()
                    rr_showInfo(title: "Delete Failed", message: "Could not locate the set file to delete.")
                return
            }
                
                do
                {
                    // check and remove file attributes that might prevent deletion
                    var _resourceValues = URLResourceValues()
                    _resourceValues.isUserImmutable = false
                    var _fileURL = _fallbackUrl
                    do
                    {
                        try _fileURL.setResourceValues(_resourceValues)
                    }
                    catch
                    {
                        // if setting resource values fails, just continue
                    }
                    
                    // also try to make file writable via POSIX permissions
                    let _filePath = _fallbackUrl.path
                    var _attributes: [FileAttributeKey: Any]? = nil
                    do
                    {
                        _attributes = try FileManager.default.attributesOfItem(atPath: _filePath)
                    }
                    catch
                    {
                    }
                    if let _currentPerms = _attributes?[.posixPermissions] as? NSNumber
                    {
                        let _newPerms = _currentPerms.uintValue | 0o200 // add write permission for owner
                        do
                        {
                            try FileManager.default.setAttributes([.posixPermissions: NSNumber(value: _newPerms)], ofItemAtPath: _filePath)
                        }
                        catch
                        {
                        }
                    }
                    
                    try _fileManager.removeItem(at: _fallbackUrl)
                    deleteFlashcardSetRecord(filePath: _fallbackUrl.path)
                    si_deleteSetNode(fileURL: _fallbackUrl)
                    
                AllSetsActions.notifyDataChanged()
                Sound.delete()
            }
            catch
            {
                    Sound.error()
                    rr_showInfo(title: "Delete Failed", message: "Failed to delete set: \(error.localizedDescription)")
                }
            }
            }
        }
    
    // legacy delete function for backward compatibility
    // deletes the provided node from disk, database, and search index
    static func delete(_ node: Node)
    {
        delete(node, selectionPath: [])
    }
}

extension AllSetsActions
{
    // delete the flashcard_set row for a file path from the database
    fileprivate static func deleteFlashcardSetRecord(filePath: String)
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            // -- debug messages removed --
            return
        }

        var _db: OpaquePointer? = nil
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            // -- debug messages removed --
            return
        }

        defer
        {
            if let _dbUnwrapped = _db
            {
                sqlite3_close(_dbUnwrapped)
            }
        }

        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        // resolve set id first
        var _setId: Int64 = 0
        var _stmt: OpaquePointer? = nil
        if sqlite3_prepare_v2(_db, "SELECT id FROM flashcard_sets WHERE file_path=? LIMIT 1;", -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, (filePath as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _setId = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }
        if _setId != 0
        {
            // delete progress rows referencing flashcards of this set
            var _dStmt: OpaquePointer?
            let _delProg = "DELETE FROM flashcard_progress WHERE flashcard_id IN (SELECT id FROM flashcards WHERE set_id=?);"
            if sqlite3_prepare_v2(_db, _delProg, -1, &_dStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_dStmt, 1, _setId)
                _ = sqlite3_step(_dStmt)
                sqlite3_finalize(_dStmt)
            }
            // delete per-set aggregates
            if sqlite3_prepare_v2(_db, "DELETE FROM set_progress WHERE set_id=?;", -1, &_dStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_dStmt, 1, _setId)
                _ = sqlite3_step(_dStmt)
                sqlite3_finalize(_dStmt)
            }
            
            // delete Memory Ladder data for this set
            // delete ladder round items (references flashcards)
            if sqlite3_prepare_v2(_db, "DELETE FROM ladder_round_items WHERE flashcard_id IN (SELECT id FROM flashcards WHERE set_id=?);", -1, &_dStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_dStmt, 1, _setId)
                _ = sqlite3_step(_dStmt)
                sqlite3_finalize(_dStmt)
            }
            
            // delete ladder rounds (references sessions)
            if sqlite3_prepare_v2(_db, "DELETE FROM ladder_rounds WHERE session_id IN (SELECT id FROM ladder_sessions WHERE set_id=?);", -1, &_dStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_dStmt, 1, _setId)
                _ = sqlite3_step(_dStmt)
                sqlite3_finalize(_dStmt)
            }
            
            // delete ladder sessions for this set
            if sqlite3_prepare_v2(_db, "DELETE FROM ladder_sessions WHERE set_id=?;", -1, &_dStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_dStmt, 1, _setId)
                _ = sqlite3_step(_dStmt)
                sqlite3_finalize(_dStmt)
            }
            
            // note: card_difficulty table removed - difficulty now stored in flashcard_progress.avg_difficulty
            
            // delete Quiz sessions for this set
            if sqlite3_prepare_v2(_db, "DELETE FROM quiz_sessions WHERE set_id=?;", -1, &_dStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_dStmt, 1, _setId)
                _ = sqlite3_step(_dStmt)
                sqlite3_finalize(_dStmt)
            }

            // delete Flashcard Review sessions for this set
            if sqlite3_prepare_v2(_db, "DELETE FROM flashcard_review_sessions WHERE set_id=?;", -1, &_dStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_dStmt, 1, _setId)
                _ = sqlite3_step(_dStmt)
                sqlite3_finalize(_dStmt)
            }

            // delete flashcards for this set
            if sqlite3_prepare_v2(_db, "DELETE FROM flashcards WHERE set_id=?;", -1, &_dStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_dStmt, 1, _setId)
                _ = sqlite3_step(_dStmt)
                sqlite3_finalize(_dStmt)
            }
            // finally delete the set row
            if sqlite3_prepare_v2(_db, "DELETE FROM flashcard_sets WHERE id=?;", -1, &_dStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_dStmt, 1, _setId)
                _ = sqlite3_step(_dStmt)
                sqlite3_finalize(_dStmt)
            }
            
            // delete locked_items record for this set
            // extract set name from file path (filename without extension)
            let _setName = URL(fileURLWithPath: filePath).deletingPathExtension().lastPathComponent
            guard let _username = UserSession.currentUsername,
                  let _userId = dbUserId(for: _username, db: _db) else
            {
                return
            }
            
            var _lockStmt: OpaquePointer?
            if sqlite3_prepare_v2(_db, "DELETE FROM locked_items WHERE user_id=? AND item_type='set' AND item_name=?;", -1, &_lockStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_lockStmt, 1, Int64(_userId))
                sqlite3_bind_text(_lockStmt, 2, (_setName as NSString).utf8String, -1, SQLITE_TRANSIENT)
                _ = sqlite3_step(_lockStmt)
                sqlite3_finalize(_lockStmt)
            }
        }
        else
        {
            // -- debug messages removed --
        }
    }
}

extension AllSetsActions
{
    // builds the exact folder URL from the selection path
    fileprivate static func buildFolderURL(from selectionPath: [Node], under root: URL) -> URL?
    {
        // start with the root URL
        var _currentURL = root
        
        // skip the first element (root folder) since it's already included in the root URL
        // walk through the remaining selection path to build the exact path
        for _node in selectionPath.dropFirst()
        {
            _currentURL = _currentURL.appendingPathComponent(_node.name, isDirectory: true)
        }
        
        // verify the path exists and is a directory
        let _fileManager = FileManager.default
        var _isDirectory: ObjCBool = false
        if _fileManager.fileExists(atPath: _currentURL.path, isDirectory: &_isDirectory) && _isDirectory.boolValue
        {
            return _currentURL
        }
        
        return nil
    }
    
    // builds the exact set file URL from the selection path
    fileprivate static func buildSetURL(from selectionPath: [Node], under root: URL) -> URL?
    {
        guard !selectionPath.isEmpty else
        {
            return nil
        }
        
        // start with the root URL
        var _currentURL = root
        
        // build the path up to the parent folder (everything except the last node)
        let _parentPath = selectionPath.dropLast()
        
        for _node in _parentPath.dropFirst() // skip root
        {
            _currentURL = _currentURL.appendingPathComponent(_node.name, isDirectory: true)
        }
        
        // the last node should be the set
        guard let _lastNode = selectionPath.last,
              case .set(let _set) = _lastNode
        else
        {
            return nil
        }
        
        // build the file URL with .json extension
        let _setURL = _currentURL
            .appendingPathComponent(_set.name)
            .appendingPathExtension("json")
        
        // verify the file exists
        let _fileManager = FileManager.default
        if _fileManager.fileExists(atPath: _setURL.path)
        {
            return _setURL
        }
        else
        {
            return nil
        }
    }
    
    // finds a folder by name in the hierarchy, returning the first match
    // this is a temporary solution - ideally we should pass the exact path
    fileprivate static func findFolderInHierarchy(named folderName: String, under root: URL) -> URL?
    {
        let _fileManager = FileManager.default
        
        // first check if it's a direct child of root
        let _directPath = root.appendingPathComponent(folderName, isDirectory: true)
        var _isDirectory: ObjCBool = false
        if _fileManager.fileExists(atPath: _directPath.path, isDirectory: &_isDirectory) && _isDirectory.boolValue
        {
            return _directPath
        }
        
        // if not found as direct child, search recursively
        return findFolderRecursively(named: folderName, in: root)
    }
    
    // recursively searches for a folder by name
    fileprivate static func findFolderRecursively(named folderName: String, in directory: URL) -> URL?
    {
        let _fileManager = FileManager.default
        
        do
        {
            let _contents = try _fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isDirectoryKey], options: [])
            
            for _item in _contents
            {
                var _isDirectory: ObjCBool = false
                if _fileManager.fileExists(atPath: _item.path, isDirectory: &_isDirectory) && _isDirectory.boolValue
                {
                    if _item.lastPathComponent == folderName
                    {
                        // -- debug messages removed --
                        return _item
                    }
                    
                    // recursively search in subdirectories
                    if let _found = findFolderRecursively(named: folderName, in: _item)
                    {
                        return _found
                    }
                }
            }
        }
        catch
        {
            // -- debug messages removed --
        }
        
        return nil
    }
    
    // delete a folder hierarchy from the database using its url
    fileprivate static func dbDeleteFolderHierarchy(at folderURL: URL)
    {
        guard let _root = UserSession.getCurrentUserRoot() else
        {
            return
        }
        let _folderPath = folderURL.path
        let _relativePath = folderURL.path.replacingOccurrences(of: _root.path + "/", with: "")
        let _components = _relativePath.split(separator: "/").map { String($0) }

        var _db: OpaquePointer? = nil
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }

        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            return
        }

        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        defer
        {
            if let _dbUnwrapped = _db
            {
                sqlite3_close(_dbUnwrapped)
            }
        }

        guard let _username = UserSession.currentUsername,
              let _userId = dbUserId(for: _username, db: _db) else
        {
            return
        }

        let _folderId = dbFindFolderId(userId: _userId, components: _components, db: _db)
        if let _folderId
        {
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
            // delete locked_items records for all items in the folder (recursively)
            dbDeleteLockedItemsForFolder(folderURL: folderURL, username: _username, userId: _userId, db: _db)
            
            dbDeleteSetsUnderPath(prefixPath: _folderPath, db: _db)
            dbDeleteSetsUnderFolderId(_folderId, db: _db)
            dbDeleteFolderById(_folderId, db: _db)
        }
    }
    
    // deletes all locked_items records for a folder and all its children recursively
    fileprivate static func dbDeleteLockedItemsForFolder(folderURL: URL, username: String, userId: Int, db: OpaquePointer?)
    {
        let _fileManager = FileManager.default
        var _allItems: [(type: String, name: String)] = []
        
        // get the folder name itself
        let _folderName = folderURL.lastPathComponent
        _allItems.append((type: "folder", name: _folderName))
        
        // enumerate all items recursively in the folder
        if let _enumerator = _fileManager.enumerator(
            at: folderURL,
            includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        )
        {
            for case let _url as URL in _enumerator
            {
                // skip userSettings
                let _itemName = _url.lastPathComponent
                if _itemName.lowercased() == "usersettings" || _itemName.lowercased() == "usersettings.json"
                {
                    continue
                }
                
                var _isDir = false
                do
                {
                    if let _dirValue = try _url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory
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
                    _allItems.append((type: "folder", name: _itemName))
                }
                else if _url.pathExtension.lowercased() == "json"
                {
                    let _setName = _url.deletingPathExtension().lastPathComponent
                    _allItems.append((type: "set", name: _setName))
                }
            }
        }
        
        // delete all locked_items records for these items
        let _deleteSQL = """
            DELETE FROM locked_items
            WHERE user_id=? AND item_type=? AND item_name=?;
            """
        for _item in _allItems
        {
            var _stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, _deleteSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, Int64(userId))
                sqlite3_bind_text(_stmt, 2, (_item.type as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(_stmt, 3, (_item.name as NSString).utf8String, -1, SQLITE_TRANSIENT)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
        }
    }

    // get the user id for a username
    fileprivate static func dbUserId(for username: String, db: OpaquePointer?) -> Int?
    {
        let _sql = """
            SELECT id
            FROM users
            WHERE username=?
            LIMIT 1;
            """
        var _stmt: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) != SQLITE_OK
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

    // find a folder id by walking path components for a user
    fileprivate static func dbFindFolderId(userId: Int, components: [String], db: OpaquePointer?) -> Int?
    {
        var _parent: Int32? = nil
        for _name in components
        {
            if _name.isEmpty
            {
                continue
            }
            let _sql = _parent == nil
                ? """
                    SELECT id
                    FROM folders
                    WHERE user_id=? AND parent_id IS NULL AND name=?
                    LIMIT 1;
                    """
                : """
                    SELECT id
                    FROM folders
                    WHERE user_id=? AND parent_id=? AND name=?
                    LIMIT 1;
                    """
            var _stmt: OpaquePointer? = nil
            if sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) != SQLITE_OK
            {
                return nil
            }
            defer
            {
                sqlite3_finalize(_stmt)
            }
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if let _parentValue = _parent
            {
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(_parentValue))
                sqlite3_bind_text(_stmt, 3, (_name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            }
            else
            {
                sqlite3_bind_text(_stmt, 2, (_name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            }
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _parent = sqlite3_column_int(_stmt, 0)
            }
            else
            {
                return nil
            }
        }
        if let _parentValue = _parent
        {
            return Int(_parentValue)
        }
        return nil
    }

    // delete a folder by id
    fileprivate static func dbDeleteFolderById(_ folderId: Int, db: OpaquePointer?)
    {
        let _sql = """
            DELETE FROM folders
            WHERE id=?;
            """
        var _stmt: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) != SQLITE_OK
        {
            return
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(folderId))
        _ = sqlite3_step(_stmt)
    }

    // delete set records whose file path starts with a prefix
    fileprivate static func dbDeleteSetsUnderPath(prefixPath: String, db: OpaquePointer?)
    {
        let _likePrefix = prefixPath.hasSuffix("/") ? prefixPath + "%" : prefixPath + "/%"

        // use a transaction to ensure consistency
        _ = sqlite3_exec(db, "BEGIN IMMEDIATE;", nil, nil, nil)

        // 1) delete per-flashcard progress for flashcards whose set's file_path matches the prefix
        // get set IDs first
        var _setIds: [Int64] = []
        var _stmt: OpaquePointer?
        let _getSetIdsSQL = """
            SELECT id
            FROM flashcard_sets
            WHERE file_path LIKE ?;
            """
        if sqlite3_prepare_v2(db, _getSetIdsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, (_likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                _setIds.append(sqlite3_column_int64(_stmt, 0))
            }
            sqlite3_finalize(_stmt)
        }
        
        // get flashcard IDs for these sets
        var _flashcardIds: [Int64] = []
        for _setId in _setIds
        {
            let _getFlashcardIdsSQL = """
                SELECT id
                FROM flashcards
                WHERE set_id=?;
                """
            if sqlite3_prepare_v2(db, _getFlashcardIdsSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _setId)
                while sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _flashcardIds.append(sqlite3_column_int64(_stmt, 0))
                }
                sqlite3_finalize(_stmt)
            }
        }
        
        // delete progress for these flashcards
        for _flashcardId in _flashcardIds
        {
            let _deleteProgressSQL = """
                DELETE FROM flashcard_progress
                WHERE flashcard_id=?;
                """
            if sqlite3_prepare_v2(db, _deleteProgressSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _flashcardId)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
        }

        // delete per-set aggregates
        _stmt = nil
        let _setProgressSQL = """
            DELETE FROM set_progress
            WHERE set_id IN (
                SELECT id
                FROM flashcard_sets
                WHERE file_path LIKE ?
            );
            """
        if sqlite3_prepare_v2(db, _setProgressSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, (_likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }

        // delete quiz sessions for matching sets
        _stmt = nil
        let _quizSessionsSQL = """
            DELETE FROM quiz_sessions
            WHERE set_id IN (
                SELECT id
                FROM flashcard_sets
                WHERE file_path LIKE ?
            );
            """
        if sqlite3_prepare_v2(db, _quizSessionsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, (_likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }

        // delete flashcard review sessions for matching sets
        _stmt = nil
        let _reviewSessionsSQL = """
            DELETE FROM flashcard_review_sessions
            WHERE set_id IN (
                SELECT id
                FROM flashcard_sets
                WHERE file_path LIKE ?
            );
            """
        if sqlite3_prepare_v2(db, _reviewSessionsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, (_likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }

        // delete Memory Ladder data for matching sets
        // delete ladder round items (references flashcards)
        // use the flashcard IDs we already collected
        for _flashcardId in _flashcardIds
        {
            let _deleteItemsSQL = """
                DELETE FROM ladder_round_items
                WHERE flashcard_id=?;
                """
            if sqlite3_prepare_v2(db, _deleteItemsSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _flashcardId)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
        }
        
        // delete ladder rounds (references sessions)
        _stmt = nil
        let _ladderRoundsSQL = """
            DELETE FROM ladder_rounds
            WHERE session_id IN (
                SELECT id
                FROM ladder_sessions
                WHERE set_id IN (
                    SELECT id
                    FROM flashcard_sets
                    WHERE file_path LIKE ?
                )
            );
            """
        if sqlite3_prepare_v2(db, _ladderRoundsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, (_likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }
        
        // delete ladder sessions for matching sets
        _stmt = nil
        let _ladderSessionsSQL = """
            DELETE FROM ladder_sessions
            WHERE set_id IN (
                SELECT id
                FROM flashcard_sets
                WHERE file_path LIKE ?
            );
            """
        if sqlite3_prepare_v2(db, _ladderSessionsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, (_likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }
        

        // delete TicTacToe and Blocks sessions are handled by CASCADE when sets are deleted
        //    (ttt_sessions.set_id → flashcard_sets.id ON DELETE CASCADE, blocks_sessions.set_id → flashcard_sets.id ON DELETE CASCADE)
        // delete flashcards for matching sets
        _stmt = nil
        let _flashcardsSQL = """
            DELETE FROM flashcards
            WHERE set_id IN (
                SELECT id
                FROM flashcard_sets
                WHERE file_path LIKE ?
            );
            """
        if sqlite3_prepare_v2(db, _flashcardsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, (_likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }

        //  delete the sets themselves
        _stmt = nil
        let _setsSQL = """
            DELETE FROM flashcard_sets
            WHERE file_path LIKE ?;
            """
        if sqlite3_prepare_v2(db, _setsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, (_likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }

        _ = sqlite3_exec(db, "COMMIT;", nil, nil, nil)
    }

    // helper function to collect all subfolder IDs recursively
    fileprivate static func collectSubfolderIds(startingFrom folderId: Int, db: OpaquePointer?) -> [Int64]
    {
        var _allFolderIds: [Int64] = [Int64(folderId)]
        var _toProcess: [Int64] = [Int64(folderId)]
        
        while !_toProcess.isEmpty
        {
            let _currentId = _toProcess.removeFirst()
            let _getChildrenSQL = """
                SELECT id
                FROM folders
                WHERE parent_id=?;
                """
            var _stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, _getChildrenSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _currentId)
                while sqlite3_step(_stmt) == SQLITE_ROW
                {
                    let _childId = sqlite3_column_int64(_stmt, 0)
                    _allFolderIds.append(_childId)
                    _toProcess.append(_childId)
                }
                sqlite3_finalize(_stmt)
            }
        }
        
        return _allFolderIds
    }
    
    // delete set records that belong to a folder subtree by id
    fileprivate static func dbDeleteSetsUnderFolderId(_ folderId: Int, db: OpaquePointer?)
    {
        _ = sqlite3_exec(db, "BEGIN IMMEDIATE;", nil, nil, nil)

        // collect all subfolder IDs recursively
        let _allFolderIds = collectSubfolderIds(startingFrom: folderId, db: db)
        
        // get all set IDs in these folders
        var _setIds: [Int64] = []
        var _stmt: OpaquePointer?
        for _folderId in _allFolderIds
        {
            let _getSetIdsSQL = """
                SELECT id
                FROM flashcard_sets
                WHERE folder_id=?;
                """
            if sqlite3_prepare_v2(db, _getSetIdsSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _folderId)
                while sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _setIds.append(sqlite3_column_int64(_stmt, 0))
                }
                sqlite3_finalize(_stmt)
            }
        }
        
        // get all flashcard IDs for these sets
        var _flashcardIds: [Int64] = []
        for _setId in _setIds
        {
            let _getFlashcardIdsSQL = """
                SELECT id
                FROM flashcards
                WHERE set_id=?;
                """
            if sqlite3_prepare_v2(db, _getFlashcardIdsSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _setId)
                while sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _flashcardIds.append(sqlite3_column_int64(_stmt, 0))
                }
                sqlite3_finalize(_stmt)
            }
        }
        
        // 1) delete per-flashcard progress
        for _flashcardId in _flashcardIds
        {
            let _deleteProgressSQL = """
                DELETE FROM flashcard_progress
                WHERE flashcard_id=?;
                """
            if sqlite3_prepare_v2(db, _deleteProgressSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _flashcardId)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
        }

        // 2) delete per-set aggregates
        for _setId in _setIds
        {
            let _deleteSetProgressSQL = """
                DELETE FROM set_progress
                WHERE set_id=?;
                """
            if sqlite3_prepare_v2(db, _deleteSetProgressSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _setId)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
        }

        // 3) delete flashcards
        for _flashcardId in _flashcardIds
        {
            let _deleteFlashcardSQL = """
                DELETE FROM flashcards
                WHERE id=?;
                """
            if sqlite3_prepare_v2(db, _deleteFlashcardSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _flashcardId)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
        }

        // 4) finally delete the sets themselves
        for _setId in _setIds
        {
            let _deleteSetSQL = """
                DELETE FROM flashcard_sets
                WHERE id=?;
                """
            if sqlite3_prepare_v2(db, _deleteSetSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _setId)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
        }

        _ = sqlite3_exec(db, "COMMIT;", nil, nil, nil)
    }
}

extension AllSetsActions
{
    // delete a specific set node from the search index
    fileprivate static func si_deleteSetNode(fileURL: URL)
    {
        guard UserSession.currentUsername != nil else
        {
            return
        }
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
            if let _dbUnwrapped = _db
            {
                sqlite3_close(_dbUnwrapped)
            }
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        guard let _username = UserSession.currentUsername else
        {
            return
        }
        let _root = DatabaseManager.userFolderURL(username: _username)
        let _rootPath = _root.path.hasSuffix("/") ? _root.path : _root.path + "/"
        let _rel = fileURL.path.replacingOccurrences(of: _rootPath, with: "")
        var _parts = _rel.split(separator: "/").map(String.init)
        guard !_parts.isEmpty else
        {
            return
        }
        let _setName = URL(fileURLWithPath: _parts.removeLast()).deletingPathExtension().lastPathComponent
        guard let _username = UserSession.currentUsername else
        {
            return
        }
        let _uid = SetPersistence.dbUserId(for: _username, db: _db)
        guard let _userId = _uid else
        {
            return
        }
        let _rootId = si_findRootNodeId(userId: _userId, rootName: _root.lastPathComponent, db: _db)
        guard let _rid = _rootId else
        {
            return
        }
        var _parentId: Int64 = _rid
        for _comp in _parts where !_comp.isEmpty
        {
            if let _nextId = si_findChildNodeId(parentId: _parentId, userId: _userId, type: "folder", name: _comp, db: _db)
            {
                _parentId = _nextId
            }
            else
            {
                si_deleteNodesBy(userId: _userId, type: "set", name: _setName, db: _db)
                return
            }
        }
        if let _setNodeId = si_findChildNodeId(parentId: _parentId, userId: _userId, type: "set", name: _setName, db: _db)
        {
            si_deleteNodeById(_setNodeId, db: _db)
        }
        else
        {
            si_deleteNodesBy(userId: _userId, type: "set", name: _setName, db: _db)
        }
    }

    // delete a folder subtree from the search index
    fileprivate static func si_deleteFolderSubtree(folderURL: URL)
    {
        guard UserSession.currentUsername != nil else
        {
            return
        }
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
            if let _dbUnwrapped = _db
            {
                sqlite3_close(_dbUnwrapped)
            }
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        guard let _username = UserSession.currentUsername,
              let _userId = SetPersistence.dbUserId(for: _username, db: _db) else
        {
            return
        }
        let _root = DatabaseManager.userFolderURL(username: _username)
        let _rootPath = _root.path.hasSuffix("/") ? _root.path : _root.path + "/"
        let _rel = folderURL.path.replacingOccurrences(of: _rootPath, with: "")
        let _parts = _rel.split(separator: "/").map(String.init)
        guard let _rid = si_findRootNodeId(userId: _userId, rootName: _root.lastPathComponent, db: _db) else
        {
            return
        }
        var _currentId: Int64 = _rid
        for _comp in _parts where !_comp.isEmpty
        {
            if let _nextId = si_findChildNodeId(parentId: _currentId, userId: _userId, type: "folder", name: _comp, db: _db)
            {
                _currentId = _nextId
            }
            else
            {
                return
            }
        }
        // collect all child node IDs recursively
        var _allNodeIds: [Int64] = [_currentId]
        var _toProcess: [Int64] = [_currentId]
        
        while !_toProcess.isEmpty
        {
            let _currentNodeId = _toProcess.removeFirst()
            // get child node IDs from search_edges
            let _getChildIdsSQL = """
                SELECT child_id
                FROM search_edges
                WHERE parent_id=?;
                """
            var _stmt: OpaquePointer?
            if sqlite3_prepare_v2(_db, _getChildIdsSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _currentNodeId)
                while sqlite3_step(_stmt) == SQLITE_ROW
                {
                    let _childId = sqlite3_column_int64(_stmt, 0)
                    _allNodeIds.append(_childId)
                    _toProcess.append(_childId)
                }
                sqlite3_finalize(_stmt)
            }
        }
        
        // delete all nodes
        for _nodeId in _allNodeIds
        {
            let _deleteNodeSQL = """
                DELETE FROM search_nodes
                WHERE id=?;
                """
            var _stmt: OpaquePointer?
            if sqlite3_prepare_v2(_db, _deleteNodeSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _nodeId)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
        }
    }

    // find the root node id for a user by name
    static func si_findRootNodeId(userId: Int, rootName: String, db: OpaquePointer?) -> Int64?
    {
        // get all folder nodes with matching user_id, type, and name
        let _getNodesSQL = """
            SELECT id
            FROM search_nodes
            WHERE user_id=? AND type='folder' AND name=?;
            """
        var _stmt: OpaquePointer?
        var _nodeIds: [Int64] = []
        if sqlite3_prepare_v2(db, _getNodesSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_text(_stmt, 2, (rootName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                _nodeIds.append(sqlite3_column_int64(_stmt, 0))
            }
            sqlite3_finalize(_stmt)
        }
        
        // find one that has no parent (not a child in search_edges)
        for _nodeId in _nodeIds
        {
            let _checkChildSQL = """
                SELECT child_id
                FROM search_edges
                WHERE child_id=?
                LIMIT 1;
                """
            if sqlite3_prepare_v2(db, _checkChildSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _nodeId)
                if sqlite3_step(_stmt) != SQLITE_ROW
                {
                    // not found as a child, so it's a root
                    sqlite3_finalize(_stmt)
                    return _nodeId
                }
                sqlite3_finalize(_stmt)
            }
        }
        
        return nil
    }

    // find a child node id by parent, type, and name
    static func si_findChildNodeId(parentId: Int64, userId: Int, type: String, name: String, db: OpaquePointer?) -> Int64?
    {
        // get all child IDs for this parent
        var _childIds: [Int64] = []
        let _getChildIdsSQL = """
            SELECT child_id
            FROM search_edges
            WHERE parent_id=?;
            """
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, _getChildIdsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, parentId)
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                _childIds.append(sqlite3_column_int64(_stmt, 0))
            }
            sqlite3_finalize(_stmt)
        }
        
        // find the one matching user_id, type, and name
        for _childId in _childIds
        {
            let _checkNodeSQL = """
                SELECT id
                FROM search_nodes
                WHERE id=? AND user_id=? AND type=? AND name=?
                LIMIT 1;
                """
            if sqlite3_prepare_v2(db, _checkNodeSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _childId)
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
                sqlite3_bind_text(_stmt, 3, (type as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(_stmt, 4, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    sqlite3_finalize(_stmt)
                    return _childId
                }
                sqlite3_finalize(_stmt)
            }
        }
        
        return nil
    }

    // delete a search node by id
    static func si_deleteNodeById(_ nodeId: Int64, db: OpaquePointer?)
    {
        let _sql = """
            DELETE FROM search_nodes
            WHERE id=?;
            """
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, nodeId)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }
    }

    // delete search nodes 
    static func si_deleteNodesBy(userId: Int, type: String, name: String, db: OpaquePointer?)
    {
        let _sql = """
            DELETE FROM search_nodes
            WHERE user_id=? AND type=? AND name=?;
            """
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_text(_stmt, 2, (type as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }
    }
    
    // update search node name when a set is renamed
    static func si_updateSetNodeName(userId: Int, oldName: String, newName: String, db: OpaquePointer?)
    {
        let _sql = """
            UPDATE search_nodes
            SET name=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
            WHERE user_id=? AND type='set' AND name=?;
            """
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, (newName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
            sqlite3_bind_text(_stmt, 3, (oldName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }
    }
    
    // update search node parent when a set is moved
    static func si_updateSetNodeParent(userId: Int, setName: String, newParentId: Int64?, db: OpaquePointer?)
    {
        // find the set node by searching all nodes with matching name
        let _findNodeSQL = """
            SELECT id
            FROM search_nodes
            WHERE user_id=? AND type='set' AND name=?
            LIMIT 1;
            """
        var _setNodeId: Int64? = nil
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, _findNodeSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_text(_stmt, 2, (setName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _setNodeId = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }
        
        guard let _nodeId = _setNodeId else
        {
            return
        }
        
        // delete all existing parent edges for this node
        let _deleteEdgesSQL = """
            DELETE FROM search_edges
            WHERE child_id=?;
            """
        if sqlite3_prepare_v2(db, _deleteEdgesSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, _nodeId)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }
        
        // add new parent edge if new parent exists
        if let _newParent = newParentId
        {
            let _insertEdgeSQL = "INSERT OR IGNORE INTO search_edges (parent_id, child_id) VALUES (?, ?);"
            if sqlite3_prepare_v2(db, _insertEdgeSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _newParent)
                sqlite3_bind_int64(_stmt, 2, _nodeId)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
        }
    }
}

