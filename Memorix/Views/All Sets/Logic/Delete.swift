
import SwiftUI
import SQLite
import Foundation

extension AllSetsActions
{
    // deletes this section
    static func delete(_ node: Node, selectionPath: [Node], skipPasswordCheck: Bool = false) //OBJECTIVE FS-2.5
    {
        guard let _root = resolveUserRoot(), let _username = UserSession.currentUsername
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
    
    // processes perform delete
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
    
     // legacy delete function for backward compatibility. deletes the provided node from disk, database, and search index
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
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return
        }

        guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }

        _ = try? _database.run("PRAGMA foreign_keys = ON;")

        let _sqlSelectSetId =
            """
            SELECT id
            FROM flashcard_sets
            WHERE file_path=?
            LIMIT 1;
            """

        let _sqlDeleteFlashcardProgress =
            """
            DELETE FROM flashcard_progress
            WHERE flashcard_id IN (
                SELECT id
                FROM flashcards
                WHERE set_id=?
            );
            """

        let _sqlDeleteSetProgress =
            """
            DELETE FROM set_progress
            WHERE set_id=?;
            """

        let _sqlDeleteLadderRoundItems =
            """
            DELETE FROM ladder_round_items
            WHERE flashcard_id IN (
                SELECT id
                FROM flashcards
                WHERE set_id=?
            );
            """

        let _sqlDeleteLadderRounds =
            """
            DELETE FROM ladder_rounds
            WHERE session_id IN (
                SELECT id
                FROM ladder_sessions
                WHERE set_id=?
            );
            """

        let _sqlDeleteLadderSessions =
            """
            DELETE FROM ladder_sessions
            WHERE set_id=?;
            """

        let _sqlDeleteQuizSessions =
            """
            DELETE FROM quiz_sessions
            WHERE set_id=?;
            """

        let _sqlDeleteFlashcardReviewSessions =
            """
            DELETE FROM flashcard_review_sessions
            WHERE set_id=?;
            """

        let _sqlDeleteFlashcards =
            """
            DELETE FROM flashcards
            WHERE set_id=?;
            """

        let _sqlDeleteFlashcardSet =
            """
            DELETE FROM flashcard_sets
            WHERE id=?;
            """

        let _sqlDeleteLockedItem =
            """
            DELETE FROM locked_items
            WHERE user_id=? AND item_type='set' AND item_name=?;
            """

        // resolve set id first
        var _setId: Int64 = 0
        if let _row = (try? _database.prepare(_sqlSelectSetId, filePath))?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                _setId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _setId = Int64(_id)
            }
        }
        
        if _setId != 0
        {
            // delete progress rows referencing flashcards of this set
            _ = try? _database.run(_sqlDeleteFlashcardProgress, _setId)
            
            // delete per-set aggregates
            _ = try? _database.run(_sqlDeleteSetProgress, _setId)
            
            // delete Memory Ladder data for this set
            _ = try? _database.run(_sqlDeleteLadderRoundItems, _setId)
            _ = try? _database.run(_sqlDeleteLadderRounds, _setId)
            _ = try? _database.run(_sqlDeleteLadderSessions, _setId)
            
            // delete Quiz sessions for this set
            _ = try? _database.run(_sqlDeleteQuizSessions, _setId)

            // delete Flashcard Review sessions for this set
            _ = try? _database.run(_sqlDeleteFlashcardReviewSessions, _setId)

            // delete flashcards for this set
            _ = try? _database.run(_sqlDeleteFlashcards, _setId)
            
            // finally delete the set row
            _ = try? _database.run(_sqlDeleteFlashcardSet, _setId)
            
            // delete locked_items record for this set
            let _setName = URL(fileURLWithPath: filePath).deletingPathExtension().lastPathComponent
            guard let _username = UserSession.currentUsername, let _userId = dbUserId(for: _username, database: _database) else
            {
                return
            }
            
            _ = try? _database.run(_sqlDeleteLockedItem, Int64(_userId), _setName)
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
        
         // skip the first element (root folder) since it's already included in the root URL. walk through the remaining selection path to build the exact path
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
        guard let _lastNode = selectionPath.last, case .set(let _set) = _lastNode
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
    
     // finds a folder by name in the hierarchy, returning the first match. this is a temporary solution - ideally we should pass the exact path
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
        let _rawComponents = _relativePath.split(separator: "/")
        var _components: [String] = []
        _components.reserveCapacity(_rawComponents.count)
        for _part in _rawComponents
        {
            _components.append(String(_part))
        }

        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return
        }

        guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }

        _ = try? _database.run("PRAGMA foreign_keys = ON;")

        guard let _username = UserSession.currentUsername, let _userId = dbUserId(for: _username, database: _database) else
        {
            return
        }

        let _folderId = dbFindFolderId(userId: _userId, components: _components, database: _database)
        if let _folderId
        {
            // delete locked_items records for all items in the folder (recursively)
            dbDeleteLockedItemsForFolder(folderURL: folderURL, username: _username, userId: _userId, database: _database)
            
            dbDeleteSetsUnderPath(prefixPath: _folderPath, database: _database)
            dbDeleteSetsUnderFolderId(_folderId, database: _database)
            dbDeleteFolderById(_folderId, database: _database)
        }
    }
    
    // deletes all locked_items records for a folder and all its children recursively
    fileprivate static func dbDeleteLockedItemsForFolder(folderURL: URL, username: String, userId: Int, database _database: Connection?)
    {
        guard let _database = _database else { return }
        
        let _fileManager = FileManager.default
        var _allItems: [(type: String, name: String)] = []
        
        // get the folder name itself
        let _folderName = folderURL.lastPathComponent
        _allItems.append((type: "folder", name: _folderName))
        
        // enumerate all items recursively in the folder
        if let _enumerator = _fileManager.enumerator(at: folderURL, includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey], options: [.skipsHiddenFiles])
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
	        let _deleteSQL =
	            """
	            DELETE FROM locked_items
	            WHERE user_id=? AND item_type=? AND item_name=?;
	            """

	        for _item in _allItems
	        {
	            _ = try? _database.run(_deleteSQL, Int64(userId), _item.type, _item.name)
	        }
	    }

	    // get the user id for a username
	    fileprivate static func dbUserId(for username: String, database _database: Connection?) -> Int?
	    {
	        guard let _database = _database else { return nil }
	        let _sql =
	            """
	            SELECT id
	            FROM users
	            WHERE username=?
	            LIMIT 1;
	            """

	        if let _row = (try? _database.prepare(_sql, username))?.makeIterator().next()
	        {
	            if let _id = _row[0] as? Int64
	            {
                return Int(_id)
            }
            else if let _id = _row[0] as? Int
            {
                return _id
            }
        }
        return nil
    }

    // find a folder id by walking path components for a user
	    fileprivate static func dbFindFolderId(userId: Int, components: [String], database _database: Connection?) -> Int?
	    {
	        guard let _database = _database else { return nil }
	        let _sqlRootFolder =
	            """
	            SELECT id
	            FROM folders
	            WHERE user_id=? AND parent_id IS NULL AND name=?
	            LIMIT 1;
	            """

	        let _sqlChildFolder =
	            """
	            SELECT id
	            FROM folders
	            WHERE user_id=? AND parent_id=? AND name=?
	            LIMIT 1;
	            """

	        var _parent: Int? = nil
	        for _name in components
	        {
	            if _name.isEmpty
	            {
	                continue
	            }
	            let _sql: String
	            if _parent == nil
	            {
	                _sql = _sqlRootFolder
	            }
	            else
	            {
	                _sql = _sqlChildFolder
	            }

	            typealias DBRow = [SQLite.Binding?]
	            var _row: DBRow? = nil
	            if _parent == nil
            {
                _row = (try? _database.prepare(_sql, [Int64(userId), _name]).makeIterator().next())
            }
            else
            {
                _row = (try? _database.prepare(_sql, [Int64(userId), Int64(_parent!), _name]).makeIterator().next())
            }

            if let _row = _row
            {
                if let _id = _row[0] as? Int64
                {
                    _parent = Int(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _parent = _id
                }
                else
                {
                    return nil
                }
            }
            else
            {
                return nil
            }
        }
        return _parent
    }

    // delete a folder by id
	    fileprivate static func dbDeleteFolderById(_ folderId: Int, database _database: Connection?)
	    {
	        guard let _database = _database else { return }
	        let _sqlDeleteFolder =
	            """
	            DELETE FROM folders
	            WHERE id=?;
	            """

	        _ = try? _database.run(_sqlDeleteFolder, folderId)
	    }

    // delete set records whose file path starts with a prefix
	    fileprivate static func dbDeleteSetsUnderPath(prefixPath: String, database _database: Connection?)
	    {
	        guard let _database = _database else { return }
	        let _likePrefix: String
	        if prefixPath.hasSuffix("/")
	        {
	            _likePrefix = prefixPath + "%"
	        }
	        else
	        {
	            _likePrefix = prefixPath + "/%"
	        }

	        let _sqlSelectSetIds =
	            """
	            SELECT id
	            FROM flashcard_sets
	            WHERE file_path LIKE ?;
	            """

	        let _sqlSelectFlashcardIds =
	            """
	            SELECT id
	            FROM flashcards
	            WHERE set_id=?;
	            """

	        let _sqlDeleteFlashcardProgress =
	            """
	            DELETE FROM flashcard_progress
	            WHERE flashcard_id=?;
	            """

	        let _sqlDeleteSetProgress =
	            """
	            DELETE FROM set_progress
	            WHERE set_id IN (
	                SELECT id
	                FROM flashcard_sets
	                WHERE file_path LIKE ?
	            );
	            """

	        let _sqlDeleteQuizSessions =
	            """
	            DELETE FROM quiz_sessions
	            WHERE set_id IN (
	                SELECT id
	                FROM flashcard_sets
	                WHERE file_path LIKE ?
	            );
	            """

	        let _sqlDeleteFlashcardReviewSessions =
	            """
	            DELETE FROM flashcard_review_sessions
	            WHERE set_id IN (
	                SELECT id
	                FROM flashcard_sets
	                WHERE file_path LIKE ?
	            );
	            """

	        let _sqlDeleteLadderRoundItems =
	            """
	            DELETE FROM ladder_round_items
	            WHERE flashcard_id=?;
	            """

	        let _sqlDeleteLadderRounds =
	            """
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

	        let _sqlDeleteLadderSessions =
	            """
	            DELETE FROM ladder_sessions
	            WHERE set_id IN (
	                SELECT id
	                FROM flashcard_sets
	                WHERE file_path LIKE ?
	            );
	            """

	        let _sqlDeleteFlashcards =
	            """
	            DELETE FROM flashcards
	            WHERE set_id IN (
	                SELECT id
	                FROM flashcard_sets
	                WHERE file_path LIKE ?
	            );
	            """

	        let _sqlDeleteFlashcardSets =
	            """
	            DELETE FROM flashcard_sets
	            WHERE file_path LIKE ?;
	            """

	        _ = try? _database.run("BEGIN IMMEDIATE;")

	        // get set IDs first
	        var _setIds: [Int64] = []
	        if let _statement = try? _database.prepare(_sqlSelectSetIds, _likePrefix)
	        {
	            for _row in _statement
	            {
	                if let _id = _row[0] as? Int64
                {
                    _setIds.append(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _setIds.append(Int64(_id))
                }
            }
        }
        
	        // get flashcard IDs for these sets
	        var _flashcardIds: [Int64] = []
	        for _setId in _setIds
	        {
	            if let _statement = try? _database.prepare(_sqlSelectFlashcardIds, _setId)
	            {
	                for _row in _statement
	                {
	                    if let _id = _row[0] as? Int64
                    {
                        _flashcardIds.append(_id)
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _flashcardIds.append(Int64(_id))
                    }
                }
            }
        }
        
	        // delete progress for these flashcards
	        for _flashcardId in _flashcardIds
	        {
	            _ = try? _database.run(_sqlDeleteFlashcardProgress, _flashcardId)
	        }

	        // delete per-set aggregates
	        _ = try? _database.run(_sqlDeleteSetProgress, _likePrefix)

	        // delete quiz sessions for matching sets
	        _ = try? _database.run(_sqlDeleteQuizSessions, _likePrefix)

	        // delete flashcard review sessions for matching sets
	        _ = try? _database.run(_sqlDeleteFlashcardReviewSessions, _likePrefix)

	        // delete Memory Ladder data for matching sets
	        for _flashcardId in _flashcardIds
	        {
	            _ = try? _database.run(_sqlDeleteLadderRoundItems, _flashcardId)
	        }
	        
	        _ = try? _database.run(_sqlDeleteLadderRounds, _likePrefix)
	        _ = try? _database.run(_sqlDeleteLadderSessions, _likePrefix)

	        // delete flashcards for matching sets
	        _ = try? _database.run(_sqlDeleteFlashcards, _likePrefix)

	        // delete the sets themselves
	        _ = try? _database.run(_sqlDeleteFlashcardSets, _likePrefix)

	        _ = try? _database.run("COMMIT;")
	    }

    // helper function to collect all subfolder IDs recursively
	    fileprivate static func collectSubfolderIds(startingFrom folderId: Int, database _database: Connection?) -> [Int64]
	    {
	        guard let _database = _database else { return [] }
	        let _sqlSelectFolderChildren =
	            """
	            SELECT id
	            FROM folders
	            WHERE parent_id=?;
	            """

	        var _allFolderIds: [Int64] = [Int64(folderId)]
	        var _toProcess: [Int64] = [Int64(folderId)]
	        
	        while !_toProcess.isEmpty
	        {
	            let _currentId = _toProcess.removeFirst()
	            if let _statement = try? _database.prepare(_sqlSelectFolderChildren, _currentId)
	            {
	                for _row in _statement
	                {
	                    if let _childId = _row[0] as? Int64
                    {
                        _allFolderIds.append(_childId)
                        _toProcess.append(_childId)
                    }
                    else if let _childId = _row[0] as? Int
                    {
                        let _id = Int64(_childId)
                        _allFolderIds.append(_id)
                        _toProcess.append(_id)
                    }
                }
            }
        }
        
        return _allFolderIds
    }
    
    // delete set records that belong to a folder subtree by id
    fileprivate static func dbDeleteSetsUnderFolderId(_ folderId: Int, database _database: Connection?)
    {
        guard let _database = _database else { return }

        let _sqlSelectSetIds =
            """
            SELECT id
            FROM flashcard_sets
            WHERE folder_id=?;
            """

        let _sqlSelectFlashcardIds =
            """
            SELECT id
            FROM flashcards
            WHERE set_id=?;
            """

        let _sqlDeleteFlashcardProgress =
            """
            DELETE FROM flashcard_progress
            WHERE flashcard_id=?;
            """

        let _sqlDeleteSetProgress =
            """
            DELETE FROM set_progress
            WHERE set_id=?;
            """

        let _sqlDeleteFlashcards =
            """
            DELETE FROM flashcards
            WHERE id=?;
            """

        let _sqlDeleteFlashcardSets =
            """
            DELETE FROM flashcard_sets
            WHERE id=?;
            """

        _ = try? _database.run("BEGIN IMMEDIATE;")

        // collect all subfolder IDs recursively
        let _allFolderIds = collectSubfolderIds(startingFrom: folderId, database: _database)
        
        // get all set IDs in these folders
        var _setIds: [Int64] = []
        for _folderId in _allFolderIds
        {
            if let _statement = try? _database.prepare(_sqlSelectSetIds, _folderId)
            {
                for _row in _statement
                {
                    if let _id = _row[0] as? Int64
                    {
                        _setIds.append(_id)
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _setIds.append(Int64(_id))
                    }
                }
            }
        }
        
        // get all flashcard IDs for these sets
        var _flashcardIds: [Int64] = []
        for _setId in _setIds
        {
            if let _statement = try? _database.prepare(_sqlSelectFlashcardIds, _setId)
            {
                for _row in _statement
                {
                    if let _id = _row[0] as? Int64
                    {
                        _flashcardIds.append(_id)
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _flashcardIds.append(Int64(_id))
                    }
                }
            }
        }
        
        // delete per-flashcard progress
        for _flashcardId in _flashcardIds
        {
            _ = try? _database.run(_sqlDeleteFlashcardProgress, _flashcardId)
        }

        // delete per-set aggregates
        for _setId in _setIds
        {
            _ = try? _database.run(_sqlDeleteSetProgress, _setId)
        }

        // delete flashcards
        for _flashcardId in _flashcardIds
        {
            _ = try? _database.run(_sqlDeleteFlashcards, _flashcardId)
        }

        // finally delete the sets themselves
        for _setId in _setIds
        {
            _ = try? _database.run(_sqlDeleteFlashcardSets, _setId)
        }

        _ = try? _database.run("COMMIT;")
    }
}


extension AllSetsActions
{
    // delete a specific set node from the search index
    fileprivate static func si_deleteSetNode(fileURL: URL)
    {
        guard let _username = UserSession.currentUsername else
        {
            return
        }
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return
        }
        guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }
        _ = try? _database.run("PRAGMA foreign_keys = ON;")
        
        let _root = DatabaseManager.userFolderURL(username: _username)
        let _rootPath: String
        if _root.path.hasSuffix("/")
        {
            _rootPath = _root.path
        }
        else
        {
            _rootPath = _root.path + "/"
        }
        let _rel = fileURL.path.replacingOccurrences(of: _rootPath, with: "")
        let _rawParts = _rel.split(separator: "/")
        var _parts: [String] = []
        _parts.reserveCapacity(_rawParts.count)
        for _part in _rawParts
        {
            _parts.append(String(_part))
        }
        guard !_parts.isEmpty else
        {
            return
        }
        let _setName = URL(fileURLWithPath: _parts.removeLast()).deletingPathExtension().lastPathComponent
        
        guard let _userId = SetPersistence.databaseUserId(for: _username, database: _database) else
        {
            return
        }
        guard let _rid = si_findRootNodeId(userId: _userId, rootName: _root.lastPathComponent, database: _database) else
        {
            return
        }
        var _parentId: Int64 = _rid
        for _comp in _parts where !_comp.isEmpty
        {
            if let _nextId = si_findChildNodeId(parentId: _parentId, userId: _userId, type: "folder", name: _comp, database: _database)
            {
                _parentId = _nextId
            }
            else
            {
                si_deleteNodesBy(userId: _userId, type: "set", name: _setName, database: _database)
                return
            }
        }
        if let _setNodeId = si_findChildNodeId(parentId: _parentId, userId: _userId, type: "set", name: _setName, database: _database)
        {
            si_deleteNodeById(_setNodeId, database: _database)
        }
        else
        {
            si_deleteNodesBy(userId: _userId, type: "set", name: _setName, database: _database)
        }
    }

    // delete a folder subtree from the search index
	    fileprivate static func si_deleteFolderSubtree(folderURL: URL)
	    {
        guard let _username = UserSession.currentUsername else
        {
            return
        }
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return
        }
	        guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
	        {
	            return
	        }
	        _ = try? _database.run("PRAGMA foreign_keys = ON;")

	        let _sqlSelectChildEdges =
	            """
	            SELECT child_id
	            FROM search_edges
	            WHERE parent_id=?;
	            """

	        let _sqlDeleteSearchNode =
	            """
	            DELETE FROM search_nodes
	            WHERE id=?;
	            """
	        
	        guard let _userId = SetPersistence.databaseUserId(for: _username, database: _database) else
	        {
	            return
	        }
        let _root = DatabaseManager.userFolderURL(username: _username)
        let _rootPath: String
        if _root.path.hasSuffix("/")
        {
            _rootPath = _root.path
        }
        else
        {
            _rootPath = _root.path + "/"
        }
        let _rel = folderURL.path.replacingOccurrences(of: _rootPath, with: "")
        let _rawParts = _rel.split(separator: "/")
        var _parts: [String] = []
        _parts.reserveCapacity(_rawParts.count)
        for _part in _rawParts
        {
            _parts.append(String(_part))
        }
        guard let _rid = si_findRootNodeId(userId: _userId, rootName: _root.lastPathComponent, database: _database) else
        {
            return
        }
        var _currentId: Int64 = _rid
        for _comp in _parts where !_comp.isEmpty
        {
            if let _nextId = si_findChildNodeId(parentId: _currentId, userId: _userId, type: "folder", name: _comp, database: _database)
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
	            if let _statement = try? _database.prepare(_sqlSelectChildEdges, _currentNodeId)
	            {
	                for _row in _statement
	                {
	                    if let _childId = _row[0] as? Int64
                    {
                        _allNodeIds.append(_childId)
                        _toProcess.append(_childId)
                    }
                    else if let _childId = _row[0] as? Int
                    {
                        let _id = Int64(_childId)
                        _allNodeIds.append(_id)
                        _toProcess.append(_id)
                    }
                }
            }
        }
        
	        // delete all nodes
	        for _nodeId in _allNodeIds
	        {
	            _ = try? _database.run(_sqlDeleteSearchNode, _nodeId)
	        }
	    }

    // find the root node id for a user by name
	    static func si_findRootNodeId(userId: Int, rootName: String, database _database: Connection?) -> Int64?
	    {
	        guard let _database = _database else { return nil }
	        let _sqlSelectFolderNodes =
	            """
	            SELECT id
	            FROM search_nodes
	            WHERE user_id=? AND type='folder' AND name=?;
	            """

	        let _sqlCheckHasParent =
	            """
	            SELECT child_id
	            FROM search_edges
	            WHERE child_id=?
	            LIMIT 1;
	            """

	        // get all folder nodes with matching user_id, type, and name
	        var _nodeIds: [Int64] = []
	        if let _statement = try? _database.prepare(_sqlSelectFolderNodes, userId, rootName)
	        {
	            for _row in _statement
	            {
	                if let _id = _row[0] as? Int64
                {
                    _nodeIds.append(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _nodeIds.append(Int64(_id))
                }
            }
        }
        
	        // find one that has no parent (not a child in search_edges)
	        for _nodeId in _nodeIds
	        {
	            if (try? _database.prepare(_sqlCheckHasParent, _nodeId))?.makeIterator().next() == nil
	            {
	                // not found as a child, so it's a root
	                return _nodeId
	            }
	        }
        
        return nil
    }

    // find a child node id by parent, type, and name
	    static func si_findChildNodeId(parentId: Int64, userId: Int, type: String, name: String, database _database: Connection?) -> Int64?
	    {
	        guard let _database = _database else { return nil }
	        let _sqlSelectChildIds =
	            """
	            SELECT child_id
	            FROM search_edges
	            WHERE parent_id=?;
	            """

	        let _sqlSelectMatchingNode =
	            """
	            SELECT id
	            FROM search_nodes
	            WHERE id=? AND user_id=? AND type=? AND name=?
	            LIMIT 1;
	            """

	        // get all child IDs for this parent
	        var _childIds: [Int64] = []
	        if let _statement = try? _database.prepare(_sqlSelectChildIds, parentId)
	        {
	            for _row in _statement
	            {
	                if let _id = _row[0] as? Int64
                {
                    _childIds.append(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _childIds.append(Int64(_id))
                }
            }
        }
        
	        // find the one matching user_id, type, and name
	        for _childId in _childIds
	        {
	            if (try? _database.prepare(_sqlSelectMatchingNode, _childId, userId, type, name))?.makeIterator().next() != nil
	            {
	                return _childId
	            }
	        }
        
        return nil
    }

    // delete a search node by id
	    static func si_deleteNodeById(_ nodeId: Int64, database _database: Connection?)
	    {
	        guard let _database = _database else { return }
	        let _sqlDeleteNode =
	            """
	            DELETE FROM search_nodes
	            WHERE id=?;
	            """

	        _ = try? _database.run(_sqlDeleteNode, nodeId)
	    }

    // delete search nodes
	    static func si_deleteNodesBy(userId: Int, type: String, name: String, database _database: Connection?)
	    {
	        guard let _database = _database else { return }
	        let _sqlDeleteNodes =
	            """
	            DELETE FROM search_nodes
	            WHERE user_id=? AND type=? AND name=?;
	            """

	        _ = try? _database.run(_sqlDeleteNodes, userId, type, name)
	    }
    
    // update search node name when a set is renamed
	    static func si_updateSetNodeName(userId: Int, oldName: String, newName: String, database _database: Connection?)
	    {
	        guard let _database = _database else { return }
	        let _sqlUpdateName =
	            """
	            UPDATE search_nodes
	            SET name=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
	            WHERE user_id=? AND type='set' AND name=?;
	            """

	        _ = try? _database.run(_sqlUpdateName, newName, userId, oldName)
	    }
    
    // update search node parent when a set is moved
	    static func si_updateSetNodeParent(userId: Int, setName: String, newParentId: Int64?, database _database: Connection?)
	    {
	        guard let _database = _database else { return }
	        let _sqlSelectSetNode =
	            """
	            SELECT id
	            FROM search_nodes
	            WHERE user_id=? AND type='set' AND name=?
	            LIMIT 1;
	            """

	        let _sqlDeleteParentEdges =
	            """
	            DELETE FROM search_edges
	            WHERE child_id=?;
	            """

	        let _sqlInsertParentEdge =
	            """
	            INSERT OR IGNORE INTO search_edges (parent_id, child_id)
	            VALUES (?, ?);
	            """

	        // find the set node by searching all nodes with matching name
	        var _setNodeId: Int64? = nil
	        if let _row = (try? _database.prepare(_sqlSelectSetNode, userId, setName))?.makeIterator().next()
	        {
	            if let _id = _row[0] as? Int64
	            {
	                _setNodeId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _setNodeId = Int64(_id)
            }
        }
        
        guard let _nodeId = _setNodeId else
        {
            return
	        }
	        
	        // delete all existing parent edges for this node
	        _ = try? _database.run(_sqlDeleteParentEdges, _nodeId)
	        
	        // add new parent edge if new parent exists
	        if let _newParent = newParentId
	        {
	            _ = try? _database.run(_sqlInsertParentEdge, _newParent, _nodeId)
	        }
	    }
}
