// humanised

import Foundation
import SQLite3

struct SetPersistence
{
    static func copyFile(from src: URL, to dst: URL) throws
    {
        let _fileManager = FileManager.default
        
        if _fileManager.fileExists(atPath: dst.path)
        {
            try _fileManager.removeItem(at: dst)
        }
        
        try _fileManager.copyItem(at: src, to: dst)
    }

    static func overwriteFile(at dst: URL, withContentsOf src: URL) throws
    {
        try copyFile(from: src, to: dst)
    }

    static func nextAvailableSetURL(in parent: URL, base: String, ext: String) -> (URL, String)
    {
        let _fileManager = FileManager.default
        var _candidateBase = base
        var _candidateUrl = parent.appendingPathComponent(_candidateBase).appendingPathExtension(ext)
        var _counter = 2
        
        // keep trying until we find an available name
        while _fileManager.fileExists(atPath: _candidateUrl.path)
        {
            _candidateBase = "\(base) \(_counter)"
            _candidateUrl = parent.appendingPathComponent(_candidateBase).appendingPathExtension(ext)
            _counter += 1
        }
        
        return (_candidateUrl, _candidateBase)
    }

    // MARK: - database helpers (shared)

    // compute path components of a url relative to a root url safely
    static func relativeComponents(of url: URL, under root: URL) -> [String]
    {
        let _urlComponents = url.standardizedFileURL.pathComponents
        let _rootComponents = root.standardizedFileURL.pathComponents
        
        // check if url is actually under the root
        if _urlComponents.count >= _rootComponents.count
        {
            let _urlPrefix = _urlComponents.prefix(_rootComponents.count)
            if _urlPrefix.elementsEqual(_rootComponents)
            {
                // return the relative path components
                return Array(_urlComponents.dropFirst(_rootComponents.count))
            }
        }
        
        return []
    }

