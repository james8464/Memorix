import Foundation
import SQLite

class DeleteAccount
{
    // deletes all data associated with a user account
    static func deleteAccount(
        username: String,
        onSuccess: @escaping () -> Void,
        onError: @escaping (String) -> Void
    )
    {
        do
        {
            // retrieves user information for validation
            guard let _userData = DatabaseOperations.getUserByUsername(username) else
            {
                onError("User not found in database")
                return
            }
            
            // extracts the unique identifier for the user
            let _userId: Int64 = Int64(_userData.id)
            // resolves the database file location
            let _dbURL: URL = try DatabaseManager.ensureDatabaseExists()
            
            // opens a connection to the database
            guard let _database = try? Connection(_dbURL.path) else
            {
                onError("Failed to open database")
                return
            }

            // removes all database records linked to the user
            try deleteUserData(from: _database, userId: _userId)
            // deletes the user folder from local storage
            try deleteUserFolder(username: username)
            // signals successful completion
            Sound.success()
            // notifies the caller of success
            onSuccess()
        }
        // reports failure if any step throws an error
        catch
        {
            onError("Failed to delete account: \(error.localizedDescription)")
        }
    }
    
    // removes all persisted user data from the database
    private static func deleteUserData(
        from db: Connection,
        userId: Int64
    ) throws
    {
        // ensures cascading deletes are enforced
        try db.run("""
            PRAGMA foreign_keys = ON;
            """)
        
        // deletes user data atomically
        try db.transaction
        {
            try db.run("""
                DELETE
                FROM users
                WHERE id = ?
                """, [userId])
        }
    }
    
    // removes the users data directory if it exists
    private static func deleteUserFolder(username: String) throws
    {
        // resolves the application data directory
        let _appDataURL = DatabaseManager.appDataURL
        // builds the path to the users folder
        let _userFolderURL = _appDataURL.appendingPathComponent(username)
        
        // removes the folder if present
        if FileOperations.fileExists(at: _userFolderURL)
        {
            try FileOperations.safeRemoveItem(at: _userFolderURL)
        }
    }
}
