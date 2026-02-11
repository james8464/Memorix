
import Foundation
import SQLite
import SwiftUI

public enum UsernameChangeManager {
    // processes change username
    public static func changeUsername(from oldUsername: String, to newUsername: String, onSuccess: @escaping () -> Void, onError: @escaping (String) -> Void) { //OBJECTIVE UA-3.7
        guard !oldUsername.isEmpty, !newUsername.isEmpty else {
            onError("Username cannot be empty")
            return
        }
        
        guard newUsername.count >= 3 else {
            onError("Username must be at least 3 characters long")
            return
        }
        
        guard newUsername != oldUsername else {
            onError("New username must be different from current username")
            return
        }
        
        // checks if new username already exists
        do {
            let _usernameExists = try checkUsernameExists(newUsername)
            if _usernameExists {
                onError("Username '\(newUsername)' is already taken. Please choose a different username.")
                return
            }
        } catch {
            onError("Failed to check username availability. Please try again.")
            return
        }
        
        // performs the username change
        do {
            try performUsernameChange(from: oldUsername, to: newUsername)
            onSuccess()
        } catch {
            onError("Failed to change username: \(error.localizedDescription)")
        }
    }
    
    // checks if a username exists
    private static func checkUsernameExists(_ username: String) throws -> Bool { //OBJECTIVE UA-3.7
        return DatabaseOperations.getUserByUsername(username) != nil
    }
    
    // performs the full username change
    private static func performUsernameChange(from oldUsername: String, to newUsername: String) throws {
        _ = try DatabaseManager.checkIfDatabaseExists()
        
        guard let _database = try? Connection(DatabaseManager.databaseURL.path) else {
            throw NSError(domain: "UsernameChangeManager", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to open database"])
        }
        
        // enables foreign keys
        _ = try? _database.run("PRAGMA foreign_keys = ON;")

        try _database.transaction {
            // updates users table
            try updateUsernameInDatabase(database: _database, from: oldUsername, to: newUsername)
            
            // updates file paths for sets
            try updateFilePathsInDatabase(database: _database, from: oldUsername, to: newUsername)
            
            // renames the user folder
            try renameUserFolder(from: oldUsername, to: newUsername)
        }
        
        // updates search index after commit
        Thread.sleep(forTimeInterval: 0.1)
        try updateSearchIndex(database: _database, from: oldUsername, to: newUsername)
    }
    
    // updates the username in users
    private static func updateUsernameInDatabase(database _database: Connection, from oldUsername: String, to newUsername: String) throws {
        let _updateUserQuery =
            """
            UPDATE users
            SET username = ?, updated_at = strftime('%Y-%m-%dT%H:%M:%fZ','now')
            WHERE username = ?
            """
        
        do
        {
            try _database.run(_updateUserQuery, [newUsername, oldUsername])
            if _database.changes == 0
            {
                throw NSError(domain: "UsernameChangeManager", code: 7, userInfo: [NSLocalizedDescriptionKey: "Username '\(oldUsername)' not found in database"])
            }
        }
        catch
        {
            throw NSError(domain: "UsernameChangeManager", code: 6, userInfo: [NSLocalizedDescriptionKey: "Failed to update username in database: \(error.localizedDescription)"])
        }
    }
    
    // updates file paths in flashcard_sets
    private static func updateFilePathsInDatabase(database _database: Connection, from oldUsername: String, to newUsername: String) throws {
        let _updatePathQuery =
            """
            UPDATE flashcard_sets
            SET file_path = REPLACE(file_path, ?, ?), updated_at = strftime('%Y-%m-%dT%H:%M:%fZ','now')
            WHERE file_path LIKE ?
            """
        
        let _oldPath = "/appData/\(oldUsername)/"
        let _newPath = "/appData/\(newUsername)/"
        let _likePattern = "%/appData/\(oldUsername)/%"
        
        do
        {
            try _database.run(_updatePathQuery, [_oldPath, _newPath, _likePattern])
        }
        catch
        {
            throw NSError(domain: "UsernameChangeManager", code: 9, userInfo: [NSLocalizedDescriptionKey: "Failed to update file paths in database: \(error.localizedDescription)"])
        }
    }
    
    // renames the user folder
    private static func renameUserFolder(from oldUsername: String, to newUsername: String) throws {
        let _oldFolderURL = DatabaseManager.userFolderURL(username: oldUsername)
        let _newFolderURL = DatabaseManager.userFolderURL(username: newUsername)
        
        let _fileManager = FileManager.default
        
        // checks if the old folder exists
        let _oldFolderExists = _fileManager.fileExists(atPath: _oldFolderURL.path)
        
        guard _oldFolderExists else {
            // creates new folder if old one is missing
            _ = try DatabaseManager.checkIfUserFolderExists(username: newUsername)
            return
        }
        
        // checks for a clash with the new folder
        let _newFolderExists = _fileManager.fileExists(atPath: _newFolderURL.path)
        
        if _newFolderExists {
            throw NSError(domain: "UsernameChangeManager", code: 10, userInfo: [NSLocalizedDescriptionKey: "Target folder already exists"])
        }
        
        // renames the folder
        do {
            try _fileManager.moveItem(at: _oldFolderURL, to: _newFolderURL)
        } catch {
            throw NSError(domain: "UsernameChangeManager", code: 11, userInfo: [NSLocalizedDescriptionKey: "Failed to rename user folder: \(error.localizedDescription)"])
        }
    }
    
    // updates the search index
    private static func updateSearchIndex(database _database: Connection, from oldUsername: String, to newUsername: String) throws {
        let _userSelectQuery =
            """
            SELECT id
            FROM users
            WHERE username = ?;
            """

        let _userExists = ((try? _database.prepare(_userSelectQuery, [newUsername]))?.makeIterator().next()) != nil
        guard _userExists else {
            throw NSError(domain: "UsernameChangeManager", code: 13, userInfo: [NSLocalizedDescriptionKey: "User not found after username change"])
        }
        
        // rebuilds search index
        do {
            let _searchIndex = try SearchIndex(username: newUsername)
            try _searchIndex.build()
        } catch {
            print("Warning: Failed to rebuild search index after username change: \(error.localizedDescription)")
        }
    }
}

extension UsernameChangeManager {
    // changes username and signs out
    public static func changeUsernameAndLogout(from oldUsername: String, to newUsername: String, currentScreen: SwiftUI.Binding<AppScreen>, onError: @escaping (String) -> Void) { //OBJECTIVE UA-2.5
        changeUsername(from: oldUsername, to: newUsername, onSuccess: {
            // play success sound
            Sound.success()
            // clear user session and remembered login state
            UserSession.setCurrentUsername(nil)
            LoginPersistence.shared.clearLoginState()
            withAnimation(.easeInOut(duration: 0.3)) {
                currentScreen.wrappedValue = AppScreen.welcome
            }
        }, onError: onError)
    }
}
