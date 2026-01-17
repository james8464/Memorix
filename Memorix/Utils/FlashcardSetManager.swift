// humanised

import Foundation
import SQLite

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

            let db = try Connection(DatabaseManager.databaseURL.path)
            try db.run("PRAGMA foreign_keys = ON;")

            // 1) Find the current user's id
            let _findUserQuery = "SELECT id FROM users WHERE username = ? LIMIT 1;"
            let _userStmt = try db.prepare(_findUserQuery, _currentUsername)
            guard let _userRow = _userStmt.makeIterator().next() else
            {
                return []
            }
            guard let _userId = _userRow[0] as? Int64, _userId != 0 else
            {
                return []
            }

            // 2) Fetch the user's sets
            var _flashcardSets: [FlashcardSetInfo] = []
            let _getSetsQuery = "SELECT id, name, file_path, created_at, updated_at FROM flashcard_sets WHERE user_id = ? ORDER BY created_at DESC;"

            let _formatter = ISO8601DateFormatter()

            for _row in try db.prepare(_getSetsQuery, _userId)
            {
                let _setId: Int
                if let v = _row[0] as? Int64 { _setId = Int(v) }
                else if let v = _row[0] as? Int { _setId = v }
                else { continue }

                guard let _setName = _row[1] as? String else { continue }
                guard let _setFilePath = _row[2] as? String else { continue }

                var _creationDate = Date()
                if let _dateString = _row[3] as? String, let _parsed = _formatter.date(from: _dateString)
                {
                    _creationDate = _parsed
                }

                var _updateDate = Date()
                if let _dateString = _row[4] as? String, let _parsed = _formatter.date(from: _dateString)
                {
                    _updateDate = _parsed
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

            return _flashcardSets
        }
        catch
        {
            return []
        }
    }
}
