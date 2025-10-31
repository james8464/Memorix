import Foundation
import SQLite3

struct SetPersistence
{
    // MARK: - File helpers

    // copies a file from one url to another, overwriting any existing destination
    static func copyFile(from src: URL, to dst: URL) throws
    {
        let _fm = FileManager.default
        if _fm.fileExists(atPath: dst.path)
        {
            try _fm.removeItem(at: dst)
        }
        try _fm.copyItem(at: src, to: dst)
    }

    // overwrites a destination file with the contents of a source file
    static func overwriteFile(at dst: URL, withContentsOf src: URL) throws
    {
        try copyFile(from: src, to: dst)
    }

    // finds the next available set file url and base name in a folder
    static func nextAvailableSetURL(
        in parent: URL,
        base: String,
        ext: String
    ) -> (URL, String)
    {
        let _fm = FileManager.default
        var _candidateBase = base
        var _candidateUrl = parent
            .appendingPathComponent(_candidateBase)
            .appendingPathExtension(ext)
        var _counter = 2
        while _fm.fileExists(atPath: _candidateUrl.path)
        {
            _candidateBase = "\(base) \(_counter)"
            _candidateUrl = parent
                .appendingPathComponent(_candidateBase)
                .appendingPathExtension(ext)
            _counter += 1
        }
        return (_candidateUrl, _candidateBase)
    }

    // MARK: - Database helpers (shared)

    // computes path components of a url relative to a root url safely
    static func relativeComponents(of url: URL, under root: URL) -> [String]
    {
        let _uComps = url.standardizedFileURL.pathComponents
        let _rComps = root.standardizedFileURL.pathComponents
        if _uComps.count >= _rComps.count &&
            _uComps.prefix(_rComps.count).elementsEqual(_rComps)
        {
            return Array(_uComps.dropFirst(_rComps.count))
        }
        return []
    }

