import Foundation
import SQLite3

// Provide SQLITE_TRANSIENT for Swift SQLite3 bindings
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// MARK: - Account Deletion Manager

class AccountDeletionManager
{
    // MARK: - Public Methods
    
    static func deleteAccount(
        username: String,
        onSuccess: @escaping () -> Void,
        onError: @escaping (String) -> Void
    )
    {
        do
        {
            // Get user ID using centralized database operation
            guard let userData = DatabaseOperations.getUserByUsername(username)
            else
            {
                onError("User not found in database")
                return
            }
            
            let userId = Int64(userData.id)
            
            // Get database connection for complex deletion operations
            let _dbURL = try DatabaseManager.ensureDatabaseExists()
            var _db: OpaquePointer?
            
            guard sqlite3_open(_dbURL.path, &_db) == SQLITE_OK,
                  let _database = _db
            else
            {
                onError("Failed to open database")
                return
            }
            
            defer
            {
                sqlite3_close(_database)
            }
            
            // Delete all user data from database
            try deleteUserData(from: _database, userId: userId)
            
            // Delete user folder from file system
            try deleteUserFolder(username: username)
            
            // Use centralized database operation to delete the user
            _ = DatabaseOperations.deleteUser(userData.id)
            
            // Play success sound
            Sound.success()
            
            // Call success callback
            onSuccess()
        }
        catch
        {
            onError("Failed to delete account: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Private Methods
    
    private static func getUserId(
        from db: OpaquePointer,
        username: String
    ) -> Int64?
    {
        let _sql = "SELECT id FROM users WHERE username = ?"
        var _stmt: OpaquePointer?
        
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK
        else
        {
            return nil
        }
        
        defer
        {
            sqlite3_finalize(_stmt)
        }
        
        sqlite3_bind_text(_stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            return sqlite3_column_int64(_stmt, 0)
        }
        
        return nil
    }
    
    private static func deleteUserData(
        from db: OpaquePointer,
        userId: Int64
    ) throws
    {
        // Start transaction
        try executeSQL(db: db, sql: "BEGIN TRANSACTION")
        
        do
        {
            // Delete user flashcard progress
            try executeSQL(
                db: db,
                sql: "DELETE FROM flashcard_progress WHERE user_id = ?",
                parameters: [userId]
            )
            
            // Delete user set progress
            try executeSQL(
                db: db,
                sql: "DELETE FROM set_progress WHERE user_id = ?",
                parameters: [userId]
            )
            
            // Get all flashcard set IDs for this user
            let _setIds = getFlashcardSetIds(db: db, userId: userId)
            
            // Delete Memory Ladder data for this user
            // Delete ladder round items (references flashcards)
            try executeSQL(
                db: db,
                sql: "DELETE FROM ladder_round_items WHERE flashcard_id IN (SELECT id FROM flashcards WHERE set_id IN (SELECT id FROM flashcard_sets WHERE user_id = ?))",
                parameters: [userId]
            )
            
            // Delete ladder rounds (references sessions)
            try executeSQL(
                db: db,
                sql: "DELETE FROM ladder_rounds WHERE session_id IN (SELECT id FROM ladder_sessions WHERE user_id = ?)",
                parameters: [userId]
            )
            
            // Delete ladder sessions for this user
            try executeSQL(
                db: db,
                sql: "DELETE FROM ladder_sessions WHERE user_id = ?",
                parameters: [userId]
            )
            
            // Delete user theta for this user
            try executeSQL(
                db: db,
                sql: "DELETE FROM user_theta WHERE user_id = ?",
                parameters: [userId]
            )
            
            // Delete card difficulties for flashcards belonging to this user
            try executeSQL(
                db: db,
                sql: "DELETE FROM card_difficulty WHERE flashcard_id IN (SELECT id FROM flashcards WHERE set_id IN (SELECT id FROM flashcard_sets WHERE user_id = ?))",
                parameters: [userId]
            )
            
            // Delete flashcards for each set
            for _setId in _setIds
            {
                try executeSQL(
                    db: db,
                    sql: "DELETE FROM flashcards WHERE set_id = ?",
                    parameters: [_setId]
                )
            }
            
            // Delete flashcard sets
            try executeSQL(
                db: db,
                sql: "DELETE FROM flashcard_sets WHERE user_id = ?",
                parameters: [userId]
            )
            
            // Delete folders
            try executeSQL(
                db: db,
                sql: "DELETE FROM folders WHERE user_id = ?",
                parameters: [userId]
            )
            
            // Get all search node IDs for this user
            let _searchNodeIds = getSearchNodeIds(db: db, userId: userId)
            
            // Delete search edges that reference these nodes
            for _nodeId in _searchNodeIds
            {
                try executeSQL(
                    db: db,
                    sql: "DELETE FROM search_edges WHERE parent_id = ? OR child_id = ?",
                    parameters: [_nodeId, _nodeId]
                )
            }
            
            // Delete search nodes
            try executeSQL(
                db: db,
                sql: "DELETE FROM search_nodes WHERE user_id = ?",
                parameters: [userId]
            )
            
            // Finally delete the user
            try executeSQL(
                db: db,
                sql: "DELETE FROM users WHERE id = ?",
                parameters: [userId]
            )
            
            // Commit transaction
            try executeSQL(db: db, sql: "COMMIT")
        }
        catch
        {
            // Rollback on error
            try executeSQL(db: db, sql: "ROLLBACK")
            throw error
        }
    }
    
    private static func getFlashcardSetIds(
        db: OpaquePointer,
        userId: Int64
    ) -> [Int64]
    {
        let _sql = "SELECT id FROM flashcard_sets WHERE user_id = ?"
        var _stmt: OpaquePointer?
        var _setIds: [Int64] = []
        
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK
        else
        {
            return _setIds
        }
        
        defer
        {
            sqlite3_finalize(_stmt)
        }
        
        sqlite3_bind_int64(_stmt, 1, userId)
        
        while sqlite3_step(_stmt) == SQLITE_ROW
        {
            let _setId = sqlite3_column_int64(_stmt, 0)
            _setIds.append(_setId)
        }
        
        return _setIds
    }
    
    private static func getSearchNodeIds(
        db: OpaquePointer,
        userId: Int64
    ) -> [Int64]
    {
        let _sql = "SELECT id FROM search_nodes WHERE user_id = ?"
        var _stmt: OpaquePointer?
        var _nodeIds: [Int64] = []
        
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK
        else
        {
            return _nodeIds
        }
        
        defer
        {
            sqlite3_finalize(_stmt)
        }
        
        sqlite3_bind_int64(_stmt, 1, userId)
        
        while sqlite3_step(_stmt) == SQLITE_ROW
        {
            let _nodeId = sqlite3_column_int64(_stmt, 0)
            _nodeIds.append(_nodeId)
        }
        
        return _nodeIds
    }
    
    private static func executeSQL(
        db: OpaquePointer,
        sql: String,
        parameters: [Any] = []
    ) throws
    {
        var _stmt: OpaquePointer?
        
        guard sqlite3_prepare_v2(db, sql, -1, &_stmt, nil) == SQLITE_OK
        else
        {
            let _errorMsg = String(cString: sqlite3_errmsg(db))
            throw NSError(
                domain: "AccountDeletionManager",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Failed to prepare SQL: \(_errorMsg)"]
            )
        }
        
        defer
        {
            sqlite3_finalize(_stmt)
        }
        
        // Bind parameters
        for (index, parameter) in parameters.enumerated()
        {
            let _paramIndex = Int32(index + 1)
            
            if let _intValue = parameter as? Int64
            {
                sqlite3_bind_int64(_stmt, _paramIndex, _intValue)
            }
            else if let _stringValue = parameter as? String
            {
                sqlite3_bind_text(_stmt, _paramIndex, (_stringValue as NSString).utf8String, -1, SQLITE_TRANSIENT)
            }
        }
        
        guard sqlite3_step(_stmt) == SQLITE_DONE
        else
        {
            let _errorMsg = String(cString: sqlite3_errmsg(db))
            throw NSError(
                domain: "AccountDeletionManager",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Failed to execute SQL: \(_errorMsg)"]
            )
        }
    }
    
    private static func deleteUserFolder(username: String) throws
    {
        let _appDataURL = DatabaseManager.appDataURL
        let _userFolderURL = _appDataURL.appendingPathComponent(username)
        
        if FileOperations.fileExists(at: _userFolderURL)
        {
            try FileOperations.safeRemoveItem(at: _userFolderURL)
        }
    }
}
