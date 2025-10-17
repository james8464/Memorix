import Foundation
import SQLite3
import SwiftUI

// SQLite helper: define SQLITE_TRANSIENT for sqlite3_bind_text in Swift
private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Handles username changes including database updates, file system changes, and user logout
public enum UsernameChangeManager {
    
    // MARK: - Public Interface
    
    /// Changes a user's username and handles all necessary updates
    /// - Parameters:
    ///   - oldUsername: The current username
    ///   - newUsername: The desired new username
    ///   - onSuccess: Callback when the change is successful (user will be logged out)
    ///   - onError: Callback when an error occurs
    public static func changeUsername(
        from oldUsername: String,
        to newUsername: String,
        onSuccess: @escaping () -> Void,
        onError: @escaping (String) -> Void
    ) {
        // Validate input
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
    
    /// Checks if a username already exists in the database
    private static func checkUsernameExists(_ username: String) throws -> Bool {
        _ = try DatabaseManager.ensureDatabaseExists()
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            let errorMsg = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "UsernameChangeManager", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Failed to open database: \(errorMsg)"
            ])
        }
        defer { sqlite3_close(db) }
        
        var stmt: OpaquePointer?
        let sql = "SELECT COUNT(*) FROM users WHERE username = ?"
        
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            let errorMsg = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "UsernameChangeManager", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Failed to prepare username check query: \(errorMsg)"
            ])
        }
        defer { sqlite3_finalize(stmt) }
        
        sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        
        if sqlite3_step(stmt) == SQLITE_ROW {
            let count = sqlite3_column_int(stmt, 0)
            return count > 0
        }
        
        return false
    }
    
    /// Performs the complete username change process
    private static func performUsernameChange(from oldUsername: String, to newUsername: String) throws {
        _ = try DatabaseManager.ensureDatabaseExists()
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            let errorMsg = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "UsernameChangeManager", code: 3, userInfo: [
                NSLocalizedDescriptionKey: "Failed to open database: \(errorMsg)"
            ])
        }
        defer { sqlite3_close(db) }
        
        // Enable foreign keys
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        // Start transaction
        guard sqlite3_exec(db, "BEGIN IMMEDIATE;", nil, nil, nil) == SQLITE_OK else {
            throw NSError(domain: "UsernameChangeManager", code: 4, userInfo: [
                NSLocalizedDescriptionKey: "Failed to start transaction"
            ])
        }
        
        do {
            // 1. Update username in users table
            try updateUsernameInDatabase(db: db, from: oldUsername, to: newUsername)
            
            // 2. Update file paths in flashcard_sets table
            try updateFilePathsInDatabase(db: db, from: oldUsername, to: newUsername)
            
            // 3. Rename user folder in file system
            try renameUserFolder(from: oldUsername, to: newUsername)
            
            // Commit transaction first
            guard sqlite3_exec(db, "COMMIT;", nil, nil, nil) == SQLITE_OK else {
                throw NSError(domain: "UsernameChangeManager", code: 5, userInfo: [
                    NSLocalizedDescriptionKey: "Failed to commit transaction"
                ])
            }
            
            // 4. Update search index (outside of transaction)
            // Small delay to ensure database changes are fully committed
            Thread.sleep(forTimeInterval: 0.1)
            try updateSearchIndex(db: db, from: oldUsername, to: newUsername)
            
        } catch {
            // Rollback on error
            _ = sqlite3_exec(db, "ROLLBACK;", nil, nil, nil)
            throw error
        }
    }
    
    /// Updates the username in the users table
    private static func updateUsernameInDatabase(db: OpaquePointer?, from oldUsername: String, to newUsername: String) throws {
        var stmt: OpaquePointer?
        let sql = "UPDATE users SET username = ?, updated_at = strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE username = ?"
        
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            let errorMsg = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "UsernameChangeManager", code: 6, userInfo: [
                NSLocalizedDescriptionKey: "Failed to prepare username update query: \(errorMsg)"
            ])
        }
        defer { sqlite3_finalize(stmt) }
        
        sqlite3_bind_text(stmt, 1, (newUsername as NSString).utf8String, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 2, (oldUsername as NSString).utf8String, -1, SQLITE_TRANSIENT)
        
        let result = sqlite3_step(stmt)
        let changes = sqlite3_changes(db)
        
        if result != SQLITE_DONE {
            let errorMsg = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "UsernameChangeManager", code: 7, userInfo: [
                NSLocalizedDescriptionKey: "Failed to update username in database: \(errorMsg)"
            ])
        }
        
        if changes == 0 {
            throw NSError(domain: "UsernameChangeManager", code: 7, userInfo: [
                NSLocalizedDescriptionKey: "Username '\(oldUsername)' not found in database"
            ])
        }
    }
    
    /// Updates file paths in flashcard_sets table to reflect new username
    private static func updateFilePathsInDatabase(db: OpaquePointer?, from oldUsername: String, to newUsername: String) throws {
        var stmt: OpaquePointer?
        let sql = "UPDATE flashcard_sets SET file_path = REPLACE(file_path, ?, ?), updated_at = strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE file_path LIKE ?"
        
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw NSError(domain: "UsernameChangeManager", code: 8, userInfo: [
                NSLocalizedDescriptionKey: "Failed to prepare file path update query"
            ])
        }
        defer { sqlite3_finalize(stmt) }
        
        let oldPath = "/appData/\(oldUsername)/"
        let newPath = "/appData/\(newUsername)/"
        let likePattern = "%/appData/\(oldUsername)/%"
        
        sqlite3_bind_text(stmt, 1, (oldPath as NSString).utf8String, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 2, (newPath as NSString).utf8String, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 3, (likePattern as NSString).utf8String, -1, SQLITE_TRANSIENT)
        
        if sqlite3_step(stmt) != SQLITE_DONE {
            throw NSError(domain: "UsernameChangeManager", code: 9, userInfo: [
                NSLocalizedDescriptionKey: "Failed to update file paths in database"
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
    private static func updateSearchIndex(db: OpaquePointer?, from oldUsername: String, to newUsername: String) throws {
        // Get user ID for the new username
        var stmt: OpaquePointer?
        let sql = "SELECT id FROM users WHERE username = ?"
        
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            let errorMsg = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "UsernameChangeManager", code: 12, userInfo: [
                NSLocalizedDescriptionKey: "Failed to prepare user ID query: \(errorMsg)"
            ])
        }
        defer { sqlite3_finalize(stmt) }
        
        sqlite3_bind_text(stmt, 1, (newUsername as NSString).utf8String, -1, SQLITE_TRANSIENT)
        
        guard sqlite3_step(stmt) == SQLITE_ROW else {
            throw NSError(domain: "UsernameChangeManager", code: 13, userInfo: [
                NSLocalizedDescriptionKey: "User not found after username change"
            ])
        }
        
        _ = sqlite3_column_int64(stmt, 0)
        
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
        currentScreen: Binding<AppScreen>,
        onError: @escaping (String) -> Void
    ) {
        changeUsername(
            from: oldUsername,
            to: newUsername,
            onSuccess: {
                // Play success sound
                Sound.success()
                // Clear user session and logout
                UserSession.setCurrentUsername(nil)
                withAnimation(.easeInOut(duration: 0.3)) {
                    currentScreen.wrappedValue = .welcome
                }
            },
            onError: onError
        )
    }
}
