
import Foundation
import SQLite

class AccountDeletionManager
{
    // deletes account
    static func deleteAccount(username: String, onSuccess: @escaping () -> Void, onError: @escaping (String) -> Void) //OBJECTIVE UA-4.1
    {
        do
        {
            guard let _userData = DatabaseOperations.getUserByUsername(username)
            else
            {
                onError("User not found in database")
                return
            }
            
            let _userId = Int64(_userData.id)
            
            let _dbURL = try DatabaseManager.checkIfDatabaseExists()
            guard let _database = try? Connection(_dbURL.path) else
            {
                onError("Failed to open database")
                return
            }
            
            _ = try? _database.run("PRAGMA foreign_keys = ON;")

            try deleteUserData(from: _database, userId: _userId) //OBJECTIVE UA-4.3
            
            try deleteUserFolder(username: username) //OBJECTIVE UA-4.4
            
            Sound.success()
            
            onSuccess()
        }
        catch
        {
            onError("Failed to delete account: \(error.localizedDescription)")
        }
    }
    
    // gets user id
    private static func getUserId(from _database: Connection, username: String) -> Int64?
    {
        let _sqlSelectUserId =
            """
            SELECT id
            FROM users
            WHERE username = ?;
            """

        if let _row = (try? _database.prepare(_sqlSelectUserId, [username]))?.makeIterator().next()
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
    
    // deletes user data
    private static func deleteUserData(from _database: Connection, userId: Int64) throws
    {
        // ensure foreign key cascades are enforced, then start transaction
        try _database.run("PRAGMA foreign_keys = ON;")

        let _sqlDeleteUser =
            """
            DELETE FROM users
            WHERE id = ?;
            """
        
        do
        {
            try _database.transaction {
                // delete the user; ON DELETE CASCADE will remove all related rows across tables
                try _database.run(_sqlDeleteUser, [userId])
            }
        }
        catch
        {
            throw error
        }
    }
    
    // gets flashcard set ids
    private static func getFlashcardSetIds(database _database: Connection, userId: Int64) -> [Int64]
    {
        var _setIds: [Int64] = []

        let _sqlSelectSetIds =
            """
            SELECT id
            FROM flashcard_sets
            WHERE user_id = ?;
            """
        
        if let _statement = try? _database.prepare(_sqlSelectSetIds, [userId])
        {
            for _row in _statement
            {
                if let _id = _row[0] as? Int64
                {
                    _setIds.append(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _setIds.append(Int64(_id))
                }
            }
        }
        
        return _setIds
    }
    
    // gets search node ids
    private static func getSearchNodeIds(database _database: Connection, userId: Int64) -> [Int64]
    {
        var _nodeIds: [Int64] = []

        let _sqlSelectNodeIds =
            """
            SELECT id
            FROM search_nodes
            WHERE user_id = ?;
            """
        
        if let _statement = try? _database.prepare(_sqlSelectNodeIds, [userId])
        {
            for _row in _statement
            {
                if let _id = _row[0] as? Int64
                {
                    _nodeIds.append(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _nodeIds.append(Int64(_id))
                }
            }
        }
        
        return _nodeIds
    }
    
    
    // deletes user folder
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
