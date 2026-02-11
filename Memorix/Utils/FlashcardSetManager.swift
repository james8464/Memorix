import Foundation
import SQLite


// represents information about a flashcard set
struct FlashcardSetInfo: Identifiable, Hashable //OBJECTIVE FS-2.1
{
    let id: Int
    let name: String
    let filePath: String
    let createdAt: Date
    let updatedAt: Date

    // creates a new flashcard set info instance
    init(id: Int, name: String, filePath: String, createdAt: Date = Date(), updatedAt: Date = Date())
    {
        self.id = id
        self.name = name
        self.filePath = filePath
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}


// manages flashcard set operations and data retrieval
class FlashcardSetManager
{
    static let shared = FlashcardSetManager()
    // constructor
    private init() {}

    // retrieves all flashcard sets for the current user
    func getAllSets() -> [FlashcardSetInfo]
    {
        guard let _currentUsername = UserSession.currentUsername
        else
        {
            return []
        }

        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()

            let _database: Connection = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            let _findUserQuery =
                """
                SELECT id
                FROM users
                WHERE username = ?
                LIMIT 1;
                """

            let _userStatement = try _database.prepare(_findUserQuery, _currentUsername)
            guard let _userRow = _userStatement.makeIterator().next()
            else
            {
                return []
            }
            guard let _userId = _userRow[0] as? Int64
            else
            {
                return []
            }
            if !(_userId != 0)
            {
                return []
            }

            var _flashcardSets: [FlashcardSetInfo] = []
            let _getSetsQuery: String =
                """
                SELECT id, name, file_path, created_at, updated_at
                FROM flashcard_sets
                WHERE user_id = ?
                ORDER BY created_at DESC;
                """

            let _formatter: ISO8601DateFormatter = ISO8601DateFormatter()

            for _row in try _database.prepare(_getSetsQuery, _userId)
            {
                let _setId: Int
                if let _v = _row[0] as? Int64
                {
                    _setId = Int(_v)
                }
                else if let _v = _row[0] as? Int
                {
                    _setId = _v
                }
                else
                {
                    continue
                }

                guard let _setName = _row[1] as? String
                else
                {
                    continue
                }
                guard let _setFilePath = _row[2] as? String
                else
                {
                    continue
                }

                var _creationDate: Date = Date()
                if let _dateString = _row[3] as? String, let _parsed = _formatter.date(from: _dateString)
                {
                    _creationDate = _parsed
                }

                var _updateDate: Date = Date()
                if let _dateString = _row[4] as? String, let _parsed = _formatter.date(from: _dateString)
                {
                    _updateDate = _parsed
                }

                let _setInfo = FlashcardSetInfo(id: _setId, name: _setName, filePath: _setFilePath, createdAt: _creationDate,
                    updatedAt: _updateDate)
                _flashcardSets.append(_setInfo)
            }

            return _flashcardSets
        }
        catch
        {
            return []
        }
    }
}
