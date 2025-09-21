//
//  CreateDatabase.swift
//  Memorix
//
//  Created by James Durup on 21/09/2025.
//

import Foundation
import SQLite3

/// Manages creation and availability of the app's SQLite database.
/// Step 1: Ensure the database exists at the specified path each time the app runs.
public enum DatabaseManager {
    /// The app's database lives under this subfolder inside Application Support (database-only).
    private static let requiredDirectoryPath = "/Users/james/Library/Containers/James.Memorix/Data/Library/Application Support/Memorix"

    /// The database file name.
    private static let databaseFileName = "memorix.sqlite"

    /// Full file URL to the database file.
    public static var databaseURL: URL {
        URL(fileURLWithPath: requiredDirectoryPath, isDirectory: true)
            .appendingPathComponent(databaseFileName, conformingTo: .database)
    }

    /// The base Application Support directory the app uses for user-created folders and sets.
    public static var baseAppSupportURL: URL {
        URL(fileURLWithPath: "/Users/james/Library/Containers/James.Memorix/Data/Library/Application Support", isDirectory: true)
            .appendingPathComponent("Memorix", isDirectory: true)
    }

    /// The Application Support subfolder that contains per-user data folders.
    public static var appDataURL: URL {
        URL(fileURLWithPath: "/Users/james/Library/Containers/James.Memorix/Data/Library/Application Support", isDirectory: true)
            .appendingPathComponent("appData", isDirectory: true)
    }

    /// Ensures the database exists. If missing, creates the directory (if needed) and an empty SQLite database file.
    /// - Throws: An error if directory creation or database creation fails.
    @discardableResult
    public static func ensureDatabaseExists() throws -> URL {
        // 0) Ensure base Application Support folder exists for user content
        try ensureBaseFolderExists()
        // 0.2) Ensure appData root exists for per-user folders
        try ensureAppDataFolderExists()

        // 1) Ensure directory exists
        let dirURL = URL(fileURLWithPath: requiredDirectoryPath, isDirectory: true)
        try createDirectoryIfNeeded(at: dirURL)

        // 2) Create DB file if needed
        let dbURL = databaseURL
        if !FileManager.default.fileExists(atPath: dbURL.path) {
            try createEmptySQLiteDatabase(at: dbURL)
        }

        // 3) Ensure schema exists (idempotent)
        try initializeSchema(at: dbURL)

        return dbURL
    }

    // MARK: - Helpers

    /// Ensures the base Application Support folder for Memorix exists.
    /// Path: /Users/james/Library/Containers/James.Memorix/Data/Library/Application Support/Memorix
    @discardableResult
    public static func ensureBaseFolderExists() throws -> URL {
        let baseURL = baseAppSupportURL
        try createDirectoryIfNeeded(at: baseURL)
        return baseURL
    }

    /// Ensures the appData folder exists where each user's personal folder will live.
    /// Path: /Users/james/Library/Containers/James.Memorix/Data/Library/Application Support/appData
    @discardableResult
    public static func ensureAppDataFolderExists() throws -> URL {
        let url = appDataURL
        try createDirectoryIfNeeded(at: url)
        return url
    }

    /// Returns the folder URL for a given username inside appData.
    public static func userFolderURL(username: String) -> URL {
        appDataURL.appendingPathComponent(username, isDirectory: true)
    }

    /// Ensures the per-user folder exists inside appData for the provided username.
    @discardableResult
    public static func ensureUserFolderExists(username: String) throws -> URL {
        try ensureAppDataFolderExists()
        let url = userFolderURL(username: username)
        try createDirectoryIfNeeded(at: url)
        return url
    }

    private static func createDirectoryIfNeeded(at url: URL) throws {
        var isDir: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
        if exists {
            if isDir.boolValue { return }
            // A non-directory item exists at the path; this is an error.
            throw NSError(domain: "DatabaseManager", code: 1, userInfo: [NSLocalizedDescriptionKey: "A file exists where the database directory should be: \(url.path)"])
        }
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    private static func createEmptySQLiteDatabase(at url: URL) throws {
        var db: OpaquePointer?
        let result = sqlite3_open(url.path, &db)
        if result != SQLITE_OK {
            let message = String(cString: sqlite3_errstr(Int32(result)))
            throw NSError(domain: "DatabaseManager", code: Int(result), userInfo: [NSLocalizedDescriptionKey: "Failed to create/open database: \(message)"])
        }
        // Ensure the handle is closed immediately; file will remain created on disk
        if let db {
            sqlite3_close(db)
        }
    }

    private static func initializeSchema(at url: URL) throws {
        var db: OpaquePointer?
        // Open the database
        if sqlite3_open(url.path, &db) != SQLITE_OK {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "DatabaseManager", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to open database for schema initialization: \(message)"])
        }
        defer { if let db { sqlite3_close(db) } }

        // Enforce foreign keys (future-proofing)
        try exec(db: db, sql: "PRAGMA foreign_keys = ON;")

        // Create tables if they don't exist
        // Users table: normalized identity for future FKs
        let createUsersSQL = """
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT NOT NULL UNIQUE,
            password TEXT NOT NULL,
            created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
            updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
        );
        """
        try exec(db: db, sql: createUsersSQL)
        try seedInitialData(db: db)
        // Ensure per-user folders exist for all users in the database (self-healing)
        try syncUserFoldersWithDatabase(db: db)

        // Future tables (e.g., flashcards) will reference users(id) via FOREIGN KEY(user_id) REFERENCES users(id)
    }

    private static func exec(db: OpaquePointer?, sql: String) throws {
        var errMsg: UnsafeMutablePointer<Int8>? = nil
        let rc = sqlite3_exec(db, sql, nil, nil, &errMsg)
        if rc != SQLITE_OK {
            let message = errMsg.flatMap { String(cString: $0) } ?? String(cString: sqlite3_errmsg(db))
            sqlite3_free(errMsg)
            throw NSError(domain: "DatabaseManager", code: Int(rc), userInfo: [NSLocalizedDescriptionKey: "SQL error: \(message) | SQL: \(sql)"])
        }
    }

    /// Ensures that for every user in the database, a corresponding folder exists under appData.
    private static func syncUserFoldersWithDatabase(db: OpaquePointer?) throws {
        // Prepare a simple query to list all usernames.
        let query = "SELECT username FROM users;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, query, -1, &stmt, nil) != SQLITE_OK {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "DatabaseManager", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare user query: \(message)"])
        }
        defer { if let stmt { sqlite3_finalize(stmt) } }

        // Iterate through results and ensure folder exists per username.
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let cString = sqlite3_column_text(stmt, 0) {
                let username = String(cString: cString)
                // Best-effort creation; propagate errors so issues surface early.
                try ensureUserFolderExists(username: username)
            }
        }
    }

    private static func seedInitialData(db: OpaquePointer?) throws {
        // Ensure a default user exists. Use INSERT OR IGNORE to keep this idempotent based on the UNIQUE(username) constraint.
        let seedUserSQL = """
        INSERT OR IGNORE INTO users (username, password)
        VALUES ('u1', 'p1');
        """
        try exec(db: db, sql: seedUserSQL)

        // Ensure a personal folder exists for the seeded user 'u1'.
        // This is safe to call repeatedly as directory creation is idempotent.
        try ensureUserFolderExists(username: "u1")
    }
}
