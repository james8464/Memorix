import Foundation
import SQLite


// functions for set persistence
struct SetPersistence //OBJECTIVE FS-5.3
{
    // copy file with overwrite
    static func copyFile(from src: URL, to dst: URL) throws
    {
        let _fileManager: FileManager = FileManager.default

        if _fileManager.fileExists(atPath: dst.path)
        {
            try _fileManager.removeItem(at: dst)
        }

        try _fileManager.copyItem(at: src, to: dst)
    }

    // processes overwrite file
    static func overwriteFile(at dst: URL, withContentsOf src: URL) throws
    {
        try copyFile(from: src, to: dst)
    }

    // find available filename for set
    static func nextAvailableSetURL(in parent: URL, base: String, ext: String) -> (URL, String)
    {
        let _fileManager: FileManager = FileManager.default
        var _optionalBase: String = base
        var _optionalUrl: URL = parent.appendingPathComponent(_optionalBase).appendingPathExtension(ext)
        var _counter: Int = 2

        while _fileManager.fileExists(atPath: _optionalUrl.path)
        {
            _optionalBase = "\(base) \(_counter)"
            _optionalUrl = parent.appendingPathComponent(_optionalBase).appendingPathExtension(ext)
            _counter += 1
        }

        return (_optionalUrl, _optionalBase)
    }

    // compute path components of a url relative to a root url safely
    static func relativeComponents(of url: URL, under root: URL) -> [String]
    {
        let _urlComponents: [String] = url.standardizedFileURL.pathComponents
        let _rootComponents: [String] = root.standardizedFileURL.pathComponents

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
    static func databaseInsertSetRecord(fileURL: URL, setName: String, username: String)
    {
        // ensure database is ready
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return
        }
        // connect to database
        let _optionalDatabase = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        if _optionalDatabase == nil
        {
            return
        }
        guard let _database = _optionalDatabase
        else
        {
            return
        }

        // get user id from username
        guard let _userId = databaseUserId(for: username, database: _database)
        else
        {
            return
        }

        // find parent folder hierarchy
        let _parentFolderUrl: URL = fileURL.deletingLastPathComponent()
        let _userRoot: URL = DatabaseManager.userFolderURL(username: username)
        let _pathComponents: [String] = relativeComponents(of: _parentFolderUrl, under: _userRoot)

        // create folder hierarchy in database
        var _parentId: Int? = nil
        for _folderName in _pathComponents where !_folderName.isEmpty
        {
            _parentId = databaseFindOrCreateFolder(userId: _userId, parentId: _parentId, name: _folderName, database: _database)
        }

        // get next available set id
        let _nextSetIdOption = DatabaseManager.nextAvailableId(database: _database, table: "flashcard_sets")
        let _nextSetId: Int64
        if let _value = _nextSetIdOption
        {
            _nextSetId = _value
        }
        else
        {
            _nextSetId = 1
        }

        // insert set record
        let _insertSql: String = //OBJECTIVE FS-1.5, FS-5.4
            """
            INSERT OR IGNORE INTO flashcard_sets (id, user_id, folder_id, name, file_path)
            VALUES (?,?,?,?,?);
            """

        do
        {
            try _database.run(_insertSql, _nextSetId, _userId, _parentId, setName, fileURL.path)

            // check for first set achievement
            if _database.changes > 0
            {
                // check if this is user's first set
                let _checkSql: String =
                    """
                    SELECT COUNT(1)
                    FROM flashcard_sets
                    WHERE user_id=?;
                    """

                var _isFirstSet: Bool = false

                let _checkStatement: Statement?  = {
                    do {
                        return Optional(try _database.prepare(_checkSql, _userId))
                    }
                    catch {
                        return nil
                    }
                }()
                if let _row = _checkStatement?.makeIterator().next()
                {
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
                    if let _key = checkFirstSetCreatedDirect(database: _database, userId: Int(_userId))
                    {
                        AchievementsService.shared.unlockAchievements(database: _database, userId: Int(_userId), keys: [_key])
                    }
                }
            }
        }
        catch
        {
            _ = error
        }

        let _updateSql: String =
            """
            UPDATE flashcard_sets
            SET name=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
            WHERE file_path=?;
            """

        do {
            _ = try _database.run(_updateSql, setName, fileURL.path)
        }
        catch {
            _ = error
        }
    }


