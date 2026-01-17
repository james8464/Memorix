/*
 * Converted to SQLite.swift
 *
 * Main changes:
 * - Replaced `import SQLite3` with `import SQLite`
 * - Removed `SQLITE_TRANSIENT` constant (not needed with SQLite.swift)
 * - Replaced `OpaquePointer?` database handles with `Connection?` from SQLite.swift
 * - Replaced `sqlite3_open`/`sqlite3_close` with `Connection(path)` initialization
 * - Replaced `sqlite3_exec` with `db.run(sql)` for executing SQL statements
 * - Replaced `sqlite3_prepare_v2`/`sqlite3_step`/`sqlite3_finalize` with `db.prepare()` and row iteration
 * - Replaced `sqlite3_column_*` with row index access
 * - Replaced `sqlite3_bind_*` with parameter binding in `db.prepare()` and `db.run()`
 * - Replaced `sqlite3_bind_null` with `nil` in parameter binding
 * - Replaced `sqlite3_changes` with `db.changes` property
 * - Replaced transactions with `db.run("BEGIN IMMEDIATE;")` and `db.run("COMMIT;")`
 * - All SQL execution now uses raw SQL strings via `db.run()` or `db.prepare()` to keep code readable and "A-Level friendly"
 */

// humanised

import Foundation
import SQLite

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
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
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

        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // prepare the insert statement
        let _insertSql = "INSERT OR IGNORE INTO flashcard_sets (id, user_id, folder_id, name, file_path) VALUES (?,?,?,?,?);"
        
        // SQLite.swift: Use nil for NULL values in parameter binding (replaces sqlite3_bind_null)
        do
        {
            // SQLite.swift handles optional values automatically - pass nil directly for NULL
            try _db.run(_insertSql, _nextSetId, _userId, _parentId, setName, fileURL.path)
            
            // SQLite.swift: Use db.changes property (replaces sqlite3_changes)
            // check for first set created achievement if insert was successful
            if _db.changes > 0
            {
                // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
                // check if this is the first set using the same database connection
                let _checkSql = "SELECT COUNT(1) FROM flashcard_sets WHERE user_id = ?;"
                var _isFirstSet = false
                
                let _checkStmt = try? _db.prepare(_checkSql, _userId)
                if let _row = _checkStmt?.makeIterator().next()
                {
                    // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                    if let _count = _row[0] as? Int64
                    {
                        _isFirstSet = (_count == 1)
                    }
                    else if let _count = _row[0] as? Int
                    {
                        _isFirstSet = (_count == 1)
                    }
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
        }
        catch
        {
            // Insert failed, continue to update
        }

        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // also update the set name and timestamp if it already exists
        let _updateSql = "UPDATE flashcard_sets SET name=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path=?;"
        try? _db.run(_updateSql, setName, fileURL.path)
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
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // prepare the update statement
        let _sql = "UPDATE flashcard_sets SET name=?, file_path=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path=?;"
        try? _db.run(_sql, newName, newPath, oldPath)
    }

    // SQLite.swift: Converted to use db.prepare() and row iteration (replaces sqlite3_prepare_v2/sqlite3_step/sqlite3_column_int64)
    // get the user id for a username
    static func dbUserId(for username: String, db: Connection?) -> Int?
    {
        guard let _db = db else { return nil }
        
        let _sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let _stmt = try? _db.prepare(_sql, username)
        if let _row = _stmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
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

    // SQLite.swift: Converted to use db.prepare() and db.run() with parameter binding
    // find an existing folder id or create one and return its id
    static func dbFindOrCreateFolder(userId: Int, parentId: Int?, name: String, db: Connection?) -> Int?
    {
        guard let _db = db else { return nil }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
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
        
        // SQLite.swift: Use parameter binding with optional values (replaces sqlite3_bind_null)
        var _foundId: Int? = nil
        if parentId == nil
        {
            let _stmt = try? _db.prepare(_selectSql, userId, name)
            if let _row = _stmt?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    _foundId = Int(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _foundId = _id
                }
            }
        }
        else
        {
            let _stmt = try? _db.prepare(_selectSql, userId, parentId!, name)
            if let _row = _stmt?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    _foundId = Int(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _foundId = _id
                }
            }
        }
        
        // return existing folder ID if found
        if _foundId != nil
        {
            return _foundId
        }

        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // create new folder if not found
        let _nextFolderId = DatabaseManager.nextAvailableId(db: _db, table: "folders") ?? 1

        var _insertSql = ""
        if parentId == nil
        {
            _insertSql = "INSERT INTO folders (id, user_id, name, parent_id) VALUES (?,?,?,NULL);"
        }
        else
        {
            _insertSql = "INSERT INTO folders (id, user_id, name, parent_id) VALUES (?,?,?,?);"
        }
        
        do
        {
            if parentId == nil
            {
                try _db.run(_insertSql, _nextFolderId, userId, name)
            }
            else
            {
                try _db.run(_insertSql, _nextFolderId, userId, name, parentId!)
            }
            return Int(_nextFolderId)
        }
        catch
        {
            return nil
        }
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
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }
        
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        try? _db.run("PRAGMA foreign_keys = ON;")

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

        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        // build a map of existing flashcards in the database
        var _existingMap: [String: [Int64]] = [:]
        
        let _sql = "SELECT id, term, definition FROM flashcards WHERE set_id=?;"
        
        if let _stmt = try? _db.prepare(_sql, _setId)
        {
            // collect all existing flashcards
            for _row in _stmt
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
                var _flashcardId: Int64 = 0
                if let _id = _row[0] as? Int64
                {
                    _flashcardId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _flashcardId = Int64(_id)
                }
                
                // get term from database
                let _term = _row[1] as? String ?? ""
                
                // get definition from database
                let _definition = _row[2] as? String ?? ""
                
                // create unique key for term+definition pair
                let _key = _term + "\u{1F}" + _definition
                
                // add to existing map
                if _existingMap[_key] == nil
                {
                    _existingMap[_key] = []
                }
                _existingMap[_key]!.append(_flashcardId)
            }
        }

        // SQLite.swift: Use db.run() for transactions (replaces sqlite3_exec)
        // start database transaction
        try? _db.run("BEGIN IMMEDIATE;")
        var _inserted = 0
        var _kept = 0
        var _deleted = 0

        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // prepare insert statement for new flashcards
        let _insertSql = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
        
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
                
                do
                {
                    try _db.run(_insertSql, _nextFlashcardId, _setId, _term, _definition)
                    _inserted += 1
                }
                catch
                {
                    // Insert failed, continue
                }
            }
        }

        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // delete flashcards that are no longer in the JSON file
        let _deleteSql = "DELETE FROM flashcards WHERE id=?;"
        
        // delete any remaining flashcards that weren't matched
        for _mapEntry in _existingMap
        {
            let _remainingIds = _mapEntry.value
            for _flashcardId in _remainingIds
            {
                try? _db.run(_deleteSql, _flashcardId)
                _deleted += 1
            }
        }

        // SQLite.swift: Use db.run() for transactions (replaces sqlite3_exec)
        // commit the transaction
        try? _db.run("COMMIT;")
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
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }
        
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        try? _db.run("PRAGMA foreign_keys = ON;")

        // get user ID
        guard let _userId = dbUserId(for: username, db: _db) else
        {
            return
        }

        // get target set ID
        var _targetSetIdOpt: Int64? = nil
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

        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        // build map of target flashcards (term+definition -> flashcard ID)
        var _targetMap: [String: Int64] = [:]
        
        let _sql = "SELECT id, term, definition FROM flashcards WHERE set_id=?;"
        
        if let _stmt = try? _db.prepare(_sql, _targetSetId)
        {
            for _row in _stmt
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
                var _flashcardId: Int64 = 0
                if let _id = _row[0] as? Int64
                {
                    _flashcardId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _flashcardId = Int64(_id)
                }
                
                let _term = _row[1] as? String ?? ""
                let _definition = _row[2] as? String ?? ""
                
                // create unique key for this flashcard
                let _key = _term + "\u{1F}" + _definition
                _targetMap[_key] = _flashcardId
            }
        }

        // SQLite.swift: Use db.run() for transactions (replaces sqlite3_exec)
        // start transaction for progress migration
        try? _db.run("BEGIN IMMEDIATE;")

        // process each source set
        for _sourceUrl in sourceURLs
        {
            var _sourceIdOpt: Int64? = nil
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

            // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
            // get flashcards from source set
            let _fcSql = "SELECT id, term, definition FROM flashcards WHERE set_id=?;"
            if let _fcStmt = try? _db.prepare(_fcSql, _sourceSetId)
            {
                for _row in _fcStmt
                {
                    // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
                    var _sourceFlashId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _sourceFlashId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sourceFlashId = Int64(_id)
                    }
                    
                    let _term = _row[1] as? String ?? ""
                    let _definition = _row[2] as? String ?? ""
                    let _key = _term + "\u{1F}" + _definition
                    guard let _targetFlashId = _targetMap[_key] else
                    {
                        continue
                    }

                    // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
                    // track progress for both source and target flashcards
                    var _sourceProgress: (id: Int64, total: Int64, correct: Int64, streak: Int64, last: String?, next: String?)? = nil
                    var _targetProgress: (id: Int64, total: Int64, correct: Int64, streak: Int64, last: String?, next: String?)? = nil

                    let _selectProgressSql = "SELECT id, total_attempts, correct_attempts, streak, last_reviewed_at, next_due_at FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
                    
                    // get source progress
                    let _sourceProgressStmt = try? _db.prepare(_selectProgressSql, _userId, _sourceFlashId)
                    if let _row = _sourceProgressStmt?.makeIterator().next()
                    {
                        // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
                        var _progressId: Int64 = 0
                        if let _id = _row[0] as? Int64
                        {
                            _progressId = _id
                        }
                        else if let _id = _row[0] as? Int
                        {
                            _progressId = Int64(_id)
                        }
                        
                        var _totalAttempts: Int64 = 0
                        if let _total = _row[1] as? Int64
                        {
                            _totalAttempts = _total
                        }
                        else if let _total = _row[1] as? Int
                        {
                            _totalAttempts = Int64(_total)
                        }
                        
                        var _correctAttempts: Int64 = 0
                        if let _correct = _row[2] as? Int64
                        {
                            _correctAttempts = _correct
                        }
                        else if let _correct = _row[2] as? Int
                        {
                            _correctAttempts = Int64(_correct)
                        }
                        
                        var _streak: Int64 = 0
                        if let _streakVal = _row[3] as? Int64
                        {
                            _streak = _streakVal
                        }
                        else if let _streakVal = _row[3] as? Int
                        {
                            _streak = Int64(_streakVal)
                        }
                        
                        let _lastReviewed = _row[4] as? String
                        let _nextDue = _row[5] as? String
                        _sourceProgress = (_progressId, _totalAttempts, _correctAttempts, _streak, _lastReviewed, _nextDue)
                    }
                    
                    // get target progress
                    let _targetProgressStmt = try? _db.prepare(_selectProgressSql, _userId, _targetFlashId)
                    if let _row = _targetProgressStmt?.makeIterator().next()
                    {
                        // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
                        var _progressId: Int64 = 0
                        if let _id = _row[0] as? Int64
                        {
                            _progressId = _id
                        }
                        else if let _id = _row[0] as? Int
                        {
                            _progressId = Int64(_id)
                        }
                        
                        var _totalAttempts: Int64 = 0
                        if let _total = _row[1] as? Int64
                        {
                            _totalAttempts = _total
                        }
                        else if let _total = _row[1] as? Int
                        {
                            _totalAttempts = Int64(_total)
                        }
                        
                        var _correctAttempts: Int64 = 0
                        if let _correct = _row[2] as? Int64
                        {
                            _correctAttempts = _correct
                        }
                        else if let _correct = _row[2] as? Int
                        {
                            _correctAttempts = Int64(_correct)
                        }
                        
                        var _streak: Int64 = 0
                        if let _streakVal = _row[3] as? Int64
                        {
                            _streak = _streakVal
                        }
                        else if let _streakVal = _row[3] as? Int
                        {
                            _streak = Int64(_streakVal)
                        }
                        
                        let _lastReviewed = _row[4] as? String
                        let _nextDue = _row[5] as? String
                        _targetProgress = (_progressId, _totalAttempts, _correctAttempts, _streak, _lastReviewed, _nextDue)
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
                        
                        // SQLite.swift: Use db.run() with parameter binding, using nil for NULL values (replaces sqlite3_bind_null)
                        // update target progress
                        let _updateSql = "UPDATE flashcard_progress SET total_attempts=?, correct_attempts=?, streak=?, last_reviewed_at=?, next_due_at=? WHERE id=?;"
                        // SQLite.swift handles optional values automatically - pass nil directly for NULL
                        try? _db.run(_updateSql, _newTotal, _newCorrect, _newStreak, _newLastReviewed, _newNextDue, _targetData.id)
                        
                        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
                        // delete source progress record
                        try? _db.run("DELETE FROM flashcard_progress WHERE id=?;", _sourceData.id)
                    }
                    else
                    {
                        // SQLite.swift: Use db.run() with parameter binding, using nil for NULL values (replaces sqlite3_bind_null)
                        // create new progress record for target
                        let _insertSql = "INSERT INTO flashcard_progress (id, user_id, flashcard_id, total_attempts, correct_attempts, streak, last_reviewed_at, next_due_at) VALUES (?,?,?,?,?,?,?,?);"
                        let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "flashcard_progress") ?? 1
                        
                        // SQLite.swift handles optional values automatically - pass nil directly for NULL
                        try? _db.run(_insertSql, _nextId, _userId, _targetFlashId, _sourceData.total, _sourceData.correct, _sourceData.streak, _sourceData.last, _sourceData.next)
                        
                        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
                        // delete source progress record
                        try? _db.run("DELETE FROM flashcard_progress WHERE id=?;", _sourceData.id)
                    }
                }
            }

            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            // clean up source set data
            try? _db.run("DELETE FROM set_progress WHERE set_id=?;", _sourceSetId)
            try? _db.run("DELETE FROM flashcards WHERE set_id=?;", _sourceSetId)
        }

        // SQLite.swift: Use db.run() for transactions (replaces sqlite3_exec)
        // commit the transaction
        try? _db.run("COMMIT;")

        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        // calculate aggregated progress for target set
        var _totalAttempts: Int64 = 0
        var _correctAttempts: Int64 = 0
        
        // get all flashcard IDs for this set
        var _flashcardIds: [Int64] = []
        let _getFlashcardIdsSQL = "SELECT id FROM flashcards WHERE set_id=?;"
        if let _stmt = try? _db.prepare(_getFlashcardIdsSQL, _targetSetId)
        {
            for _row in _stmt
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
        
        // sum attempts for each flashcard
        for _flashcardId in _flashcardIds
        {
            let _getProgressSQL = "SELECT total_attempts, correct_attempts FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
            let _progressStmt = try? _db.prepare(_getProgressSQL, _userId, _flashcardId)
            if let _row = _progressStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64)
                if let _total = _row[0] as? Int64
                {
                    _totalAttempts += _total
                }
                else if let _total = _row[0] as? Int
                {
                    _totalAttempts += Int64(_total)
                }
                
                if let _correct = _row[1] as? Int64
                {
                    _correctAttempts += _correct
                }
                else if let _correct = _row[1] as? Int
                {
                    _correctAttempts += Int64(_correct)
                }
            }
        }
        let _avgDifficulty: Double = (_totalAttempts > 0)
            ? (Double(_correctAttempts) / Double(_totalAttempts))
            : 0.0

        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // check if set progress already exists
        var _existingId: Int64 = 0
        let _checkSql = "SELECT id FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        let _checkStmt = try? _db.prepare(_checkSql, _userId, _targetSetId)
        if let _row = _checkStmt?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                _existingId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _existingId = Int64(_id)
            }
        }
        
        if _existingId != 0
        {
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            let _updateSql = "UPDATE set_progress SET total_attempts=?, correct_attempts=?, avg_difficulty=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
            try? _db.run(_updateSql, _totalAttempts, _correctAttempts, _avgDifficulty, _existingId)
        }
        else
        {
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "set_progress") ?? 1
            let _insertSql = "INSERT INTO set_progress (id, user_id, set_id, total_attempts, correct_attempts, avg_difficulty, updated_at) VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'));"
            try? _db.run(_insertSql, _nextId, _userId, _targetSetId, _totalAttempts, _correctAttempts, _avgDifficulty)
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

    // SQLite.swift: Converted to use db.prepare() and row iteration (replaces sqlite3_prepare_v2/sqlite3_step/sqlite3_column_int64)
    // helper to fetch set id by file path
    private static func fetchSetId(forFilePath path: String, db: Connection?) throws -> Int64?
    {
        guard let _db = db else
        {
            throw NSError(
                domain: "SetPersistence",
                code: 2001,
                userInfo: [NSLocalizedDescriptionKey: "Database connection is nil"]
            )
        }
        
        let _sql = "SELECT id FROM flashcard_sets WHERE file_path=? LIMIT 1;"
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        do
        {
            let _stmt = try _db.prepare(_sql, path)
            if let _row = _stmt.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                if let _id = _row[0] as? Int64
                {
                    return _id
                }
                else if let _id = _row[0] as? Int
                {
                    return Int64(_id)
                }
            }
            return nil
        }
        catch
        {
            let _error = NSError(
                domain: "SetPersistence",
                code: 2001,
                userInfo: [NSLocalizedDescriptionKey: "Failed to prepare set id query: \(error.localizedDescription)"]
            )
            throw _error
        }
    }
}
