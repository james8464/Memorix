import Foundation
import SQLite3

// Provide SQLITE_TRANSIENT for Swift SQLite3 bindings
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public enum DatabaseManager
{
    private static let requiredDirectoryPath = "/Users/james/Library/Containers/James.Memorix/Data/Library/Application Support/Memorix"

    private static let databaseFileName = "memorix.sqlite"

    // Getters/Setters (computed properties & helpers)
    public static var databaseURL: URL
    {
        URL(fileURLWithPath: requiredDirectoryPath, isDirectory: true)
            .appendingPathComponent(databaseFileName, conformingTo: .database)
    }

    public static var baseAppSupportURL: URL
    {
        URL(fileURLWithPath: "/Users/james/Library/Containers/James.Memorix/Data/Library/Application Support", isDirectory: true)
            .appendingPathComponent("Memorix", isDirectory: true)
    }

    public static var appDataURL: URL
    {
        URL(fileURLWithPath: "/Users/james/Library/Containers/James.Memorix/Data/Library/Application Support", isDirectory: true)
            .appendingPathComponent("appData", isDirectory: true)
    }

    public static func userFolderURL(username: String) -> URL
    {
        appDataURL.appendingPathComponent(username, isDirectory: true)
    }

    // ensure the database file exists and schema is initialised
    @discardableResult
    public static func ensureDatabaseExists() throws -> URL
    {
        try ensureBaseFolderExists()
        try ensureAppDataFolderExists()

        let dirURL = URL(fileURLWithPath: requiredDirectoryPath, isDirectory: true)
        try createDirectoryIfNeeded(at: dirURL)

        let dbURL = databaseURL
        if !FileManager.default.fileExists(atPath: dbURL.path)
        {
            try createEmptySQLiteDatabase(at: dbURL)
        }

        try initializeSchema(at: dbURL)

        return dbURL
    }

    // ensure the base application support folder exists
    @discardableResult
    public static func ensureBaseFolderExists() throws -> URL
    {
        let baseURL = baseAppSupportURL
        try createDirectoryIfNeeded(at: baseURL)
        return baseURL
    }

    // ensure the appData folder exists
    @discardableResult
    public static func ensureAppDataFolderExists() throws -> URL
    {
        let url = appDataURL
        try createDirectoryIfNeeded(at: url)
        return url
    }

    // ensure a user's folder exists and return its url
    @discardableResult
    public static func ensureUserFolderExists(username: String) throws -> URL
    {
        try ensureAppDataFolderExists()
        let url = userFolderURL(username: username)
        try createDirectoryIfNeeded(at: url)
        return url
    }

    // ensure a nested folder path exists under a user's folder
    @discardableResult
    public static func ensureFolderPathExists(username: String, relativePath: [String]) throws -> URL
    {
        var url = try ensureUserFolderExists(username: username)
        for component in relativePath
        {
            url.appendPathComponent(component, isDirectory: true)
            try createDirectoryIfNeeded(at: url)
        }
        return url
    }

    // build a file url for a flashcard set under a user's folder
    public static func flashcardSetFileURL(username: String, relativePath: [String] = [], setName: String, fileExtension: String = "json") throws -> URL
    {
        let folderURL = try ensureFolderPathExists(username: username, relativePath: relativePath)
        return folderURL.appendingPathComponent(setName).appendingPathExtension(fileExtension)
    }

    // create a directory if it does not already exist
    private static func createDirectoryIfNeeded(at url: URL) throws
    {
        var isDir: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
        if exists
        {
            if isDir.boolValue
            {
                return
            }
            throw NSError(domain: "DatabaseManager", code: 1, userInfo: [NSLocalizedDescriptionKey: "A file exists where the database directory should be: \(url.path)"])
        }
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    // create an empty sqlite database at a url
    private static func createEmptySQLiteDatabase(at url: URL) throws
    {
        var db: OpaquePointer?
        let result = sqlite3_open(url.path, &db)
        if result != SQLITE_OK
        {
            let message = String(cString: sqlite3_errstr(Int32(result)))
            throw NSError(domain: "DatabaseManager", code: Int(result), userInfo: [NSLocalizedDescriptionKey: "Failed to create/open database: \(message)"])
        }
        if let db
        {
            sqlite3_close(db)
        }
    }

    // initialise database schema if needed
    private static func initializeSchema(at url: URL) throws
    {
        var db: OpaquePointer?
        if sqlite3_open(url.path, &db) != SQLITE_OK
        {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "DatabaseManager", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to open database for schema initialization: \(message)"])
        }
        defer
        {
            if let db
            {
                sqlite3_close(db)
            }
        }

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

        // New schema: persistent graph-based search index
        let createSearchNodesSQL = """
        CREATE TABLE IF NOT EXISTS search_nodes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            type TEXT NOT NULL CHECK (type IN ('folder','set')),
            name TEXT NOT NULL,
            keywords TEXT,
            created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
            updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
        );
        """
        try exec(db: db, sql: createSearchNodesSQL)

        let createSearchEdgesSQL = """
        CREATE TABLE IF NOT EXISTS search_edges (
            parent_id INTEGER NOT NULL REFERENCES search_nodes(id) ON DELETE CASCADE,
            child_id INTEGER NOT NULL REFERENCES search_nodes(id) ON DELETE CASCADE,
            PRIMARY KEY (parent_id, child_id)
        );
        """
        try exec(db: db, sql: createSearchEdgesSQL)

        try seedInitialData(db: db)
        try runSearchIndexSmokeTest(db: db)
        try syncUserFoldersWithDatabase(db: db)
    }

    // execute a sql statement or throw an error
    private static func exec(db: OpaquePointer?, sql: String) throws
    {
        var errMsg: UnsafeMutablePointer<Int8>? = nil
        let rc = sqlite3_exec(db, sql, nil, nil, &errMsg)
        if rc != SQLITE_OK
        {
            let message = errMsg.flatMap { String(cString: $0) } ?? String(cString: sqlite3_errmsg(db))
            sqlite3_free(errMsg)
            throw NSError(domain: "DatabaseManager", code: Int(rc), userInfo: [NSLocalizedDescriptionKey: "SQL error: \(message) | SQL: \(sql)"])
        }
    }

    // ensure each user has a corresponding folder on disk
    private static func syncUserFoldersWithDatabase(db: OpaquePointer?) throws
    {
        let query = "SELECT username FROM users;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, query, -1, &stmt, nil) != SQLITE_OK
        {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "DatabaseManager", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare user query: \(message)"])
        }
        defer
        {
            if let stmt
            {
                sqlite3_finalize(stmt)
            }
        }

        while sqlite3_step(stmt) == SQLITE_ROW
        {
            if let cString = sqlite3_column_text(stmt, 0)
            {
                let username = String(cString: cString)
                try ensureUserFolderExists(username: username)
            }
        }
    }

    // insert a seed user and ensure their folder exists
    private static func seedInitialData(db: OpaquePointer?) throws
    {
        let seedUserSQL = """
        INSERT OR IGNORE INTO users (username, password)
        VALUES ('u1', 'p1');
        """
        try exec(db: db, sql: seedUserSQL)

        try ensureUserFolderExists(username: "u1")
    }

    // run a simple smoke test for the search index schema
    private static func runSearchIndexSmokeTest(db: OpaquePointer?) throws
    {
        // Resolve a user to attach nodes to (we seed 'u1' during initialization)
        var userId: Int32? = nil
        do
        {
            let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK
            else
            {
                let message = String(cString: sqlite3_errmsg(db))
                throw NSError(domain: "DatabaseManager", code: 4, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare user id query: \(message)"])
            }
            defer
            {
                sqlite3_finalize(stmt)
            }
            sqlite3_bind_text(stmt, 1, ("u1" as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if sqlite3_step(stmt) == SQLITE_ROW
            {
                userId = sqlite3_column_int(stmt, 0)
            }
        }
        guard let uid = userId
        else
        {
            #if DEBUG
            print("[DatabaseManager] Search index smoke test skipped: no user found.")
            #endif
            return
        }

        // ensure a node exists and return its id
        func ensureNodeId(userId: Int32, type: String, name: String, keywords: String?) throws -> Int64
        {
            // Try select existing
            do
            {
                let sel = "SELECT id FROM search_nodes WHERE user_id=? AND type=? AND name=? LIMIT 1;"
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, sel, -1, &stmt, nil) == SQLITE_OK
                else
                {
                    let message = String(cString: sqlite3_errmsg(db))
                    throw NSError(domain: "DatabaseManager", code: 5, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare node select: \(message)"])
                }
                sqlite3_bind_int(stmt, 1, userId)
                sqlite3_bind_text(stmt, 2, (type as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
                var found: Int64? = nil
                if sqlite3_step(stmt) == SQLITE_ROW
                {
                    found = sqlite3_column_int64(stmt, 0)
                }
                sqlite3_finalize(stmt)
                if let id = found
                {
                    return id
                }
            }
            // Insert new
            do
            {
                let ins = "INSERT INTO search_nodes (user_id, type, name, keywords) VALUES (?,?,?,?);"
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, ins, -1, &stmt, nil) == SQLITE_OK
                else
                {
                    let message = String(cString: sqlite3_errmsg(db))
                    throw NSError(domain: "DatabaseManager", code: 6, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare node insert: \(message)"])
                }
                sqlite3_bind_int(stmt, 1, userId)
                sqlite3_bind_text(stmt, 2, (type as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if let kw = keywords
                {
                    sqlite3_bind_text(stmt, 4, (kw as NSString).utf8String, -1, SQLITE_TRANSIENT)
                }
                else
                {
                    sqlite3_bind_null(stmt, 4)
                }
                guard sqlite3_step(stmt) == SQLITE_DONE
                else
                {
                    let message = String(cString: sqlite3_errmsg(db))
                    sqlite3_finalize(stmt)
                    throw NSError(domain: "DatabaseManager", code: 7, userInfo: [NSLocalizedDescriptionKey: "Failed to insert node: \(message)"])
                }
                sqlite3_finalize(stmt)
                return sqlite3_last_insert_rowid(db)
            }
        }

        let folderId = try ensureNodeId(userId: uid, type: "folder", name: "Dummy Folder", keywords: "dummy test folder")
        let setId = try ensureNodeId(userId: uid, type: "set", name: "Dummy Set", keywords: "dummy test set")

        // Link edge (folder -> set)
        do
        {
            let edgeSQL = "INSERT OR IGNORE INTO search_edges (parent_id, child_id) VALUES (?,?);"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, edgeSQL, -1, &stmt, nil) == SQLITE_OK
            else
            {
                let message = String(cString: sqlite3_errmsg(db))
                throw NSError(domain: "DatabaseManager", code: 8, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare edge insert: \(message)"])
            }
            sqlite3_bind_int64(stmt, 1, folderId)
            sqlite3_bind_int64(stmt, 2, setId)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }

        #if DEBUG
        print("[DatabaseManager] Search index smoke test OK — folder node id=\(folderId), set node id=\(setId) linked.")
        #endif
    }
}