    // update a set record's file path and name
    static func databaseUpdateSetPath(oldPath: String, newPath: String, newName: String)
    {
        // make sure database exists
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return
        }
        let _optionalDatabase2 = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        if _optionalDatabase2 == nil
        {
            return
        }
        guard let _database = _optionalDatabase2
        else
        {
            return
        }

        let _sql: String =
            """
            UPDATE flashcard_sets
            SET name=?, file_path=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
            WHERE file_path=?;
            """

        do {
            _ = try _database.run(_sql, newName, newPath, oldPath)
        }
        catch {
            _ = error
        }
    }

    // get the user id for a username
    static func databaseUserId(for username: String, database: Connection?) -> Int?
    {
        guard let _database = database
        else
        {
            return nil
        }

        let _sql: String =
            """
            SELECT id
            FROM users
            WHERE username=?
            LIMIT 1;
            """

        let _statement = {
            do {
                return Optional(try _database.prepare(_sql, username))
            }
            catch {
                return nil
            }
        }()
        if let _row = _statement?.makeIterator().next()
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


    // find an existing folder id or create one and return its id
    static func databaseFindOrCreateFolder(userId: Int, parentId: Int?, name: String, database: Connection?) -> Int?
    {
        guard let _database = database
        else
        {
            return nil
        }

        var _selectSql = ""
        if parentId == nil
        {
            _selectSql =
                """
                SELECT id
                FROM folders
                WHERE user_id=? AND parent_id IS NULL AND name=?
                LIMIT 1;
                """

        }
        else
        {
            _selectSql =
                """
                SELECT id
                FROM folders
                WHERE user_id=? AND parent_id=? AND name=?
                LIMIT 1;
                """

        }

        var _foundId: Int? = nil
        if parentId == nil
        {
            let _statement = {
                do {
                    return Optional(try _database.prepare(_selectSql, userId, name))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _statement?.makeIterator().next()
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
            let _statement = {
                do {
                    return Optional(try _database.prepare(_selectSql, userId, parentId!, name))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _statement?.makeIterator().next()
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


        if _foundId != nil
        {
            return _foundId
        }

        let _nextFolderIdOption = DatabaseManager.nextAvailableId(database: _database, table: "folders")
        let _nextFolderId: Int64
        if let _value = _nextFolderIdOption
        {
            _nextFolderId = _value
        }
        else
        {
            _nextFolderId = 1
        }

        var _insertSql = ""
        if parentId == nil
        {
            _insertSql =
                """
                INSERT INTO folders (id, user_id, name, parent_id)
                VALUES (?,?,?,NULL);
                """

        }
        else
        {
            _insertSql =
                """
                INSERT INTO folders (id, user_id, name, parent_id)
                VALUES (?,?,?,?);
                """

        }

        do
        {
            if parentId == nil
            {
                try _database.run(_insertSql, _nextFolderId, userId, name)
            }
            else
            {
                try _database.run(_insertSql, _nextFolderId, userId, name, parentId!)
            }
            return Int(_nextFolderId)
        }
        catch
        {
            return nil
        }
    }

    // strip markdown/html-like formatting to plain text
    static func stripMarkup(_ s: String) -> String
    {
        var _output: String = s

        // decode HTML entities
        _output = _output.replacingOccurrences(of: "&lt;", with: "<")
        _output = _output.replacingOccurrences(of: "&gt;", with: ">")

        // remove markdown formatting
        _output = _output.replacingOccurrences(of: "**", with: "")
        _output = _output.replacingOccurrences(of: "*", with: "")
        _output = _output.replacingOccurrences(of: "~~", with: "")

        // remove simple HTML tags
        let _simpleTags = ["<u>", "</u>", "</mark>", "</sub>", "</sup>", "</span>"]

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

    // sync flashcards table with json file
    static func syncFlashcardsForSet(fileURL: URL, username: String)
    {
        // ensure database exists
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return
        }
        let _optionalDatabase5 = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        if _optionalDatabase5 == nil
        {
            return
        }
        guard let _database = _optionalDatabase5
        else
        {
            return
        }

        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        // read and parse the JSON file
        var _data: Data
        do {
            _data = try Data(contentsOf: fileURL)
        }
        catch {
            return
        }
        // parse json data
        var _jsonObject: Any
        do {
            _jsonObject = try JSONSerialization.jsonObject(with: _data, options: [])
        }
        catch {
            return
        }
        // validate json structure
        guard let _dictionary = _jsonObject as? [String: Any]
        else
        {
            return
        }

        // resolve set name from json (fallback to filename)
        let _jsonSetName = (_dictionary["name"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let _fallbackSetName = fileURL.deletingPathExtension().lastPathComponent
        let _resolvedSetName: String
        if let _jsonSetName = _jsonSetName, !_jsonSetName.isEmpty
        {
            _resolvedSetName = _jsonSetName
        }
        else
        {
            _resolvedSetName = _fallbackSetName
        }

        // extract cards in a tolerant way
        let _cardsAny: [Any]
        if let _value = _dictionary["cards"] as? [Any]
        {
            _cardsAny = _value
        }
        else
        {
            _cardsAny = []
        }
        if _cardsAny.isEmpty
        {
            return
        }

        // extract term-definition pairs from the JSON
        var _newPairs: [(String, String)] = []

        for _cardAny in _cardsAny
        {
            guard let _card = _cardAny as? [String: Any]
            else
            {
                continue
            }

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

        if _newPairs.isEmpty
        {
            return
        }

        // get (or create) the set ID from the file path
        var _setId: Int64 = 0
        do
        {
            let _fetchedSetId = try fetchSetId(forFilePath: fileURL.path, database: _database)
            if let _value = _fetchedSetId
            {
                _setId = _value
            }
            else
            {
                _setId = 0
            }
        }
        catch
        {
            _setId = 0
        }
        if _setId == 0
        {
            databaseInsertSetRecord(fileURL: fileURL, setName: _resolvedSetName, username: username)
            do
            {
                let _fetchedSetId = try fetchSetId(forFilePath: fileURL.path, database: _database)
                if let _value = _fetchedSetId
                {
                    _setId = _value
                }
                else
                {
                    _setId = 0
                }
            }
            catch
            {
                _setId = 0
            }
        }

        if _setId == 0
        {
            return
        }

        var _existingMap: [String: [Int64]] = [:]

        let _sql: String =
            """
            SELECT id, term, definition
            FROM flashcards
            WHERE set_id=?;
            """

        if let _statement = try? _database.prepare(_sql, _setId)
        {
            for _row in _statement
            {
                var _flashcardId: Int64 = 0
                if let _id = _row[0] as? Int64
                {
                    _flashcardId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _flashcardId = Int64(_id)
                }

                let _term: String
                if let _value = _row[1] as? String
                {
                    _term = _value
                }
                else
                {
                    _term = ""
                }

                let _definition: String
                if let _value = _row[2] as? String
                {
                    _definition = _value
                }
                else
                {
                    _definition = ""
                }

                let _key = _term + "\u{1F}" + _definition

                if _existingMap[_key] == nil
                {
                    _existingMap[_key] = []
                }
                _existingMap[_key]!.append(_flashcardId)
            }
        }

        // start the database transaction
        do {
            _ = try _database.run("BEGIN IMMEDIATE;")
        }
        catch {
            _ = error
        }
        var _inserted: Int = 0
        var _kept: Int = 0
        var _deleted: Int = 0

        let _insertSql: String =
            """
            INSERT INTO flashcards (id, set_id, term, definition)
            VALUES (?,?,?,?);
            """

        // process each new flashcard pair
        for _pair in _newPairs
        {
            let _term: String = _pair.0
            let _definition: String = _pair.1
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
                let _nextFlashcardIdOption = DatabaseManager.nextAvailableId(database: _database, table: "flashcards")
                let _nextFlashcardId: Int64
                if let _value = _nextFlashcardIdOption
                {
                    _nextFlashcardId = _value
                }
                else
                {
                    _nextFlashcardId = 1
                }

                do
                {
                    try _database.run(_insertSql, _nextFlashcardId, _setId, _term, _definition)
                    _inserted += 1
                }
                catch
                {
                    // insert failed, continue
                }
            }
        }

        let _deleteSql: String =
            """
            DELETE FROM flashcards
            WHERE id=?;
            """

        // delete any remaining flashcards that weren't matched
        for _mapEntry in _existingMap
        {
            let _remainingIds = _mapEntry.value
            for _flashcardId in _remainingIds
            {
                do {
                    _ = try _database.run(_deleteSql, _flashcardId)
                }
                catch {
                    _ = error
                }
                _deleted += 1
            }
        }

        // commit the transaction
        do {
            _ = try _database.run("COMMIT;")
        }
        catch {
            _ = error
        }
    }


    // migrate user progress from source sets into a target set and clean up
    static func migrateProgressToTarget(targetURL: URL, sourceURLs: [URL], username: String)
    {
        // make sure database exists
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return
        }
        let _optionalDatabase6 = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        if _optionalDatabase6 == nil
        {
            return
        }
        guard let _database = _optionalDatabase6
        else
        {
            return
        }

        do {
            _ = try _database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
        // get user ID
        guard let _userId = databaseUserId(for: username, database: _database)
        else
        {
            return
        }

        // get target set ID
        var _targetSetIdOpt: Int64? = nil
        do {
            _targetSetIdOpt = try fetchSetId(forFilePath: targetURL.path, database: _database)
        }
        catch {
            // if fetch fails, just continue
        }
        guard let _targetSetId = _targetSetIdOpt
        else
        {
            return
        }
        if !(_targetSetId != 0)
        {
            return
        }

        // build map of flashcards in target set
        var _targetMap: [String: Int64] = [:]

        let _sql: String =
            """
            SELECT id, term, definition
            FROM flashcards
            WHERE set_id=?;
            """

        if let _statement = try? _database.prepare(_sql, _targetSetId)
        {
            for _row in _statement
            {
                var _flashcardId: Int64 = 0
                if let _id = _row[0] as? Int64
                {
                    _flashcardId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _flashcardId = Int64(_id)
                }

                let _term: String
                if let _value = _row[1] as? String
                {
                    _term = _value
                }
                else
                {
                    _term = ""
                }

                let _definition: String
                if let _value = _row[2] as? String
                {
                    _definition = _value
                }
                else
                {
                    _definition = ""
                }

                let _key = _term + "\u{1F}" + _definition
                _targetMap[_key] = _flashcardId
            }
        }

        // start transaction for progress migration
        do {
            _ = try _database.run("BEGIN IMMEDIATE;")
        }
        catch {
            _ = error
        }
        // process each source set
        for _sourceUrl in sourceURLs
        {
            var _sourceIdOpt: Int64? = nil
            do {
                _sourceIdOpt = try fetchSetId(forFilePath: _sourceUrl.path, database: _database)
            }
            catch {
                // if fetch fails, just continue
            }
            guard let _sourceSetId = _sourceIdOpt
            else
            {
                continue
            }
            if !(_sourceSetId != 0)
            {
                continue
            }

            let _fcSql: String =
                """
                SELECT id, term, definition
                FROM flashcards
                WHERE set_id=?;
                """

            if let _fcStatement = try? _database.prepare(_fcSql, _sourceSetId)
            {
                for _row in _fcStatement
                {
                    var _sourceFlashId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _sourceFlashId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sourceFlashId = Int64(_id)
                    }

                    let _term: String
                    if let _value = _row[1] as? String
                    {
                        _term = _value
                    }
                    else
                    {
                        _term = ""
                    }

                    let _definition: String
                    if let _value = _row[2] as? String
                    {
                        _definition = _value
                    }
                    else
                    {
                        _definition = ""
                    }
                    let _key = _term + "\u{1F}" + _definition
                    guard let _targetFlashId = _targetMap[_key]
                    else
                    {
                        continue
                    }

                    var _sourceProgress: (id: Int64, total: Int64, correct: Int64, streak: Int64, last: String?, next: String?)? = nil
                    var _targetProgress: (id: Int64, total: Int64, correct: Int64, streak: Int64, last: String?, next: String?)? = nil

                    let _selectProgressSql: String =
                        """
                        SELECT id, total_attempts, correct_attempts, streak, last_reviewed_at, next_due_at
                        FROM flashcard_progress
                        WHERE user_id=? AND flashcard_id=?
                        LIMIT 1;
                        """

                    let _sourceProgressStatement = {
                        do {
                            return Optional(try _database.prepare(_selectProgressSql, _userId, _sourceFlashId))
                        }
                        catch {
                            return nil
                        }
                    }()
                    if let _row = _sourceProgressStatement?.makeIterator().next()
                    {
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

                    let _targetProgressStatement = {
                        do {
                            return Optional(try _database.prepare(_selectProgressSql, _userId, _targetFlashId))
                        }
                        catch {
                            return nil
                        }
                    }()
                    if let _row = _targetProgressStatement?.makeIterator().next()
                    {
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

                    guard let _sourceData = _sourceProgress
                    else
                    {
                        continue
                    }
                    if let _targetData = _targetProgress
                    {
                        let _newTotal = _targetData.total + _sourceData.total
                        let _newCorrect = _targetData.correct + _sourceData.correct
                        let _newStreak = max(_targetData.streak, _sourceData.streak)
                        let _newLastReviewed: String? = maxISO8601(_targetData.last, _sourceData.last)
                        let _newNextDue: String? = minISO8601(_targetData.next, _sourceData.next)

                        let _updateSql: String =
                            """
                            UPDATE flashcard_progress
                            SET total_attempts=?, correct_attempts=?, streak=?, last_reviewed_at=?, next_due_at=?
                            WHERE id=?;
                            """

                        let _updateArgs: [SQLite.Binding?] = [_newTotal, _newCorrect, _newStreak, _newLastReviewed, _newNextDue, _targetData.id]
                        do {
                            _ = try _database.run(_updateSql, _updateArgs)
                        }
                        catch {
                            _ = error
                        }
                        do {
                            _ = try _database.run("DELETE FROM flashcard_progress WHERE id=?;", _sourceData.id)
                        }
                        catch {
                            _ = error
                        }
                    }
                    else
                    {
                        let _insertSql: String =
                            """
                            INSERT INTO flashcard_progress (id, user_id, flashcard_id, total_attempts, correct_attempts, streak, last_reviewed_at, next_due_at)
                            VALUES (?,?,?,?,?,?,?,?);
                            """

                        let _nextIdOption = DatabaseManager.nextAvailableId(database: _database, table: "flashcard_progress")
                        let _nextId: Int64
                        if let _value = _nextIdOption
                        {
                            _nextId = _value
                        }
                        else
                        {
                            _nextId = 1
                        }
                        let _insertArgs: [SQLite.Binding?] = [_nextId, _userId, _targetFlashId, _sourceData.total, _sourceData.correct, _sourceData.streak, _sourceData.last, _sourceData.next]
                        do {
                            _ = try _database.run(_insertSql, _insertArgs)
                        }
                        catch {
                            _ = error
                        }
                        do {
                            _ = try _database.run("DELETE FROM flashcard_progress WHERE id=?;", _sourceData.id)
                        }
                        catch {
                            _ = error
                        }
                    }
                }
            }


            let _deleteSetProgressSql: String =
                """
                DELETE FROM set_progress
                WHERE set_id=?;
                """

            do {
                _ = try _database.run(_deleteSetProgressSql, _sourceSetId)
            }
            catch {
                _ = error
            }
            let _deleteFlashcardsSql: String =
                """
                DELETE FROM flashcards
                WHERE set_id=?;
                """

            do {
                _ = try _database.run(_deleteFlashcardsSql, _sourceSetId)
            }
            catch {
                _ = error
            }
        }

        // commit the transaction
        do {
            _ = try _database.run("COMMIT;")
        }
        catch {
            _ = error
        }
        var _totalAttempts: Int64 = 0
        var _correctAttempts: Int64 = 0

        // get all flashcard IDs for this set
        var _flashcardIds: [Int64] = []
        let _getFlashcardIdsSQL: String =
            """
            SELECT id
            FROM flashcards
            WHERE set_id=?;
            """

        if let _statement = try? _database.prepare(_getFlashcardIdsSQL, _targetSetId)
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

        for _flashcardId in _flashcardIds
        {
            let _getProgressSQL: String =
                """
                SELECT total_attempts, correct_attempts
                FROM flashcard_progress
                WHERE user_id=? AND flashcard_id=?
                LIMIT 1;
                """

            let _progressStatement = {
                do {
                    return Optional(try _database.prepare(_getProgressSQL, _userId, _flashcardId))
                }
                catch {
                    return nil
                }
            }()
            if let _row = _progressStatement?.makeIterator().next()
            {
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
        let _averageDifficulty: Double
        if _totalAttempts > 0
        {
            _averageDifficulty = Double(_correctAttempts) / Double(_totalAttempts)
        }
        else
        {
            _averageDifficulty = 0.0
        }

        var _existingId: Int64 = 0
        let _checkSql: String =
            """
            SELECT id
            FROM set_progress
            WHERE user_id=? AND set_id=?
            LIMIT 1;
            """

        let _checkStatement = {
            do {
                return Optional(try _database.prepare(_checkSql, _userId, _targetSetId))
            }
            catch {
                return nil
            }
        }()
        if let _row = _checkStatement?.makeIterator().next()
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
            let _updateSql: String =
                """
                UPDATE set_progress
                SET total_attempts=?, correct_attempts=?, avg_difficulty=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
                WHERE id=?;
                """

            do {
                _ = try _database.run(_updateSql, _totalAttempts, _correctAttempts, _averageDifficulty, _existingId)
            }
            catch {
                _ = error
            }
        }
        else
        {
            let _nextIdOption = DatabaseManager.nextAvailableId(database: _database, table: "set_progress")
            let _nextId: Int64
            if let _value = _nextIdOption
            {
                _nextId = _value
            }
            else
            {
                _nextId = 1
            }
            let _insertSql: String =
                """
                INSERT INTO set_progress (id, user_id, set_id, total_attempts, correct_attempts, avg_difficulty, updated_at)
                VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'));
                """

            do {
                _ = try _database.run(_insertSql, _nextId, _userId, _targetSetId, _totalAttempts, _correctAttempts, _averageDifficulty)
            }
            catch {
                _ = error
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

    // fetch set id by file path
    private static func fetchSetId(forFilePath path: String, database: Connection?) throws -> Int64?
    {
        guard let _database = database
        else
        {
            throw NSError(domain: "SetPersistence", code: 2001, userInfo: [NSLocalizedDescriptionKey: "Database connection is nil"])
        }

        let _sql: String =
            """
            SELECT id
            FROM flashcard_sets
            WHERE file_path=?
            LIMIT 1;
            """

        do
        {
            let _statement = try _database.prepare(_sql, path)
            if let _row = _statement.makeIterator().next()
            {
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
            let _error = NSError(domain: "SetPersistence", code: 2001, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare set id query: \(error.localizedDescription)"])
            throw _error
        }
    }
}
