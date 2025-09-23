// Initialization & properties
import Foundation
import SQLite3

// Main body
public enum DatabaseManager {
    private static let requiredDirectoryPath = "/Users/james/Library/Containers/James.Memorix/Data/Library/Application Support/Memorix"

    private static let databaseFileName = "memorix.sqlite"

    // Getters/Setters (computed properties & helpers)
    public static var databaseURL: URL {
        URL(fileURLWithPath: requiredDirectoryPath, isDirectory: true)
            .appendingPathComponent(databaseFileName, conformingTo: .database)
    }

    public static var baseAppSupportURL: URL {
        URL(fileURLWithPath: "/Users/james/Library/Containers/James.Memorix/Data/Library/Application Support", isDirectory: true)
            .appendingPathComponent("Memorix", isDirectory: true)
    }

    public static var appDataURL: URL {
        URL(fileURLWithPath: "/Users/james/Library/Containers/James.Memorix/Data/Library/Application Support", isDirectory: true)
            .appendingPathComponent("appData", isDirectory: true)
    }

    @discardableResult
    public static func ensureDatabaseExists() throws -> URL {
        try ensureBaseFolderExists()
        try ensureAppDataFolderExists()

        let dirURL = URL(fileURLWithPath: requiredDirectoryPath, isDirectory: true)
        try createDirectoryIfNeeded(at: dirURL)

        let dbURL = databaseURL
        if !FileManager.default.fileExists(atPath: dbURL.path) {
            try createEmptySQLiteDatabase(at: dbURL)
        }

        try initializeSchema(at: dbURL)

        return dbURL
    }

    @discardableResult
    public static func ensureBaseFolderExists() throws -> URL {
        let baseURL = baseAppSupportURL
        try createDirectoryIfNeeded(at: baseURL)
        return baseURL
    }

    @discardableResult
    public static func ensureAppDataFolderExists() throws -> URL {
        let url = appDataURL
        try createDirectoryIfNeeded(at: url)
        return url
    }

    public static func userFolderURL(username: String) -> URL {
        appDataURL.appendingPathComponent(username, isDirectory: true)
    }

    @discardableResult
    public static func ensureUserFolderExists(username: String) throws -> URL {
        try ensureAppDataFolderExists()
        let url = userFolderURL(username: username)
        try createDirectoryIfNeeded(at: url)
        return url
    }

    /// Ensures a nested folder path exists under a user's Application Support folder.
    /// Example: relativePath ["Decks", "Spanish"] will create .../appData/<username>/Decks/Spanish
    @discardableResult
    public static func ensureFolderPathExists(username: String, relativePath: [String]) throws -> URL {
        var url = try ensureUserFolderExists(username: username)
        for component in relativePath {
            url.appendPathComponent(component, isDirectory: true)
            try createDirectoryIfNeeded(at: url)
        }
        return url
    }

    /// Returns a file URL for a flashcard set stored within the user's Application Support area.
    /// The folders in `relativePath` are created if missing.
    public static func flashcardSetFileURL(username: String, relativePath: [String] = [], setName: String, fileExtension: String = "json") throws -> URL {
        let folderURL = try ensureFolderPathExists(username: username, relativePath: relativePath)
        return folderURL.appendingPathComponent(setName).appendingPathExtension(fileExtension)
    }

    private static func createDirectoryIfNeeded(at url: URL) throws {
        var isDir: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
        if exists {
            if isDir.boolValue { return }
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
        if let db {
            sqlite3_close(db)
        }
    }

    private static func initializeSchema(at url: URL) throws {
        var db: OpaquePointer?
        if sqlite3_open(url.path, &db) != SQLITE_OK {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "DatabaseManager", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to open database for schema initialization: \(message)"])
        }
        defer { if let db { sqlite3_close(db) } }

        try exec(db: db, sql: "PRAGMA foreign_keys = ON;")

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

        // New schema: folders and flashcard_sets tables
        let createFoldersSQL = """
        CREATE TABLE IF NOT EXISTS folders (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            name TEXT NOT NULL,
            parent_id INTEGER REFERENCES folders(id) ON DELETE CASCADE,
            created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
            updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
            UNIQUE(user_id, parent_id, name)
        );
        """
        try exec(db: db, sql: createFoldersSQL)

        let createFlashcardSetsSQL = """
        CREATE TABLE IF NOT EXISTS flashcard_sets (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            folder_id INTEGER REFERENCES folders(id) ON DELETE SET NULL,
            name TEXT NOT NULL,
            file_path TEXT NOT NULL UNIQUE,
            created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
            updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
        );
        """
        try exec(db: db, sql: createFlashcardSetsSQL)

        // Helpful indexes for lookups
        try exec(db: db, sql: "CREATE INDEX IF NOT EXISTS idx_folders_user_parent ON folders(user_id, parent_id);")
        try exec(db: db, sql: "CREATE INDEX IF NOT EXISTS idx_sets_user_folder ON flashcard_sets(user_id, folder_id);")

        try seedInitialData(db: db)
        try syncUserFoldersWithDatabase(db: db)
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

    private static func syncUserFoldersWithDatabase(db: OpaquePointer?) throws {
        let query = "SELECT username FROM users;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, query, -1, &stmt, nil) != SQLITE_OK {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "DatabaseManager", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare user query: \(message)"])
        }
        defer { if let stmt { sqlite3_finalize(stmt) } }

        while sqlite3_step(stmt) == SQLITE_ROW {
            if let cString = sqlite3_column_text(stmt, 0) {
                let username = String(cString: cString)
                try ensureUserFolderExists(username: username)
            }
        }
    }

    private static func seedInitialData(db: OpaquePointer?) throws {
        let seedUserSQL = """
        INSERT OR IGNORE INTO users (username, password)
        VALUES ('u1', 'p1');
        """
        try exec(db: db, sql: seedUserSQL)

        try ensureUserFolderExists(username: "u1")
    }
}
