// humanised

import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

class AccountDeletionManager
{
    static func deleteAccount(
        username: String,
        onSuccess: @escaping () -> Void,
        onError: @escaping (String) -> Void
    )
    {
        do
        {
            guard let userData = DatabaseOperations.getUserByUsername(username)
            else
            {
                onError("User not found in database")
                return
            }
            
            let userId = Int64(userData.id)
            
            let _dbURL = try DatabaseManager.ensureDatabaseExists()
            var _db: OpaquePointer?
            
            if sqlite3_open(_dbURL.path, &_db) != SQLITE_OK
            {
                onError("Failed to open database")
                return
            }
            guard let _database = _db else
            {
                onError("Failed to open database")
                return
            }
            
            defer
            {
                sqlite3_close(_database)
            }
            
            _ = sqlite3_exec(_database, "PRAGMA foreign_keys = ON;", nil, nil, nil)

            try deleteUserData(from: _database, userId: userId)
            
            try deleteUserFolder(username: username)
            
            Sound.success()
            
            onSuccess()
        }
        catch
        {
            onError("Failed to delete account: \(error.localizedDescription)")
        }
    }
    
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
        // Ensure foreign key cascades are enforced, then start transaction
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        try executeSQL(db: db, sql: "BEGIN TRANSACTION")
        
        do
        {
            // Delete the user; ON DELETE CASCADE will remove all related rows across tables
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
