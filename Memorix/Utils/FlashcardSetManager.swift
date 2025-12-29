// humanised

import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct FlashcardSetInfo: Identifiable, Hashable
{
    let id: Int
    let name: String
    let filePath: String
    let createdAt: Date
    let updatedAt: Date

    init(id: Int, name: String, filePath: String, createdAt: Date = Date(), updatedAt: Date = Date())
    {
        self.id = id
        self.name = name
        self.filePath = filePath
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

class FlashcardSetManager
{
    static let shared = FlashcardSetManager()
    private init() {}

    func getAllSets() -> [FlashcardSetInfo]
    {
        guard let _currentUsername = UserSession.currentUsername else
        {
            return []
        }

        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
            var _database: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_database) == SQLITE_OK else
            {
                return []
            }
            defer
            {
                sqlite3_close(_database)
            }

            var _userId: Int64 = 0
            var _sqlStatement: OpaquePointer?
            let _findUserQuery = "SELECT id FROM users WHERE username = ? LIMIT 1;"

            if sqlite3_prepare_v2(_database, _findUserQuery, -1, &_sqlStatement, nil) == SQLITE_OK
            {
                sqlite3_bind_text(_sqlStatement, 1, (_currentUsername as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(_sqlStatement) == SQLITE_ROW
                {
                    _userId = sqlite3_column_int64(_sqlStatement, 0)
                }
                sqlite3_finalize(_sqlStatement)
            }

            guard _userId != 0 else
            {
                return []
            }

            var _flashcardSets: [FlashcardSetInfo] = []
            let _getSetsQuery = "SELECT id, name, file_path, created_at, updated_at FROM flashcard_sets WHERE user_id = ? ORDER BY created_at DESC;"

            if sqlite3_prepare_v2(_database, _getSetsQuery, -1, &_sqlStatement, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_sqlStatement, 1, _userId)

                while sqlite3_step(_sqlStatement) == SQLITE_ROW
                {
                    let _setId = Int(sqlite3_column_int64(_sqlStatement, 0))
                    let _setName = String(cString: sqlite3_column_text(_sqlStatement, 1))
                    let _setFilePath = String(cString: sqlite3_column_text(_sqlStatement, 2))

                    var _creationDate = Date()
                    if let _dateText = sqlite3_column_text(_sqlStatement, 3)
                    {
                        let _dateString = String(cString: _dateText)
                        if let _parsedDate = ISO8601DateFormatter().date(from: _dateString)
                        {
                            _creationDate = _parsedDate
                        }
                    }

                    var _updateDate = Date()
                    if let _dateText = sqlite3_column_text(_sqlStatement, 4)
                    {
                        let _dateString = String(cString: _dateText)
                        if let _parsedDate = ISO8601DateFormatter().date(from: _dateString)
                        {
                            _updateDate = _parsedDate
                        }
                    }

                    let _setInfo = FlashcardSetInfo(
                        id: _setId,
                        name: _setName,
                        filePath: _setFilePath,
                        createdAt: _creationDate,
                        updatedAt: _updateDate
                    )
                    _flashcardSets.append(_setInfo)
                }
                sqlite3_finalize(_sqlStatement)
            }

            return _flashcardSets
        }
        catch
        {
            return []
        }
    }
}
