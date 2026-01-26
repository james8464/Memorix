//
//  ChangeUsername.swift
//  Memorix
//
//  Created by James Durup on 26/01/2026.
//
import Foundation
import SQLite
import SwiftUI

public enum ChangeUsername
{
    public static func changeUsername(
        from oldUsername: String,
        to newUsername: String,
        onSuccess: @escaping () -> Void,
        onError: @escaping (String) -> Void
    )
    {
        // validates required input
        guard !oldUsername.isEmpty, !newUsername.isEmpty else
        {
            onError("Username cannot be empty")
            return
        }

        // enforces a minimum username length
        guard newUsername.count >= 3 else
        {
            onError("Username must be at least 3 characters long")
            return
        }

        // prevents a no-op username change
        guard newUsername != oldUsername else
        {
            onError("New username must be different from current username")
            return
        }

        // blocks duplicate usernames
        do
        {
            let _usernameExists: Bool = try checkUsernameExists(newUsername)
            if _usernameExists
            {
                onError("Username '\(newUsername)' is already taken. Please choose a different username.")
                return
            }
        }
        catch
        {
            onError("Failed to check username availability. Please try again.")
            return
        }

        // applies the username change across storage
        do
        {
            try performUsernameChange(from: oldUsername, to: newUsername)
            onSuccess()
        }
        catch
        {
            onError("Failed to change username: \(error.localizedDescription)")
        }
    }

    // keeps database checks centralised
    private static func checkUsernameExists(_ username: String) throws -> Bool
    {
        return DatabaseOperations.getUserByUsername(username) != nil
    }

    // updates database records and user folder
    private static func performUsernameChange(from oldUsername: String, to newUsername: String) throws
    {
        _ = try DatabaseManager.ensureDatabaseExists()

        // opens a direct database connection
        guard let _db: Connection = try? Connection(DatabaseManager.databaseURL.path) else
        {
            throw NSError(
                domain: "UsernameChangeManager",
                code: 3,
                userInfo: [NSLocalizedDescriptionKey: "Failed to open database"]
            )
        }

        // ensures foreign key rules are enforced
        do
        {
            try _db.run("PRAGMA foreign_keys = ON;")
        }
        catch
        {
            // ignores foreign key pragma failure
        }

        do
        {
            try _db.transaction
            {
                // updates the username in the users table
                try updateUsernameInDatabase(db: _db, from: oldUsername, to: newUsername)

                // updates any stored file paths referencing the old username
                try updateFilePath(db: _db, from: oldUsername, to: newUsername)

                // renames the user folder on disk
                try renameUserFolder(from: oldUsername, to: newUsername)
            }

            // delays slightly to ensure writes have committed
            Thread.sleep(forTimeInterval: 0.1)

            // rebuilds the search index after the change
            try updateSearchIndex(db: _db, from: oldUsername, to: newUsername)
        }
        catch
        {
            throw error
        }
    }

    private static func updateUsernameInDatabase(db: Connection, from oldUsername: String, to newUsername: String) throws
    {
        // updates the stored username
        let _sql: String = """
        UPDATE users
        SET username = ?, updated_at = strftime('%Y-%m-%dT%H:%M:%fZ','now')
        WHERE username = ?
        """

        do
        {
            try db.run(_sql, [newUsername, oldUsername])
            if db.changes == 0
            {
                throw NSError(
                    domain: "UsernameChangeManager",
                    code: 7,
                    userInfo: [NSLocalizedDescriptionKey: "Username '\(oldUsername)' not found in database"]
                )
            }
        }
        catch
        {
            throw NSError(
                domain: "UsernameChangeManager",
                code: 6,
                userInfo: [NSLocalizedDescriptionKey: "Failed to update username in database: \(error.localizedDescription)"]
            )
        }
    }

    private static func updateFilePath(db: Connection, from oldUsername: String, to newUsername: String) throws
    {
        // updates stored paths that include the username
        let _sql: String =
        """
        UPDATE flashcard_sets
        SET file_path = REPLACE(file_path, ?, ?), updated_at = strftime('%Y-%m-%dT%H:%M:%fZ','now')
        WHERE file_path LIKE ?
        """

        let _oldPath: String = "/appData/\(oldUsername)/"
        let _newPath: String = "/appData/\(newUsername)/"
        let _likePattern: String = "%/appData/\(oldUsername)/%"

        do
        {
            try db.run(_sql, [_oldPath, _newPath, _likePattern])
        }
        catch
        {
            throw NSError(
                domain: "UsernameChangeManager",
                code: 9,
                userInfo: [NSLocalizedDescriptionKey: "Failed to update file paths in database: \(error.localizedDescription)"]
            )
        }
    }

    private static func renameUserFolder(from oldUsername: String, to newUsername: String) throws
    {
        // resolves current and target folder locations
        let _oldFolderURL: URL = DatabaseManager.userFolderURL(username: oldUsername)
        let _newFolderURL: URL = DatabaseManager.userFolderURL(username: newUsername)

        let _fileManager: FileManager = FileManager.default

        // checks if the old folder exists
        let _oldFolderExists: Bool = _fileManager.fileExists(atPath: _oldFolderURL.path)
        guard _oldFolderExists else
        {
            // creates the target folder when there is nothing to rename
            try DatabaseManager.ensureUserFolderExists(username: newUsername)
            return
        }

        // blocks overwriting an existing target folder
        let _newFolderExists: Bool = _fileManager.fileExists(atPath: _newFolderURL.path)
        if _newFolderExists
        {
            throw NSError(
                domain: "UsernameChangeManager",
                code: 10,
                userInfo: [NSLocalizedDescriptionKey: "Target folder already exists"]
            )
        }

        // moves the folder to the new location
        do
        {
            try _fileManager.moveItem(at: _oldFolderURL, to: _newFolderURL)
        }
        catch
        {
            throw NSError(
                domain: "UsernameChangeManager",
                code: 11,
                userInfo: [NSLocalizedDescriptionKey: "Failed to rename user folder: \(error.localizedDescription)"]
            )
        }
    }

    private static func updateSearchIndex(db: Connection, from oldUsername: String, to newUsername: String) throws
    {
        // confirms the user exists after the update
        let _userExists: Bool = ((try? db.prepare("SELECT id FROM users WHERE username = ?", [newUsername]))?.makeIterator().next()) != nil
        guard _userExists else
        {
            throw NSError(
                domain: "UsernameChangeManager",
                code: 13,
                userInfo: [NSLocalizedDescriptionKey: "User not found after username change"]
            )
        }

        // rebuilds the search index for the user
        do
        {
            let _searchIndex: SearchIndex = try SearchIndex(username: newUsername)
            try _searchIndex.build()
        }
        catch
        {
            // avoids failing the rename when indexing fails
            print("Warning: Failed to rebuild search index after username change: \(error.localizedDescription)")
        }
    }
}

extension ChangeUsername
{
    public static func changeUsername(
        from oldUsername: String,
        to newUsername: String,
        currentScreen: SwiftUI.Binding<AppScreen>,
        onError: @escaping (String) -> Void
    )
    {
        // changes the username and returns the user to login
        changeUsername(
            from: oldUsername,
            to: newUsername,
            onSuccess: {
                Sound.success()

                // clears local session state
                UserSession.setCurrentUsername(nil)

                // clears remembered login data
                LoginPersistenceManager.shared.clearLoginState()

                withAnimation(.easeInOut(duration: 0.3))
                {
                    currentScreen.wrappedValue = AppScreen.welcome
                }
            },
            onError: onError
        )
    }
}