    // insert or update a flashcard set record for a file url
    static func dbInsertSetRecord(fileURL: URL, setName: String, username: String)
    {
        // make sure database exists first
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        
        // open database connection
        var _db: OpaquePointer?
        let _dbPath = DatabaseManager.databaseURL.path
        guard sqlite3_open(_dbPath, &_db) == SQLITE_OK else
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

        // get user ID from username
        guard let _userId = dbUserId(for: username, db: _db) else
        {
            return
        }

        // figure out the folder structure
        let _parentFolderUrl = fileURL.deletingLastPathComponent()
        let _userRoot = DatabaseManager.userFolderURL(username: username)
        let _pathComponents = relativeComponents(of: _parentFolderUrl, under: _userRoot)
        
        // create folder hierarchy if needed
        var _parentId: Int? = nil
        for _folderName in _pathComponents where !_folderName.isEmpty
        {
            _parentId = dbFindOrCreateFolder(
                userId: _userId,
                parentId: _parentId,
                name: _folderName,
                db: _db
            )
        }

        // get next available set ID
        let _nextSetId = DatabaseManager.nextAvailableId(db: _db, table: "flashcard_sets") ?? 1

        // prepare the insert statement
        let _insertSql = "INSERT OR IGNORE INTO flashcard_sets (id, user_id, folder_id, name, file_path) VALUES (?,?,?,?,?);"
        var _stmt: OpaquePointer?
        let _sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        
        guard sqlite3_prepare_v2(_db, _insertSql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }
        
        // bind the parameters
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_nextSetId))
        sqlite3_bind_int64(_stmt, 2, sqlite3_int64(_userId))
        
        // bind folder ID (might be null for root level)
        if let _parentId = _parentId
        {
            sqlite3_bind_int64(_stmt, 3, sqlite3_int64(_parentId))
        }
        else
        {
            sqlite3_bind_null(_stmt, 3)
        }
        // bind set name and file path
        sqlite3_bind_text(_stmt, 4, (setName as NSString).utf8String, -1, _sqliteTransient)
        sqlite3_bind_text(_stmt, 5, (fileURL.path as NSString).utf8String, -1, _sqliteTransient)
        
        // execute the insert
        let _stepResult = sqlite3_step(_stmt)
        
        // check for first set created achievement if insert was successful
        // use sqlite3_changes to verify a row was actually inserted (not ignored)
        if _stepResult == SQLITE_DONE && sqlite3_changes(_db) > 0
        {
            // check if this is the first set using the same database connection
            var _checkStmt: OpaquePointer?
            let _checkSql = "SELECT COUNT(1) FROM flashcard_sets WHERE user_id = ?;"
            var _isFirstSet = false
            
            if sqlite3_prepare_v2(_db, _checkSql, -1, &_checkStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_checkStmt, 1, sqlite3_int64(_userId))
                if sqlite3_step(_checkStmt) == SQLITE_ROW
                {
                    let _count = sqlite3_column_int64(_checkStmt, 0)
                    _isFirstSet = (_count == 1)
                }
                sqlite3_finalize(_checkStmt)
            }
            
            // unlock achievement if this is their first set
            if _isFirstSet
            {
                if let _key = checkFirstSetCreatedDirect(db: _db, userId: Int(_userId))
                {
                    AchievementsService.shared.unlockAchievements(db: _db, userId: Int(_userId), keys: [_key])
                }
            }
        }

        // also update the set name and timestamp if it already exists
        let _updateSql = "UPDATE flashcard_sets SET name=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path=?;"
        var _updateStmt: OpaquePointer?
        
        if sqlite3_prepare_v2(_db, _updateSql, -1, &_updateStmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_updateStmt, 1, (setName as NSString).utf8String, -1, _sqliteTransient)
            sqlite3_bind_text(_updateStmt, 2, (fileURL.path as NSString).utf8String, -1, _sqliteTransient)
            _ = sqlite3_step(_updateStmt)
            sqlite3_finalize(_updateStmt)
        }
    }

    // update a set record's file path and name
    static func dbUpdateSetPath(oldPath: String, newPath: String, newName: String)
    {
        // make sure database exists
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        
        // open database connection
        var _db: OpaquePointer?
        let _dbPath = DatabaseManager.databaseURL.path
        guard sqlite3_open(_dbPath, &_db) == SQLITE_OK else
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
        
        // prepare the update statement
        let _sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        let _sql = "UPDATE flashcard_sets SET name=?, file_path=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path=?;"
        var _stmt: OpaquePointer?
        
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            // bind the new name, new path, and old path
            sqlite3_bind_text(_stmt, 1, (newName as NSString).utf8String, -1, _sqliteTransient)
            sqlite3_bind_text(_stmt, 2, (newPath as NSString).utf8String, -1, _sqliteTransient)
            sqlite3_bind_text(_stmt, 3, (oldPath as NSString).utf8String, -1, _sqliteTransient)
            
            // execute the update
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }
    }

    // get the user id for a username
    static func dbUserId(for username: String, db: OpaquePointer?) -> Int?
    {
        let _sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var _stmt: OpaquePointer?
        let _sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return nil
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }
        
        // bind the username parameter
        sqlite3_bind_text(_stmt, 1, (username as NSString).utf8String, -1, _sqliteTransient)
        
        // execute and get the result
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            return Int(sqlite3_column_int64(_stmt, 0))
        }
        
        return nil
    }

    // find an existing folder id or create one and return its id
    static func dbFindOrCreateFolder(userId: Int, parentId: Int?, name: String, db: OpaquePointer?) -> Int?
    {
        let _sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        
        // first try to find existing folder
        var _selectSql = ""
        if parentId == nil
        {
            _selectSql = "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;"
        }
        else
        {
            _selectSql = "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
        }
        
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _selectSql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return nil
        }
        
        // bind parameters based on whether we have a parent
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
        if parentId != nil
        {
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(parentId!))
            sqlite3_bind_text(_stmt, 3, (name as NSString).utf8String, -1, _sqliteTransient)
        }
        else
        {
            sqlite3_bind_text(_stmt, 2, (name as NSString).utf8String, -1, _sqliteTransient)
        }
        
        // check if we found an existing folder
        var _foundId: Int? = nil
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            _foundId = Int(sqlite3_column_int64(_stmt, 0))
        }
        sqlite3_finalize(_stmt)
        
        // return existing folder ID if found
        if _foundId != nil
        {
            return _foundId
        }

        // create new folder if not found
        let _nextFolderId = DatabaseManager.nextAvailableId(db: db, table: "folders") ?? 1

        var _insertSql = ""
        if parentId == nil
        {
            _insertSql = "INSERT INTO folders (id, user_id, name, parent_id) VALUES (?,?,?,NULL);"
        }
        else
        {
            _insertSql = "INSERT INTO folders (id, user_id, name, parent_id) VALUES (?,?,?,?);"
        }
        
        guard sqlite3_prepare_v2(db, _insertSql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return nil
        }
        
        // bind parameters for insert
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_nextFolderId))
        sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
        sqlite3_bind_text(_stmt, 3, (name as NSString).utf8String, -1, _sqliteTransient)
        
        if parentId != nil
        {
            sqlite3_bind_int64(_stmt, 4, sqlite3_int64(parentId!))
        }
        
        // execute the insert
        guard sqlite3_step(_stmt) == SQLITE_DONE else
        {
            sqlite3_finalize(_stmt)
            return nil
        }
        
        sqlite3_finalize(_stmt)
        return Int(_nextFolderId)
    }

    // MARK: - flashcards sync

    // strip markdown/html-like formatting to plain text
    static func stripMarkup(_ s: String) -> String
    {
        var _output = s
        
        // decode HTML entities
        _output = _output.replacingOccurrences(of: "&lt;", with: "<")
        _output = _output.replacingOccurrences(of: "&gt;", with: ">")
        
        // remove markdown formatting
        _output = _output.replacingOccurrences(of: "**", with: "")
        _output = _output.replacingOccurrences(of: "*", with: "")
        _output = _output.replacingOccurrences(of: "~~", with: "")
        
        // remove simple HTML tags
        let _simpleTags =
        [
            "<u>",
            "</u>",
            "</mark>",
            "</sub>",
            "</sup>",
            "</span>"
        ]
        
        for _tag in _simpleTags
        {
            _output = _output.replacingOccurrences(of: _tag, with: "")
        }
        
        // remove complex opening tags
        _output = removeOpeningTag(_output, tag: "mark")
        _output = removeOpeningTag(_output, tag: "span")
        
        return _output
    }

    // remove an opening tag like <tag ...>
    private static func removeOpeningTag(_ s: String, tag: String) -> String
    {
        var _result = s
        
        // keep removing opening tags until none are left
        while let _range = _result.range(of: "<\(tag)")
        {
            if let _endIndex = _result[_range.lowerBound...].firstIndex(of: ">")
            {
                _result.removeSubrange(_range.lowerBound..._endIndex)
            }
            else
            {
                // no closing bracket found, stop to avoid infinite loop
                break
            }
        }
        
        return _result
    }

    // synchronise the flashcards table with the json file for a set
    static func syncFlashcardsForSet(fileURL: URL, username: String)
    {
        // make sure database exists
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        
        // open database connection
        var _db: OpaquePointer?
        let _dbPath = DatabaseManager.databaseURL.path
        guard sqlite3_open(_dbPath, &_db) == SQLITE_OK else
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
        
        // enable foreign keys
        sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        // get the set ID from the file path
        var _setId: Int64 = 0
        do
        {
            _setId = try fetchSetId(forFilePath: fileURL.path, db: _db) ?? 0
        }
        catch
        {
            return
        }
        
        // if we can't find the set, nothing to sync
        if _setId == 0
        {
            return
        }

        // read and parse the JSON file
        var _data: Data
        do
        {
            _data = try Data(contentsOf: fileURL)
        }
        catch
        {
            return
        }
        
        var _jsonObject: Any
        do
        {
            _jsonObject = try JSONSerialization.jsonObject(with: _data, options: [])
        }
        catch
        {
            return
        }
        
        guard let _dictionary = _jsonObject as? [String: Any] else
        {
            return
        }
        
        guard let _cardsArray = _dictionary["cards"] as? [[String: Any]] else
        {
            return
        }
        
        // extract term-definition pairs from the JSON
        var _newPairs: [(String, String)] = []
        
        for _card in _cardsArray
        {
            // get the term from the card
            var _rawTerm = ""
            if let _termValue = _card["term"] as? String
            {
                _rawTerm = _termValue
            }
            
            // get the definition from the card
            var _rawDefinition = ""
            if let _defValue = _card["definition"] as? String
            {
                _rawDefinition = _defValue
            }
            
            // clean up the term and definition
            let _cleanTerm = stripMarkup(_rawTerm).trimmingCharacters(in: .whitespacesAndNewlines)
            let _cleanDefinition = stripMarkup(_rawDefinition).trimmingCharacters(in: .whitespacesAndNewlines)
            
            // only add if both term and definition exist
            if !_cleanTerm.isEmpty && !_cleanDefinition.isEmpty
            {
                _newPairs.append((_cleanTerm, _cleanDefinition))
            }
        }

        // build a map of existing flashcards in the database
        var _existingMap: [String: [Int64]] = [:]
        
        var _stmt: OpaquePointer?
        let _sql = "SELECT id, term, definition FROM flashcards WHERE set_id=?;"
        
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, _setId)
            
            // collect all existing flashcards
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _flashcardId = sqlite3_column_int64(_stmt, 0)
                
                // get term from database
                var _term = ""
                let _termPointer = sqlite3_column_text(_stmt, 1)
                if _termPointer != nil
                {
                    _term = String(cString: _termPointer!)
                }
                
                // get definition from database
                var _definition = ""
                let _defPointer = sqlite3_column_text(_stmt, 2)
                if _defPointer != nil
                {
                    _definition = String(cString: _defPointer!)
                }
                
                // create unique key for term+definition pair
                let _key = _term + "\u{1F}" + _definition
                
                // add to existing map
                if _existingMap[_key] == nil
                {
                    _existingMap[_key] = []
                }
                _existingMap[_key]!.append(_flashcardId)
            }
            sqlite3_finalize(_stmt)
        }

        // start database transaction
        sqlite3_exec(_db, "BEGIN IMMEDIATE;", nil, nil, nil)
        var _inserted = 0
        var _kept = 0
        var _deleted = 0

        // prepare insert statement for new flashcards
        var _insertStmt: OpaquePointer?
        let _insertSql = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
        
        if sqlite3_prepare_v2(_db, _insertSql, -1, &_insertStmt, nil) == SQLITE_OK
        {
            // process each new flashcard pair
            for _pair in _newPairs
            {
                let _term = _pair.0
                let _definition = _pair.1
                let _key = _term + "\u{1F}" + _definition
                
                // check if this flashcard already exists
                if _existingMap[_key] != nil && !_existingMap[_key]!.isEmpty
                {
                    // mark this existing flashcard as kept
                    var _existingIds = _existingMap[_key]!
                    _existingIds.removeFirst()
                    _existingMap[_key] = _existingIds
                    _kept += 1
                }
                else
                {
                    // insert new flashcard
                    let _nextFlashcardId = DatabaseManager.nextAvailableId(db: _db, table: "flashcards") ?? 1
                    
                    sqlite3_bind_int64(_insertStmt, 1, sqlite3_int64(_nextFlashcardId))
                    sqlite3_bind_int64(_insertStmt, 2, _setId)
                    let _sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                    sqlite3_bind_text(_insertStmt, 3, (_term as NSString).utf8String, -1, _sqliteTransient)
                    sqlite3_bind_text(_insertStmt, 4, (_definition as NSString).utf8String, -1, _sqliteTransient)
                    
                    // execute the insert
                    if sqlite3_step(_insertStmt) == SQLITE_DONE
                    {
                        _inserted += 1
                    }
                    
                    // reset for next use
                    sqlite3_reset(_insertStmt)
                    sqlite3_clear_bindings(_insertStmt)
                }
            }
            sqlite3_finalize(_insertStmt)
        }

        // delete flashcards that are no longer in the JSON file
        var _deleteStmt: OpaquePointer?
        let _deleteSql = "DELETE FROM flashcards WHERE id=?;"
        
        if sqlite3_prepare_v2(_db, _deleteSql, -1, &_deleteStmt, nil) == SQLITE_OK
        {
            // delete any remaining flashcards that weren't matched
            for _mapEntry in _existingMap
            {
                let _remainingIds = _mapEntry.value
                for _flashcardId in _remainingIds
                {
                    sqlite3_bind_int64(_deleteStmt, 1, _flashcardId)
                    if sqlite3_step(_deleteStmt) == SQLITE_DONE
                    {
                        _deleted += 1
                    }
                    sqlite3_reset(_deleteStmt)
                    sqlite3_clear_bindings(_deleteStmt)
                }
            }
            sqlite3_finalize(_deleteStmt)
        }

        // commit the transaction
        sqlite3_exec(_db, "COMMIT;", nil, nil, nil)
    }

    // migrate user progress from source sets into a target set and clean up
    static func migrateProgressToTarget(targetURL: URL, sourceURLs: [URL], username: String)
    {
        // make sure database exists
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        
        // open database connection
        var _db: OpaquePointer?
        let _dbPath = DatabaseManager.databaseURL.path
        guard sqlite3_open(_dbPath, &_db) == SQLITE_OK else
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
        
        // enable foreign keys
        sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        // get user ID
        guard let _userId = dbUserId(for: username, db: _db) else
        {
            return
        }

        // get target set ID
        var _targetSetIdOpt: Int? = nil
        do
        {
            _targetSetIdOpt = try fetchSetId(forFilePath: targetURL.path, db: _db)
        }
        catch
        {
            // if fetch fails, just continue
        }
        guard let _targetSetId = _targetSetIdOpt, _targetSetId != 0 else
        {
            return
        }

        // build map of target flashcards (term+definition -> flashcard ID)
        var _targetMap: [String: Int64] = [:]
        
        var _stmt: OpaquePointer?
        let _sql = "SELECT id, term, definition FROM flashcards WHERE set_id=?;"
        
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, _targetSetId)
            
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _flashcardId = sqlite3_column_int64(_stmt, 0)
                let _term = sqlite3_column_text(_stmt, 1)
                    .flatMap
                    {
                        String(cString: $0)
                    } ?? ""
                let _definition = sqlite3_column_text(_stmt, 2)
                    .flatMap
                    {
                        String(cString: $0)
                    } ?? ""
                
                // create unique key for this flashcard
                let _key = _term + "\u{1F}" + _definition
                _targetMap[_key] = _flashcardId
            }
            sqlite3_finalize(_stmt)
        }

        // start transaction for progress migration
        sqlite3_exec(_db, "BEGIN IMMEDIATE;", nil, nil, nil)

        // process each source set
        for _sourceUrl in sourceURLs
        {
            var _sourceIdOpt: Int? = nil
            do
            {
                _sourceIdOpt = try fetchSetId(forFilePath: _sourceUrl.path, db: _db)
            }
            catch
            {
                // if fetch fails, just continue
            }
            guard let _sourceSetId = _sourceIdOpt, _sourceSetId != 0 else
            {
                continue
            }

            // get flashcards from source set
            var _fcStmt: OpaquePointer?
            let _fcSql = "SELECT id, term, definition FROM flashcards WHERE set_id=?;"
            if sqlite3_prepare_v2(_db, _fcSql, -1, &_fcStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_fcStmt, 1, _sourceSetId)
                while sqlite3_step(_fcStmt) == SQLITE_ROW
                {
                    let _sourceFlashId = sqlite3_column_int64(_fcStmt, 0)
                    let _term = sqlite3_column_text(_fcStmt, 1)
                        .flatMap
                        {
                            String(cString: $0)
                        } ?? ""
                    let _definition = sqlite3_column_text(_fcStmt, 2)
                        .flatMap
                        {
                            String(cString: $0)
                        } ?? ""
                    let _key = _term + "\u{1F}" + _definition
                    guard let _targetFlashId = _targetMap[_key] else
                    {
                        continue
                    }

                    // track progress for both source and target flashcards
                    var _sourceProgress: (id: Int64, total: Int64, correct: Int64, streak: Int64, last: String?, next: String?)? = nil
                    var _targetProgress: (id: Int64, total: Int64, correct: Int64, streak: Int64, last: String?, next: String?)? = nil

                    var _progressStmt: OpaquePointer?
                    let _selectProgressSql = "SELECT id, total_attempts, correct_attempts, streak, last_reviewed_at, next_due_at FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
                    if sqlite3_prepare_v2(_db, _selectProgressSql, -1, &_progressStmt, nil) == SQLITE_OK
                    {
                        // get source progress
                        sqlite3_bind_int64(_progressStmt, 1, sqlite3_int64(_userId))
                        sqlite3_bind_int64(_progressStmt, 2, _sourceFlashId)
                        if sqlite3_step(_progressStmt) == SQLITE_ROW
                        {
                            let _progressId = sqlite3_column_int64(_progressStmt, 0)
                            let _totalAttempts = sqlite3_column_int64(_progressStmt, 1)
                            let _correctAttempts = sqlite3_column_int64(_progressStmt, 2)
                            let _streak = sqlite3_column_int64(_progressStmt, 3)
                            let _lastReviewed = sqlite3_column_text(_progressStmt, 4)
                                .flatMap
                                {
                                    String(cString: $0)
                                }
                            let _nextDue = sqlite3_column_text(_progressStmt, 5)
                                .flatMap
                                {
                                    String(cString: $0)
                                }
                            _sourceProgress = (_progressId, _totalAttempts, _correctAttempts, _streak, _lastReviewed, _nextDue)
                        }
                        
                        // get target progress
                        sqlite3_reset(_progressStmt)
                        sqlite3_clear_bindings(_progressStmt)
                        sqlite3_bind_int64(_progressStmt, 1, sqlite3_int64(_userId))
                        sqlite3_bind_int64(_progressStmt, 2, _targetFlashId)
                        if sqlite3_step(_progressStmt) == SQLITE_ROW
                        {
                            let _progressId = sqlite3_column_int64(_progressStmt, 0)
                            let _totalAttempts = sqlite3_column_int64(_progressStmt, 1)
                            let _correctAttempts = sqlite3_column_int64(_progressStmt, 2)
                            let _streak = sqlite3_column_int64(_progressStmt, 3)
                            let _lastReviewed = sqlite3_column_text(_progressStmt, 4)
                                .flatMap
                                {
                                    String(cString: $0)
                                }
                            let _nextDue = sqlite3_column_text(_progressStmt, 5)
                                .flatMap
                                {
                                    String(cString: $0)
                                }
                            _targetProgress = (_progressId, _totalAttempts, _correctAttempts, _streak, _lastReviewed, _nextDue)
                        }
                        sqlite3_finalize(_progressStmt)
                    }

                    // merge progress from source to target
                    guard let _sourceData = _sourceProgress else
                    {
                        continue
                    }
                    if let _targetData = _targetProgress
                    {
                        // merge the progress data
                        let _newTotal = _targetData.total + _sourceData.total
                        let _newCorrect = _targetData.correct + _sourceData.correct
                        let _newStreak = max(_targetData.streak, _sourceData.streak)
                        let _newLastReviewed: String? = maxISO8601(_targetData.last, _sourceData.last)
                        let _newNextDue: String? = minISO8601(_targetData.next, _sourceData.next)
                        
                        // update target progress
                        var _updateStmt: OpaquePointer?
                        let _updateSql = "UPDATE flashcard_progress SET total_attempts=?, correct_attempts=?, streak=?, last_reviewed_at=?, next_due_at=? WHERE id=?;"
                        if sqlite3_prepare_v2(_db, _updateSql, -1, &_updateStmt, nil) == SQLITE_OK
                        {
                            let _sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                            
                            sqlite3_bind_int64(_updateStmt, 1, _newTotal)
                            sqlite3_bind_int64(_updateStmt, 2, _newCorrect)
                            sqlite3_bind_int64(_updateStmt, 3, _newStreak)
                            
                            if let _newLastReviewed = _newLastReviewed
                            {
                                sqlite3_bind_text(_updateStmt, 4, (_newLastReviewed as NSString).utf8String, -1, _sqliteTransient)
                            }
                            else
                            {
                                sqlite3_bind_null(_updateStmt, 4)
                            }
                            
                            if let _newNextDue = _newNextDue
                            {
                                sqlite3_bind_text(_updateStmt, 5, (_newNextDue as NSString).utf8String, -1, _sqliteTransient)
                            }
                            else
                            {
                                sqlite3_bind_null(_updateStmt, 5)
                            }
                            
                            sqlite3_bind_int64(_updateStmt, 6, _targetData.id)
                            _ = sqlite3_step(_updateStmt)
                            sqlite3_finalize(_updateStmt)
                        }
                        // delete source progress record
                        var _deleteStmt: OpaquePointer?
                        if sqlite3_prepare_v2(_db, "DELETE FROM flashcard_progress WHERE id=?;", -1, &_deleteStmt, nil) == SQLITE_OK
                        {
                            sqlite3_bind_int64(_deleteStmt, 1, _sourceData.id)
                            _ = sqlite3_step(_deleteStmt)
                            sqlite3_finalize(_deleteStmt)
                        }
                    }
                    else
                    {
                        // create new progress record for target
                        var _insertStmt: OpaquePointer?
                        let _insertSql = "INSERT INTO flashcard_progress (id, user_id, flashcard_id, total_attempts, correct_attempts, streak, last_reviewed_at, next_due_at) VALUES (?,?,?,?,?,?,?,?);"
                        if sqlite3_prepare_v2(_db, _insertSql, -1, &_insertStmt, nil) == SQLITE_OK
                        {
                            let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "flashcard_progress") ?? 1
                            
                            sqlite3_bind_int64(_insertStmt, 1, sqlite3_int64(_nextId))
                            sqlite3_bind_int64(_insertStmt, 2, sqlite3_int64(_userId))
                            sqlite3_bind_int64(_insertStmt, 3, _targetFlashId)
                            sqlite3_bind_int64(_insertStmt, 4, _sourceData.total)
                            sqlite3_bind_int64(_insertStmt, 5, _sourceData.correct)
                            sqlite3_bind_int64(_insertStmt, 6, _sourceData.streak)
                            
                            let _sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                            
                            if let _lastReviewed = _sourceData.last
                            {
                                sqlite3_bind_text(_insertStmt, 7, (_lastReviewed as NSString).utf8String, -1, _sqliteTransient)
                            }
                            else
                            {
                                sqlite3_bind_null(_insertStmt, 7)
                            }
                            
                            if let _nextDue = _sourceData.next
                            {
                                sqlite3_bind_text(_insertStmt, 8, (_nextDue as NSString).utf8String, -1, _sqliteTransient)
                            }
                            else
                            {
                                sqlite3_bind_null(_insertStmt, 8)
                            }
                            
                            _ = sqlite3_step(_insertStmt)
                            sqlite3_finalize(_insertStmt)
                        }
                        // delete source progress record
                        var _deleteStmt2: OpaquePointer?
                        if sqlite3_prepare_v2(_db, "DELETE FROM flashcard_progress WHERE id=?;", -1, &_deleteStmt2, nil) == SQLITE_OK
                        {
                            sqlite3_bind_int64(_deleteStmt2, 1, _sourceData.id)
                            _ = sqlite3_step(_deleteStmt2)
                            sqlite3_finalize(_deleteStmt2)
                        }
                    }
                }
                sqlite3_finalize(_fcStmt)
            }

            // clean up source set data
            var _deleteStmt: OpaquePointer?
            if sqlite3_prepare_v2(_db, "DELETE FROM set_progress WHERE set_id=?;", -1, &_deleteStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_deleteStmt, 1, _sourceSetId)
                _ = sqlite3_step(_deleteStmt)
                sqlite3_finalize(_deleteStmt)
            }
            
            if sqlite3_prepare_v2(_db, "DELETE FROM flashcards WHERE set_id=?;", -1, &_deleteStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_deleteStmt, 1, _sourceSetId)
                _ = sqlite3_step(_deleteStmt)
                sqlite3_finalize(_deleteStmt)
            }
        }

        // commit the transaction
        sqlite3_exec(_db, "COMMIT;", nil, nil, nil)

        // calculate aggregated progress for target set
        var _totalAttempts: Int64 = 0
        var _correctAttempts: Int64 = 0
        var _aggregateStmt: OpaquePointer?
        let _aggregateSql = "SELECT COALESCE(SUM(p.total_attempts),0), COALESCE(SUM(p.correct_attempts),0) FROM flashcard_progress p JOIN flashcards f ON f.id = p.flashcard_id WHERE p.user_id=? AND f.set_id=?;"
        if sqlite3_prepare_v2(_db, _aggregateSql, -1, &_aggregateStmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_aggregateStmt, 1, sqlite3_int64(_userId))
            sqlite3_bind_int64(_aggregateStmt, 2, _targetSetId)
            if sqlite3_step(_aggregateStmt) == SQLITE_ROW
            {
                _totalAttempts = sqlite3_column_int64(_aggregateStmt, 0)
                _correctAttempts = sqlite3_column_int64(_aggregateStmt, 1)
            }
            sqlite3_finalize(_aggregateStmt)
        }
        let _avgDifficulty: Double = (_totalAttempts > 0)
            ? (Double(_correctAttempts) / Double(_totalAttempts))
            : 0.0

        // check if set progress already exists
        var _checkStmt: OpaquePointer?
        var _existingId: Int64 = 0
        if sqlite3_prepare_v2(_db, "SELECT id FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;", -1, &_checkStmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_checkStmt, 1, sqlite3_int64(_userId))
            sqlite3_bind_int64(_checkStmt, 2, _targetSetId)
            if sqlite3_step(_checkStmt) == SQLITE_ROW
            {
                _existingId = sqlite3_column_int64(_checkStmt, 0)
            }
            sqlite3_finalize(_checkStmt)
        }
        if _existingId != 0
        {
            var _updateStmt: OpaquePointer?
            let _updateSql = "UPDATE set_progress SET total_attempts=?, correct_attempts=?, avg_difficulty=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
            if sqlite3_prepare_v2(_db, _updateSql, -1, &_updateStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_updateStmt, 1, _totalAttempts)
                sqlite3_bind_int64(_updateStmt, 2, _correctAttempts)
                sqlite3_bind_double(_updateStmt, 3, _avgDifficulty)
                sqlite3_bind_int64(_updateStmt, 4, _existingId)
                _ = sqlite3_step(_updateStmt)
                sqlite3_finalize(_updateStmt)
            }
        }
        else
        {
            var _insertStmt: OpaquePointer?
            let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "set_progress") ?? 1
            let _insertSql = "INSERT INTO set_progress (id, user_id, set_id, total_attempts, correct_attempts, avg_difficulty, updated_at) VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'));"
            if sqlite3_prepare_v2(_db, _insertSql, -1, &_insertStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_insertStmt, 1, sqlite3_int64(_nextId))
                sqlite3_bind_int64(_insertStmt, 2, sqlite3_int64(_userId))
                sqlite3_bind_int64(_insertStmt, 3, _targetSetId)
                sqlite3_bind_int64(_insertStmt, 4, _totalAttempts)
                sqlite3_bind_int64(_insertStmt, 5, _correctAttempts)
                sqlite3_bind_double(_insertStmt, 6, _avgDifficulty)
                _ = sqlite3_step(_insertStmt)
                sqlite3_finalize(_insertStmt)
            }
        }
    }

    // compare two iso-8601 timestamps and return the lexicographically larger (more recent)
    private static func maxISO8601(_ a: String?, _ b: String?) -> String?
    {
        // if both are nil, return nil
        if a == nil && b == nil
        {
            return nil
        }
        
        // if only a exists, return a
        if a != nil && b == nil
        {
            return a
        }
        
        // if only b exists, return b
        if a == nil && b != nil
        {
            return b
        }
        
        // if both exist, return the larger one
        if a != nil && b != nil
        {
            if a! >= b!
            {
                return a
            }
            else
            {
                return b
            }
        }
        
        return nil
    }

    // compare two iso-8601 timestamps and return the lexicographically smaller (earlier)
    private static func minISO8601(_ a: String?, _ b: String?) -> String?
    {
        // if both are nil, return nil
        if a == nil && b == nil
        {
            return nil
        }
        
        // if only a exists, return a
        if a != nil && b == nil
        {
            return a
        }
        
        // if only b exists, return b
        if a == nil && b != nil
        {
            return b
        }
        
        // if both exist, return the smaller one
        if a != nil && b != nil
        {
            if a! <= b!
            {
                return a
            }
            else
            {
                return b
            }
        }
        
        return nil
    }

    // helper to fetch set id by file path
    private static func fetchSetId(forFilePath path: String, db: OpaquePointer?) throws -> Int64?
    {
        var _stmt: OpaquePointer?
        let _sql = "SELECT id FROM flashcard_sets WHERE file_path=? LIMIT 1;"
        
        let _prepareResult = sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil)
        if _prepareResult != SQLITE_OK
        {
            let _errorMessage = String(cString: sqlite3_errmsg(db))
            let _error = NSError(
                domain: "SetPersistence",
                code: 2001,
                userInfo: [NSLocalizedDescriptionKey: "Failed to prepare set id query: \(_errorMessage)"]
            )
            throw _error
        }
        
        defer
        {
            sqlite3_finalize(_stmt)
        }
        
        // bind the file path parameter
        let _sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        sqlite3_bind_text(_stmt, 1, (path as NSString).utf8String, -1, _sqliteTransient)
        
        // execute and get result
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            return sqlite3_column_int64(_stmt, 0)
        }
        
        return nil
    }
}

