// humanised

import Foundation
import SQLite
import SwiftUI

public enum UsernameChangeManager {
    public static func changeUsername(
        from oldUsername: String,
        to newUsername: String,
        onSuccess: @escaping () -> Void,
        onError: @escaping (String) -> Void
    ) {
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
        
        // Check if new username already exists
        do {
            let usernameExists = try checkUsernameExists(newUsername)
            if usernameExists {
                onError("Username '\(newUsername)' is already taken. Please choose a different username.")
                return
            }
        } catch {
            onError("Failed to check username availability. Please try again.")
            return
        }
        
        // Perform the username change
        do {
            try performUsernameChange(from: oldUsername, to: newUsername)
            onSuccess()
        } catch {
            onError("Failed to change username: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Private Implementation
    
    /// Checks if a username already exists in the database using centralized database operations
    private static func checkUsernameExists(_ username: String) throws -> Bool {
        // Use centralized database operation to check if username exists
        return DatabaseOperations.getUserByUsername(username) != nil
    }
    
    /// Performs the complete username change process
    private static func performUsernameChange(from oldUsername: String, to newUsername: String) throws {
        _ = try DatabaseManager.ensureDatabaseExists()
        
        guard let db = try? Connection(DatabaseManager.databaseURL.path) else {
            throw NSError(domain: "UsernameChangeManager", code: 3, userInfo: [
                NSLocalizedDescriptionKey: "Failed to open database"
            ])
        }
        
        // Enable foreign keys
        _ = try? db.run("PRAGMA foreign_keys = ON;")
        
        do {
            try db.transaction {
                // 1. Update username in users table
                try updateUsernameInDatabase(db: db, from: oldUsername, to: newUsername)
                
                // 2. Update file paths in flashcard_sets table
                try updateFilePathsInDatabase(db: db, from: oldUsername, to: newUsername)
                
                // 3. Rename user folder in file system
                try renameUserFolder(from: oldUsername, to: newUsername)
            }
            
            // 4. Update search index (outside of transaction)
            // Small delay to ensure database changes are fully committed
            Thread.sleep(forTimeInterval: 0.1)
            try updateSearchIndex(db: db, from: oldUsername, to: newUsername)
            
        } catch {
            throw error
        }
    }
    
    /// Updates the username in the users table
    private static func updateUsernameInDatabase(db: Connection, from oldUsername: String, to newUsername: String) throws {
        let sql = "UPDATE users SET username = ?, updated_at = strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE username = ?"
        
        do {
            try db.run(sql, [newUsername, oldUsername])
            if db.changes == 0 {
                throw NSError(domain: "UsernameChangeManager", code: 7, userInfo: [
                    NSLocalizedDescriptionKey: "Username '\(oldUsername)' not found in database"
                ])
            }
        } catch {
            throw NSError(domain: "UsernameChangeManager", code: 6, userInfo: [
                NSLocalizedDescriptionKey: "Failed to update username in database: \(error.localizedDescription)"
            ])
        }
    }
    
    /// Updates file paths in flashcard_sets table to reflect new username
    private static func updateFilePathsInDatabase(db: Connection, from oldUsername: String, to newUsername: String) throws {
        let sql = "UPDATE flashcard_sets SET file_path = REPLACE(file_path, ?, ?), updated_at = strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE file_path LIKE ?"
        
        let oldPath = "/appData/\(oldUsername)/"
        let newPath = "/appData/\(newUsername)/"
        let likePattern = "%/appData/\(oldUsername)/%"
        
        do {
            try db.run(sql, [oldPath, newPath, likePattern])
        } catch {
            throw NSError(domain: "UsernameChangeManager", code: 9, userInfo: [
                NSLocalizedDescriptionKey: "Failed to update file paths in database: \(error.localizedDescription)"
            ])
        }
    }
    
    /// Renames the user's folder in the file system
    private static func renameUserFolder(from oldUsername: String, to newUsername: String) throws {
        let oldFolderURL = DatabaseManager.userFolderURL(username: oldUsername)
        let newFolderURL = DatabaseManager.userFolderURL(username: newUsername)
        
        let fileManager = FileManager.default
        
        // Check if old folder exists
        let oldFolderExists = fileManager.fileExists(atPath: oldFolderURL.path)
        
        guard oldFolderExists else {
            // If old folder doesn't exist, just create the new one
            try DatabaseManager.ensureUserFolderExists(username: newUsername)
            return
        }
        
        // Check if new folder already exists
        let newFolderExists = fileManager.fileExists(atPath: newFolderURL.path)
        
        if newFolderExists {
            throw NSError(domain: "UsernameChangeManager", code: 10, userInfo: [
                NSLocalizedDescriptionKey: "Target folder already exists"
            ])
        }
        
        // Rename the folder
        do {
            try fileManager.moveItem(at: oldFolderURL, to: newFolderURL)
        } catch {
            throw NSError(domain: "UsernameChangeManager", code: 11, userInfo: [
                NSLocalizedDescriptionKey: "Failed to rename user folder: \(error.localizedDescription)"
            ])
        }
    }
    
    /// Updates the search index to reflect the new username
    private static func updateSearchIndex(db: Connection, from oldUsername: String, to newUsername: String) throws {
        // Get user ID for the new username
        guard let row = (try? db.prepare("SELECT id FROM users WHERE username = ?", [newUsername]))?.makeIterator().next() else {
            throw NSError(domain: "UsernameChangeManager", code: 13, userInfo: [
                NSLocalizedDescriptionKey: "User not found after username change"
            ])
        }
        
        // Rebuild search index for the user
        do {
            let searchIndex = try SearchIndex(username: newUsername)
            try searchIndex.build()
        } catch {
            // Search index rebuild failure is not critical, log but don't fail
            print("Warning: Failed to rebuild search index after username change: \(error.localizedDescription)")
        }
    }
}


// MARK: - Integration with SettingsView

extension UsernameChangeManager {
    
    /// Convenience method to change username and handle logout
    /// - Parameters:
    ///   - oldUsername: Current username
    ///   - newUsername: New username
    ///   - currentScreen: Binding to current screen for logout
    ///   - onError: Error callback
    public static func changeUsernameAndLogout(
        from oldUsername: String,
        to newUsername: String,
        currentScreen: SwiftUI.Binding<AppScreen>,
        onError: @escaping (String) -> Void
    ) {
        changeUsername(
            from: oldUsername,
            to: newUsername,
            onSuccess: {
                // Play success sound
                Sound.success()
                // Clear user session and remembered login state
                UserSession.setCurrentUsername(nil)
                LoginPersistenceManager.shared.clearLoginState()
                withAnimation(.easeInOut(duration: 0.3)) {
                    currentScreen.wrappedValue = AppScreen.welcome
                }
            },
            onError: onError
        )
    }
}
