import Foundation
import SQLite3

// This constant is needed for SQLite operations in Swift
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct FlashcardSetInfo: Identifiable, Hashable {
    let id: Int
    let name: String
    let filePath: String
    let createdAt: Date
    let updatedAt: Date

    init(id: Int, name: String, filePath: String, createdAt: Date = Date(), updatedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.filePath = filePath
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

class FlashcardSetManager {
    static let shared = FlashcardSetManager()
    private init() {}

    func getAllSets() -> [FlashcardSetInfo] {
        guard let currentUsername = UserSession.currentUsername else { return [] }

        do {
            _ = try DatabaseManager.ensureDatabaseExists()
            var database: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &database) == SQLITE_OK else { return [] }
            defer { sqlite3_close(database) }

            var userId: Int64 = 0
            var sqlStatement: OpaquePointer?
            let findUserQuery = "SELECT id FROM users WHERE username = ? LIMIT 1;"

            if sqlite3_prepare_v2(database, findUserQuery, -1, &sqlStatement, nil) == SQLITE_OK {
                sqlite3_bind_text(sqlStatement, 1, (currentUsername as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(sqlStatement) == SQLITE_ROW {
                    userId = sqlite3_column_int64(sqlStatement, 0)
                }
                sqlite3_finalize(sqlStatement)
            }

            guard userId != 0 else { return [] }

            var flashcardSets = [FlashcardSetInfo]()
            let getSetsQuery = "SELECT id, name, file_path, created_at, updated_at FROM flashcard_sets WHERE user_id = ? ORDER BY created_at DESC;"

            if sqlite3_prepare_v2(database, getSetsQuery, -1, &sqlStatement, nil) == SQLITE_OK {
                sqlite3_bind_int64(sqlStatement, 1, userId)

                while sqlite3_step(sqlStatement) == SQLITE_ROW {
                    let setId = Int(sqlite3_column_int64(sqlStatement, 0))
                    let setName = String(cString: sqlite3_column_text(sqlStatement, 1))
                    let setFilePath = String(cString: sqlite3_column_text(sqlStatement, 2))

                    var creationDate = Date()
                    if let dateText = sqlite3_column_text(sqlStatement, 3) {
                        let dateString = String(cString: dateText)
                        if let parsedDate = ISO8601DateFormatter().date(from: dateString) {
                            creationDate = parsedDate
                        }
                    }

                    var updateDate = Date()
                    if let dateText = sqlite3_column_text(sqlStatement, 4) {
                        let dateString = String(cString: dateText)
                        if let parsedDate = ISO8601DateFormatter().date(from: dateString) {
                            updateDate = parsedDate
                        }
                    }

                    let setInfo = FlashcardSetInfo(
                        id: setId,
                        name: setName,
                        filePath: setFilePath,
                        createdAt: creationDate,
                        updatedAt: updateDate
                    )
                    flashcardSets.append(setInfo)
                }
                sqlite3_finalize(sqlStatement)
            }

            return flashcardSets
        } catch {
            return []
        }
    }
}
