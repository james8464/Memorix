import Foundation
import SQLite3

// provide SQLITE_TRANSIENT for Swift SQLite3 bindings
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public class DatabaseOperations {
    
    // MARK: - Centralized Database Operations
    
    // Create a new user account
    public static func createUser(username: String, passwordHash: String) -> Bool {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return false
        }
        
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            return false
        }
        
        defer { sqlite3_close(db) }
        
        let query = "INSERT INTO users (username, password) VALUES (?, ?)"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, username, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 2, passwordHash, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(statement) == SQLITE_DONE {
                sqlite3_finalize(statement)
                return true
            }
        }
        
        sqlite3_finalize(statement)
        return false
    }
    
    // Get user by username
    public static func getUserByUsername(_ username: String) -> (id: Int, passwordHash: String)? {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return nil
        }
        
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            return nil
        }
        
        defer { sqlite3_close(db) }
        
        let query = "SELECT id, password FROM users WHERE username = ?"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, username, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(statement) == SQLITE_ROW {
                let id = Int(sqlite3_column_int(statement, 0))
                let passwordHash = String(cString: sqlite3_column_text(statement, 1))
                sqlite3_finalize(statement)
                return (id: id, passwordHash: passwordHash)
            }
        }
        
        sqlite3_finalize(statement)
        return nil
    }
    
    // Delete user
    public static func deleteUser(_ userId: Int) -> Bool {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return false
        }
        
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            return false
        }
        
        defer { sqlite3_close(db) }
        
        let query = "DELETE FROM users WHERE id = ?"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_int(statement, 1, Int32(userId))
            
            if sqlite3_step(statement) == SQLITE_DONE {
                sqlite3_finalize(statement)
                return true
            }
        }
        
        sqlite3_finalize(statement)
        return false
    }
    
    // Create flashcard set
    public static func createFlashcardSet(name: String, userId: Int, filePath: String) -> Bool {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return false
        }
        
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            return false
        }
        
        defer { sqlite3_close(db) }
        
        let query = "INSERT INTO flashcard_sets (name, user_id, file_path) VALUES (?, ?, ?)"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, name, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(statement, 2, Int32(userId))
            sqlite3_bind_text(statement, 3, filePath, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(statement) == SQLITE_DONE {
                sqlite3_finalize(statement)
                return true
            }
        }
        
        sqlite3_finalize(statement)
        return false
    }
    
    // Get flashcard sets for user
    public static func getFlashcardSets(for userId: Int) -> [(id: Int, name: String, filePath: String)] {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return []
        }
        
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            return []
        }
        
        defer { sqlite3_close(db) }
        
        let query = "SELECT id, name, file_path FROM flashcard_sets WHERE user_id = ?"
        var statement: OpaquePointer?
        var sets: [(id: Int, name: String, filePath: String)] = []
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_int(statement, 1, Int32(userId))
            
            while sqlite3_step(statement) == SQLITE_ROW {
                let id = Int(sqlite3_column_int(statement, 0))
                let name = String(cString: sqlite3_column_text(statement, 1))
                let filePath = String(cString: sqlite3_column_text(statement, 2))
                sets.append((id: id, name: name, filePath: filePath))
            }
        }
        
        sqlite3_finalize(statement)
        return sets
    }
    
    // Delete flashcard set
    public static func deleteFlashcardSet(_ setId: Int) -> Bool {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return false
        }
        
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            return false
        }
        
        defer { sqlite3_close(db) }
        
        let query = "DELETE FROM flashcard_sets WHERE id = ?"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_int(statement, 1, Int32(setId))
            
            if sqlite3_step(statement) == SQLITE_DONE {
                sqlite3_finalize(statement)
                return true
            }
        }
        
        sqlite3_finalize(statement)
        return false
    }
}