    // inserts or updates a flashcard set record for a file url
    static func dbInsertSetRecord(
        fileURL: URL,
        setName: String,
        username: String
    )
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }

        guard let _userId = dbUserId(for: username, db: _db) else { return }

        let _parentFolderUrl = fileURL.deletingLastPathComponent()
        let _root = DatabaseManager.userFolderURL(username: username)
        let _components = relativeComponents(of: _parentFolderUrl, under: _root)
        var _parentId: Int? = nil
        for _name in _components where !_name.isEmpty
        {
            _parentId = dbFindOrCreateFolder(
                userId: _userId,
                parentId: _parentId,
                name: _name,
                db: _db
            )
        }

        let _nextSetId = DatabaseManager.nextAvailableId(
            db: _db,
            table: "flashcard_sets"
        ) ?? 1

        let _insertSql = "INSERT OR IGNORE INTO flashcard_sets (id, user_id, folder_id, name, file_path) VALUES (?,?,?,?,?);"
        var _stmt: OpaquePointer?
        let _sqliteTransient = unsafeBitCast(
            -1,
            to: sqlite3_destructor_type.self
        )
        guard sqlite3_prepare_v2(_db, _insertSql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_nextSetId))
        sqlite3_bind_int64(_stmt, 2, sqlite3_int64(_userId))
        if let _pid = _parentId
        {
            sqlite3_bind_int64(_stmt, 3, sqlite3_int64(_pid))
        }
        else
        {
            sqlite3_bind_null(_stmt, 3)
        }
        sqlite3_bind_text(
            _stmt,
            4,
            (setName as NSString).utf8String,
            -1,
            _sqliteTransient
        )
        sqlite3_bind_text(
            _stmt,
            5,
            (fileURL.path as NSString).utf8String,
            -1,
            _sqliteTransient
        )
        let _stepResult = sqlite3_step(_stmt)
        
        // Check for first set created achievement if insert was successful
        // Use sqlite3_changes to verify a row was actually inserted (not ignored)
        if _stepResult == SQLITE_DONE && sqlite3_changes(_db) > 0
        {
            // Check if this is the first set using the same database connection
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
            
            if _isFirstSet
            {
                // Unlock achievement directly using the same database connection
                let _keys = OnboardingAchievements.shared.checkFirstSetCreated(db: _db, userId: Int(_userId))
                if !_keys.isEmpty
                {
                    AchievementsService.shared.unlockAchievements(db: _db, userId: Int(_userId), keys: _keys)
                }
            }
        }

        let _updateSql = "UPDATE flashcard_sets SET name=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path=?;"
        var _stmt2: OpaquePointer?
        if sqlite3_prepare_v2(_db, _updateSql, -1, &_stmt2, nil) == SQLITE_OK
        {
            sqlite3_bind_text(
                _stmt2,
                1,
                (setName as NSString).utf8String,
                -1,
                _sqliteTransient
            )
            sqlite3_bind_text(
                _stmt2,
                2,
                (fileURL.path as NSString).utf8String,
                -1,
                _sqliteTransient
            )
            _ = sqlite3_step(_stmt2)
            sqlite3_finalize(_stmt2)
        }
    }

    // updates a set record's file path and name
    static func dbUpdateSetPath(
        oldPath: String,
        newPath: String,
        newName: String
    )
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }
        let _sqliteTransient = unsafeBitCast(
            -1,
            to: sqlite3_destructor_type.self
        )
        let _sql = "UPDATE flashcard_sets SET name=?, file_path=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path=?;"
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(
                _stmt,
                1,
                (newName as NSString).utf8String,
                -1,
                _sqliteTransient
            )
            sqlite3_bind_text(
                _stmt,
                2,
                (newPath as NSString).utf8String,
                -1,
                _sqliteTransient
            )
            sqlite3_bind_text(
                _stmt,
                3,
                (oldPath as NSString).utf8String,
                -1,
                _sqliteTransient
            )
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }
    }

    // gets the user id for a username
    static func dbUserId(for username: String, db: OpaquePointer?) -> Int?
    {
        let _sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var _stmt: OpaquePointer?
        let _sqliteTransient = unsafeBitCast(
            -1,
            to: sqlite3_destructor_type.self
        )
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
            _sqliteTransient
        )
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            return Int(sqlite3_column_int64(_stmt, 0))
        }
        return nil
    }

    // finds an existing folder id or creates one and returns its id
    static func dbFindOrCreateFolder(
        userId: Int,
        parentId: Int?,
        name: String,
        db: OpaquePointer?
    ) -> Int?
    {
        let _selectSql = parentId == nil ?
        "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;" :
        "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
        var _stmt: OpaquePointer?
        let _sqliteTransient = unsafeBitCast(
            -1,
            to: sqlite3_destructor_type.self
        )
        guard sqlite3_prepare_v2(db, _selectSql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return nil
        }
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
        if let _pid = parentId
        {
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(_pid))
            sqlite3_bind_text(
                _stmt,
                3,
                (name as NSString).utf8String,
                -1,
                _sqliteTransient
            )
        }
        else
        {
            sqlite3_bind_text(
                _stmt,
                2,
                (name as NSString).utf8String,
                -1,
                _sqliteTransient
            )
        }
        var _foundId: Int? = nil
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            _foundId = Int(sqlite3_column_int64(_stmt, 0))
        }
        sqlite3_finalize(_stmt)
        if let _id = _foundId
        {
            return _id
        }

        let _nextFolderId = DatabaseManager.nextAvailableId(
            db: db,
            table: "folders"
        ) ?? 1

        let _insertSql = parentId == nil ?
        "INSERT INTO folders (id, user_id, name, parent_id) VALUES (?,?,?,NULL);" :
        "INSERT INTO folders (id, user_id, name, parent_id) VALUES (?,?,?,?);"
        guard sqlite3_prepare_v2(db, _insertSql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return nil
        }
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_nextFolderId))
        sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
        sqlite3_bind_text(
            _stmt,
            3,
            (name as NSString).utf8String,
            -1,
            _sqliteTransient
        )
        if let _pid = parentId
        {
            sqlite3_bind_int64(_stmt, 4, sqlite3_int64(_pid))
        }
        guard sqlite3_step(_stmt) == SQLITE_DONE else
        {
            sqlite3_finalize(_stmt)
            return nil
        }
        sqlite3_finalize(_stmt)
        return Int(_nextFolderId)
    }

    // MARK: - Flashcards sync

    // strips markdown/html-like formatting to plain text
    static func stripMarkup(_ s: String) -> String
    {
        var _out = s
        _out = _out.replacingOccurrences(of: "&lt;", with: "<")
        _out = _out.replacingOccurrences(of: "&gt;", with: ">")
        _out = _out.replacingOccurrences(of: "**", with: "")
        _out = _out.replacingOccurrences(of: "*", with: "")
        _out = _out.replacingOccurrences(of: "~~", with: "")
        let _simpleTags = [
            "<u>",
            "</u>",
            "</mark>",
            "</sub>",
            "</sup>",
            "</span>"
        ]
        for _tag in _simpleTags
        {
            _out = _out.replacingOccurrences(of: _tag, with: "")
        }
        _out = removeOpeningTag(_out, tag: "mark")
        _out = removeOpeningTag(_out, tag: "span")
        return _out
    }

    // removes an opening tag like <tag ...>
    private static func removeOpeningTag(_ s: String, tag: String) -> String
    {
        var _result = s
        while let _range = _result.range(of: "<\(tag)")
        {
            if let _end = _result[_range.lowerBound...].firstIndex(of: ">")
            {
                _result.removeSubrange(_range.lowerBound..._end)
            }
            else
            {
                break
            }
        }
        return _result
    }

    // synchronises the flashcards table with the json file for a set
    static func syncFlashcardsForSet(fileURL: URL, username: String)
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        var _setId: Int64 = 0
        do
        {
            _setId = try fetchSetId(forFilePath: fileURL.path, db: _db) ?? 0
        }
        catch
        {
            return
        }
        if _setId == 0 { return }

        guard let _data = try? Data(contentsOf: fileURL),
              let _obj = try? JSONSerialization.jsonObject(with: _data, options: []),
              let _dict = _obj as? [String: Any],
              let _arr = _dict["cards"] as? [[String: Any]] else
        {
            return
        }
        var _newPairs: [(String, String)] = []
        _newPairs.reserveCapacity(_arr.count)
        for _c in _arr
        {
            let _t = stripMarkup((_c["term"] as? String) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let _d = stripMarkup((_c["definition"] as? String) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !_t.isEmpty && !_d.isEmpty
            {
                _newPairs.append((_t, _d))
            }
        }

        var _existingMap: [String: [Int64]] = [:]
        do
        {
            var _stmt: OpaquePointer?
            let _sql = "SELECT id, term, definition FROM flashcards WHERE set_id=?;"
            if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _setId)
                while sqlite3_step(_stmt) == SQLITE_ROW
                {
                    let _fid = sqlite3_column_int64(_stmt, 0)
                    let _t = sqlite3_column_text(_stmt, 1)
                        .flatMap { String(cString: $0) } ?? ""
                    let _d = sqlite3_column_text(_stmt, 2)
                        .flatMap { String(cString: $0) } ?? ""
                    let _key = _t + "\u{1F}" + _d
                    _existingMap[_key, default: []].append(_fid)
                }
                sqlite3_finalize(_stmt)
            }
        }

        _ = sqlite3_exec(_db, "BEGIN IMMEDIATE;", nil, nil, nil)
        var _inserted = 0
        var _kept = 0
        var _deleted = 0

        do
        {
            var _insertStmt: OpaquePointer?
            let _insertSql = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
            if sqlite3_prepare_v2(_db, _insertSql, -1, &_insertStmt, nil) == SQLITE_OK
            {
                for (_t, _d) in _newPairs
                {
                    let _key = _t + "\u{1F}" + _d
                    if var _ids = _existingMap[_key], !_ids.isEmpty
                    {
                        _ = _ids.removeFirst()
                        _existingMap[_key] = _ids
                        _kept += 1
                    }
                    else
                    {
                        let _nextFlashId = DatabaseManager.nextAvailableId(
                            db: _db,
                            table: "flashcards"
                        ) ?? 1
                        sqlite3_bind_int64(
                            _insertStmt,
                            1,
                            sqlite3_int64(_nextFlashId)
                        )
                        sqlite3_bind_int64(_insertStmt, 2, _setId)
                        sqlite3_bind_text(
                            _insertStmt,
                            3,
                            (_t as NSString).utf8String,
                            -1,
                            unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                        )
                        sqlite3_bind_text(
                            _insertStmt,
                            4,
                            (_d as NSString).utf8String,
                            -1,
                            unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                        )
                        if sqlite3_step(_insertStmt) == SQLITE_DONE
                        {
                            _inserted += 1
                        }
                        sqlite3_reset(_insertStmt)
                        sqlite3_clear_bindings(_insertStmt)
                    }
                }
                sqlite3_finalize(_insertStmt)
            }
        }

        do
        {
            var _deleteStmt: OpaquePointer?
            let _deleteSql = "DELETE FROM flashcards WHERE id=?;"
            if sqlite3_prepare_v2(_db, _deleteSql, -1, &_deleteStmt, nil) == SQLITE_OK
            {
                for (_, _ids) in _existingMap
                {
                    for _id in _ids
                    {
                        sqlite3_bind_int64(_deleteStmt, 1, _id)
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
        }

        _ = sqlite3_exec(_db, "COMMIT;", nil, nil, nil)
        #if DEBUG
        print(
            "[SetPersistence] Synced flashcards for set_id=\(_setId): " +
            "inserted=\(_inserted), deleted=\(_deleted), kept=\(_kept), total=\(_newPairs.count)"
        )
        #endif
    }

    // migrates user progress from source sets into a target set and cleans up
    static func migrateProgressToTarget(
        targetURL: URL,
        sourceURLs: [URL],
        username: String
    )
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        guard let _userId = dbUserId(for: username, db: _db) else { return }

        let _setIdOpt = try? fetchSetId(forFilePath: targetURL.path, db: _db)
        guard let _setId = _setIdOpt, _setId != 0 else
        {
            #if DEBUG
            print(
                "[SetPersistence] migrateProgressToTarget: target set id not found for \(targetURL.path)"
            )
            #endif
            return
        }

        var _targetMap: [String: Int64] = [:]
        do
        {
            var _stmt: OpaquePointer?
            let _sql = "SELECT id, term, definition FROM flashcards WHERE set_id=?;"
            if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _setId)
                while sqlite3_step(_stmt) == SQLITE_ROW
                {
                    let _fid = sqlite3_column_int64(_stmt, 0)
                    let _t = sqlite3_column_text(_stmt, 1)
                        .flatMap { String(cString: $0) } ?? ""
                    let _d = sqlite3_column_text(_stmt, 2)
                        .flatMap { String(cString: $0) } ?? ""
                    let _key = _t + "\u{1F}" + _d
                    _targetMap[_key] = _fid
                }
                sqlite3_finalize(_stmt)
            }
        }

        _ = sqlite3_exec(_db, "BEGIN IMMEDIATE;", nil, nil, nil)

        for _srcUrl in sourceURLs
        {
            let _srcIdOpt = try? fetchSetId(forFilePath: _srcUrl.path, db: _db)
            guard let _sourceSetId = _srcIdOpt, _sourceSetId != 0 else { continue }

            var _fcStmt: OpaquePointer?
            let _fcSql = "SELECT id, term, definition FROM flashcards WHERE set_id=?;"
            if sqlite3_prepare_v2(_db, _fcSql, -1, &_fcStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_fcStmt, 1, _sourceSetId)
                while sqlite3_step(_fcStmt) == SQLITE_ROW
                {
                    let _sourceFlashId = sqlite3_column_int64(_fcStmt, 0)
                    let _t = sqlite3_column_text(_fcStmt, 1)
                        .flatMap { String(cString: $0) } ?? ""
                    let _d = sqlite3_column_text(_fcStmt, 2)
                        .flatMap { String(cString: $0) } ?? ""
                    let _key = _t + "\u{1F}" + _d
                    guard let _targetFlashId = _targetMap[_key] else { continue }

                    var _srcProg: (id: Int64, total: Int64, correct: Int64, streak: Int64, last: String?, next: String?)? = nil
                    var _tgtProg: (id: Int64, total: Int64, correct: Int64, streak: Int64, last: String?, next: String?)? = nil

                    var _pStmt: OpaquePointer?
                    let _selProg = "SELECT id, total_attempts, correct_attempts, streak, last_reviewed_at, next_due_at FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
                    if sqlite3_prepare_v2(_db, _selProg, -1, &_pStmt, nil) == SQLITE_OK
                    {
                        sqlite3_bind_int64(_pStmt, 1, sqlite3_int64(_userId))
                        sqlite3_bind_int64(_pStmt, 2, _sourceFlashId)
                        if sqlite3_step(_pStmt) == SQLITE_ROW
                        {
                            let _pid = sqlite3_column_int64(_pStmt, 0)
                            let _total = sqlite3_column_int64(_pStmt, 1)
                            let _correct = sqlite3_column_int64(_pStmt, 2)
                            let _streak = sqlite3_column_int64(_pStmt, 3)
                            let _last = sqlite3_column_text(_pStmt, 4)
                                .flatMap { String(cString: $0) }
                            let _next = sqlite3_column_text(_pStmt, 5)
                                .flatMap { String(cString: $0) }
                            _srcProg = (_pid, _total, _correct, _streak, _last, _next)
                        }
                        sqlite3_reset(_pStmt)
                        sqlite3_clear_bindings(_pStmt)
                        sqlite3_bind_int64(_pStmt, 1, sqlite3_int64(_userId))
                        sqlite3_bind_int64(_pStmt, 2, _targetFlashId)
                        if sqlite3_step(_pStmt) == SQLITE_ROW
                        {
                            let _pid = sqlite3_column_int64(_pStmt, 0)
                            let _total = sqlite3_column_int64(_pStmt, 1)
                            let _correct = sqlite3_column_int64(_pStmt, 2)
                            let _streak = sqlite3_column_int64(_pStmt, 3)
                            let _last = sqlite3_column_text(_pStmt, 4)
                                .flatMap { String(cString: $0) }
                            let _next = sqlite3_column_text(_pStmt, 5)
                                .flatMap { String(cString: $0) }
                            _tgtProg = (_pid, _total, _correct, _streak, _last, _next)
                        }
                        sqlite3_finalize(_pStmt)
                    }

                    guard let _s = _srcProg else { continue }
                    if let _t = _tgtProg
                    {
                        let _newTotal = _t.total + _s.total
                        let _newCorrect = _t.correct + _s.correct
                        let _newStreak = max(_t.streak, _s.streak)
                        let _newLast: String? = maxISO8601(_t.last, _s.last)
                        let _newNext: String? = minISO8601(_t.next, _s.next)
                        var _uStmt: OpaquePointer?
                        let _upd = "UPDATE flashcard_progress SET total_attempts=?, correct_attempts=?, streak=?, last_reviewed_at=?, next_due_at=? WHERE id=?;"
                        if sqlite3_prepare_v2(_db, _upd, -1, &_uStmt, nil) == SQLITE_OK
                        {
                            sqlite3_bind_int64(_uStmt, 1, _newTotal)
                            sqlite3_bind_int64(_uStmt, 2, _newCorrect)
                            sqlite3_bind_int64(_uStmt, 3, _newStreak)
                            if let _newLast
                            {
                                sqlite3_bind_text(
                                    _uStmt,
                                    4,
                                    (_newLast as NSString).utf8String,
                                    -1,
                                    unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                                )
                            }
                            else
                            {
                                sqlite3_bind_null(_uStmt, 4)
                            }
                            if let _newNext
                            {
                                sqlite3_bind_text(
                                    _uStmt,
                                    5,
                                    (_newNext as NSString).utf8String,
                                    -1,
                                    unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                                )
                            }
                            else
                            {
                                sqlite3_bind_null(_uStmt, 5)
                            }
                            sqlite3_bind_int64(_uStmt, 6, _t.id)
                            _ = sqlite3_step(_uStmt)
                            sqlite3_finalize(_uStmt)
                        }
                        var _dStmt: OpaquePointer?
                        if sqlite3_prepare_v2(
                            _db,
                            "DELETE FROM flashcard_progress WHERE id=?;",
                            -1,
                            &_dStmt,
                            nil
                        ) == SQLITE_OK
                        {
                            sqlite3_bind_int64(_dStmt, 1, _s.id)
                            _ = sqlite3_step(_dStmt)
                            sqlite3_finalize(_dStmt)
                        }
                    }
                    else
                    {
                        var _iStmt: OpaquePointer?
                        let _ins = "INSERT INTO flashcard_progress (id, user_id, flashcard_id, total_attempts, correct_attempts, streak, last_reviewed_at, next_due_at) VALUES (?,?,?,?,?,?,?,?);"
                        if sqlite3_prepare_v2(_db, _ins, -1, &_iStmt, nil) == SQLITE_OK
                        {
                            let _nextId = DatabaseManager.nextAvailableId(
                                db: _db,
                                table: "flashcard_progress"
                            ) ?? 1
                            sqlite3_bind_int64(_iStmt, 1, sqlite3_int64(_nextId))
                            sqlite3_bind_int64(_iStmt, 2, sqlite3_int64(_userId))
                            sqlite3_bind_int64(_iStmt, 3, _targetFlashId)
                            sqlite3_bind_int64(_iStmt, 4, _s.total)
                            sqlite3_bind_int64(_iStmt, 5, _s.correct)
                            sqlite3_bind_int64(_iStmt, 6, _s.streak)
                            if let _last = _s.last
                            {
                                sqlite3_bind_text(
                                    _iStmt,
                                    7,
                                    (_last as NSString).utf8String,
                                    -1,
                                    unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                                )
                            }
                            else
                            {
                                sqlite3_bind_null(_iStmt, 7)
                            }
                            if let _next = _s.next
                            {
                                sqlite3_bind_text(
                                    _iStmt,
                                    8,
                                    (_next as NSString).utf8String,
                                    -1,
                                    unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                                )
                            }
                            else
                            {
                                sqlite3_bind_null(_iStmt, 8)
                            }
                            _ = sqlite3_step(_iStmt)
                            sqlite3_finalize(_iStmt)
                        }
                        var _dStmt2: OpaquePointer?
                        if sqlite3_prepare_v2(
                            _db,
                            "DELETE FROM flashcard_progress WHERE id=?;",
                            -1,
                            &_dStmt2,
                            nil
                        ) == SQLITE_OK
                        {
                            sqlite3_bind_int64(_dStmt2, 1, _s.id)
                            _ = sqlite3_step(_dStmt2)
                            sqlite3_finalize(_dStmt2)
                        }
                    }
                }
                sqlite3_finalize(_fcStmt)
            }

            var _delStmt: OpaquePointer?
            if sqlite3_prepare_v2(
                _db,
                "DELETE FROM set_progress WHERE set_id=?;",
                -1,
                &_delStmt,
                nil
            ) == SQLITE_OK
            {
                sqlite3_bind_int64(_delStmt, 1, _sourceSetId)
                _ = sqlite3_step(_delStmt)
                sqlite3_finalize(_delStmt)
            }
            if sqlite3_prepare_v2(
                _db,
                "DELETE FROM flashcards WHERE set_id=?;",
                -1,
                &_delStmt,
                nil
            ) == SQLITE_OK
            {
                sqlite3_bind_int64(_delStmt, 1, _sourceSetId)
                _ = sqlite3_step(_delStmt)
                sqlite3_finalize(_delStmt)
            }
        }

        _ = sqlite3_exec(_db, "COMMIT;", nil, nil, nil)

        var _totalAttempts: Int64 = 0
        var _correctAttempts: Int64 = 0
        var _stmtAgg: OpaquePointer?
        let _aggSql = "SELECT COALESCE(SUM(p.total_attempts),0), COALESCE(SUM(p.correct_attempts),0) FROM flashcard_progress p JOIN flashcards f ON f.id = p.flashcard_id WHERE p.user_id=? AND f.set_id=?;"
        if sqlite3_prepare_v2(_db, _aggSql, -1, &_stmtAgg, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmtAgg, 1, sqlite3_int64(_userId))
            sqlite3_bind_int64(_stmtAgg, 2, _setId)
            if sqlite3_step(_stmtAgg) == SQLITE_ROW
            {
                _totalAttempts = sqlite3_column_int64(_stmtAgg, 0)
                _correctAttempts = sqlite3_column_int64(_stmtAgg, 1)
            }
            sqlite3_finalize(_stmtAgg)
        }
        let _avgDifficulty: Double = (_totalAttempts > 0)
            ? (Double(_correctAttempts) / Double(_totalAttempts))
            : 0.0

        var _checkStmt: OpaquePointer?
        var _existingId: Int64 = 0
        if sqlite3_prepare_v2(
            _db,
            "SELECT id FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;",
            -1,
            &_checkStmt,
            nil
        ) == SQLITE_OK
        {
            sqlite3_bind_int64(_checkStmt, 1, sqlite3_int64(_userId))
            sqlite3_bind_int64(_checkStmt, 2, _setId)
            if sqlite3_step(_checkStmt) == SQLITE_ROW
            {
                _existingId = sqlite3_column_int64(_checkStmt, 0)
            }
            sqlite3_finalize(_checkStmt)
        }
        if _existingId != 0
        {
            var _updStmt: OpaquePointer?
            let _upd = "UPDATE set_progress SET total_attempts=?, correct_attempts=?, avg_difficulty=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
            if sqlite3_prepare_v2(_db, _upd, -1, &_updStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_updStmt, 1, _totalAttempts)
                sqlite3_bind_int64(_updStmt, 2, _correctAttempts)
                sqlite3_bind_double(_updStmt, 3, _avgDifficulty)
                sqlite3_bind_int64(_updStmt, 4, _existingId)
                _ = sqlite3_step(_updStmt)
                sqlite3_finalize(_updStmt)
            }
        }
        else
        {
            var _insStmt: OpaquePointer?
            let _nextId = DatabaseManager.nextAvailableId(
                db: _db,
                table: "set_progress"
            ) ?? 1
            let _ins = "INSERT INTO set_progress (id, user_id, set_id, total_attempts, correct_attempts, avg_difficulty, updated_at) VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'));"
            if sqlite3_prepare_v2(_db, _ins, -1, &_insStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_insStmt, 1, sqlite3_int64(_nextId))
                sqlite3_bind_int64(_insStmt, 2, sqlite3_int64(_userId))
                sqlite3_bind_int64(_insStmt, 3, _setId)
                sqlite3_bind_int64(_insStmt, 4, _totalAttempts)
                sqlite3_bind_int64(_insStmt, 5, _correctAttempts)
                sqlite3_bind_double(_insStmt, 6, _avgDifficulty)
                _ = sqlite3_step(_insStmt)
                sqlite3_finalize(_insStmt)
            }
        }
    }

    // compares two iso-8601 timestamps and returns the lexicographically larger (more recent)
    private static func maxISO8601(_ a: String?, _ b: String?) -> String?
    {
        switch (a, b)
        {
        case (nil, nil): return nil
        case (let _x?, nil): return _x
        case (nil, let _y?): return _y
        case (let _x?, let _y?): return _x >= _y ? _x : _y
        }
    }

    // compares two iso-8601 timestamps and returns the lexicographically smaller (earlier)
    private static func minISO8601(_ a: String?, _ b: String?) -> String?
    {
        switch (a, b)
        {
        case (nil, nil): return nil
        case (let _x?, nil): return _x
        case (nil, let _y?): return _y
        case (let _x?, let _y?): return _x <= _y ? _x : _y
        }
    }

    // helper to fetch set id by file path
    private static func fetchSetId(
        forFilePath path: String,
        db: OpaquePointer?
    ) throws -> Int64?
    {
        var _stmt: OpaquePointer?
        let _sql = "SELECT id FROM flashcard_sets WHERE file_path=? LIMIT 1;"
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
        {
            let _message = String(cString: sqlite3_errmsg(db))
            throw NSError(
                domain: "SetPersistence",
                code: 2001,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Failed to prepare set id query: \(_message)"
                ]
            )
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }
        sqlite3_bind_text(
            _stmt,
            1,
            (path as NSString).utf8String,
            -1,
            unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        )
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            return sqlite3_column_int64(_stmt, 0)
        }
        return nil
    }
}
