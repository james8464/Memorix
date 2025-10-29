import Foundation
import SQLite3

// provide SQLITE_TRANSIENT for Swift SQLite3 bindings
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Represents a flashcard set for analytics filtering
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

/// Helper for managing flashcard sets in analytics
class FlashcardSetManager {
    static let shared = FlashcardSetManager()
    private init() {}
    
    /// Get all flashcard sets for the current user
    func getAllSets() -> [FlashcardSetInfo] {
        guard let username = UserSession.currentUsername else { return [] }
        
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
                return []
            }
            defer { sqlite3_close(db) }
            
            // Get user ID
            var userId: Int64 = 0
            var stmt: OpaquePointer?
            let userSQL = "SELECT id FROM users WHERE username = ? LIMIT 1;"
            if sqlite3_prepare_v2(db, userSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(stmt) == SQLITE_ROW {
                    userId = sqlite3_column_int64(stmt, 0)
                }
                sqlite3_finalize(stmt)
            }
            
            guard userId != 0 else { return [] }
            
            // Get all sets for user
            var sets: [FlashcardSetInfo] = []
            let setsSQL = "SELECT id, name, file_path, created_at, updated_at FROM flashcard_sets WHERE user_id = ? ORDER BY created_at DESC;"
            
            if sqlite3_prepare_v2(db, setsSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, userId)
                
                while sqlite3_step(stmt) == SQLITE_ROW {
                    let id = Int(sqlite3_column_int64(stmt, 0))
                    let name = String(cString: sqlite3_column_text(stmt, 1))
                    let filePath = String(cString: sqlite3_column_text(stmt, 2))
                    
                    var createdAt = Date()
                    if let createdStr = sqlite3_column_text(stmt, 3) {
                        let createdString = String(cString: createdStr)
                        if let date = ISO8601DateFormatter().date(from: createdString) {
                            createdAt = date
                        }
                    }
                    
                    var updatedAt = Date()
                    if let updatedStr = sqlite3_column_text(stmt, 4) {
                        let updatedString = String(cString: updatedStr)
                        if let date = ISO8601DateFormatter().date(from: updatedString) {
                            updatedAt = date
                        }
                    }
                    
                    sets.append(FlashcardSetInfo(
                        id: id,
                        name: name,
                        filePath: filePath,
                        createdAt: createdAt,
                        updatedAt: updatedAt
                    ))
                }
                sqlite3_finalize(stmt)
            }
            
            return sets
        } catch {
            return []
        }
    }
}
