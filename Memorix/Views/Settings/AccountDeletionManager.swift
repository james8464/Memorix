// humanised

import Foundation
import SQLite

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
            guard let _database = try? Connection(_dbURL.path) else
            {
                onError("Failed to open database")
                return
            }
            
            _ = try? _database.run("PRAGMA foreign_keys = ON;")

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
        from db: Connection,
        username: String
    ) -> Int64?
    {
        if let row = (try? db.prepare("SELECT id FROM users WHERE username = ?", [username]))?.makeIterator().next()
        {
            if let id = row[0] as? Int64
            {
                return id
            }
            else if let id = row[0] as? Int
            {
                return Int64(id)
            }
        }
        
        return nil
    }
    
    private static func deleteUserData(
        from db: Connection,
        userId: Int64
    ) throws
    {
        // Ensure foreign key cascades are enforced, then start transaction
        try db.run("PRAGMA foreign_keys = ON;")
        
        do
        {
            try db.transaction {
                // Delete the user; ON DELETE CASCADE will remove all related rows across tables
                try db.run("DELETE FROM users WHERE id = ?", [userId])
            }
        }
        catch
        {
            throw error
        }
    }
    
    private static func getFlashcardSetIds(
        db: Connection,
        userId: Int64
    ) -> [Int64]
    {
        var _setIds: [Int64] = []
        
        if let stmt = try? db.prepare("SELECT id FROM flashcard_sets WHERE user_id = ?", [userId])
        {
            for row in stmt
            {
                if let id = row[0] as? Int64
                {
                    _setIds.append(id)
                }
                else if let id = row[0] as? Int
                {
                    _setIds.append(Int64(id))
                }
            }
        }
        
        return _setIds
    }
    
    private static func getSearchNodeIds(
        db: Connection,
        userId: Int64
    ) -> [Int64]
    {
        var _nodeIds: [Int64] = []
        
        if let stmt = try? db.prepare("SELECT id FROM search_nodes WHERE user_id = ?", [userId])
        {
            for row in stmt
            {
                if let id = row[0] as? Int64
                {
                    _nodeIds.append(id)
                }
                else if let id = row[0] as? Int
                {
                    _nodeIds.append(Int64(id))
                }
            }
        }
        
        return _nodeIds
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
