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

        // New schema: flashcards and user progress tables
        let createFlashcardsSQL = """
        CREATE TABLE IF NOT EXISTS flashcards (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            set_id INTEGER NOT NULL REFERENCES flashcard_sets(id) ON DELETE CASCADE,
            term TEXT NOT NULL,
            definition TEXT NOT NULL,
            created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
            updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
        );
        """
        try exec(db: db, sql: createFlashcardsSQL)

        let createUserFlashcardProgressSQL = """
        CREATE TABLE IF NOT EXISTS user_flashcard_progress (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            flashcard_id INTEGER NOT NULL REFERENCES flashcards(id) ON DELETE CASCADE,
            last_reviewed_at TEXT,
            next_due_at TEXT,
            interval_days INTEGER DEFAULT 0,
            ease_factor REAL DEFAULT 2.5,
            streak INTEGER DEFAULT 0,
            total_attempts INTEGER DEFAULT 0,
            correct_attempts INTEGER DEFAULT 0,
            avg_difficulty REAL DEFAULT 0.0
        );
        """
        try exec(db: db, sql: createUserFlashcardProgressSQL)

        // New schema: aggregated per-(user,set) progress table
        let createUserSetProgressSQL = """
        CREATE TABLE IF NOT EXISTS user_set_progress (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            set_id INTEGER NOT NULL REFERENCES flashcard_sets(id) ON DELETE CASCADE,
            last_reviewed_at TEXT,
            total_attempts INTEGER DEFAULT 0,
            correct_attempts INTEGER DEFAULT 0,
            avg_difficulty REAL DEFAULT 0.0,
            cards_due_today INTEGER DEFAULT 0,
            cards_due_total INTEGER DEFAULT 0,
            avg_time_taken_flashcardReview REAL DEFAULT 0.0,
            avg_time_taken_quiz REAL DEFAULT 0.0,
            avg_time_taken_blocks REAL DEFAULT 0.0,
            avg_time_taken_memoryMaze REAL DEFAULT 0.0,
            sessions_count_flashcardReview INTEGER DEFAULT 0,
            sessions_count_quiz INTEGER DEFAULT 0,
            sessions_count_blocks INTEGER DEFAULT 0,
            sessions_count_memory_maze INTEGER DEFAULT 0,
            UNIQUE(user_id, set_id)
        );
        """
        try exec(db: db, sql: createUserSetProgressSQL)

        // Helpful indexes for user_set_progress
        try exec(db: db, sql: "CREATE INDEX IF NOT EXISTS idx_user_set_progress_user ON user_set_progress(user_id);")
        try exec(db: db, sql: "CREATE INDEX IF NOT EXISTS idx_user_set_progress_set ON user_set_progress(set_id);")

        // Helpful indexes for flashcards and user progress
        try exec(db: db, sql: "CREATE INDEX IF NOT EXISTS idx_flashcards_set_id ON flashcards(set_id);")
        try exec(db: db, sql: "CREATE INDEX IF NOT EXISTS idx_progress_user ON user_flashcard_progress(user_id);")
        try exec(db: db, sql: "CREATE INDEX IF NOT EXISTS idx_progress_flashcard ON user_flashcard_progress(flashcard_id);")
        try exec(db: db, sql: "CREATE INDEX IF NOT EXISTS idx_progress_user_flashcard ON user_flashcard_progress(user_id, flashcard_id);")

        try seedInitialData(db: db)
        try seedFlashcardDemo(db: db)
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

    // Return the smallest positive integer not currently used in the `id` column of the given table.
    public static func nextAvailableId(db: OpaquePointer?, table: String) -> Int64? {
        guard let db = db else { return nil }
        // Note: table name is interpolated; callers must pass trusted table names.
        let sql = "SELECT id FROM \(table) ORDER BY id ASC;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) != SQLITE_OK {
            return nil
        }
        defer { sqlite3_finalize(stmt) }
        var expected: Int64 = 1
        while sqlite3_step(stmt) == SQLITE_ROW {
            let current = sqlite3_column_int64(stmt, 0)
            if current > expected { break }
            if current == expected { expected += 1 }
            // if current < expected, continue scanning
        }
        return expected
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
        let nextId = nextAvailableId(db: db, table: "users") ?? 1
        var stmt: OpaquePointer? = nil
        let insertUserSQL = "INSERT OR IGNORE INTO users (id, username, password) VALUES (?,?,?);"
        if sqlite3_prepare_v2(db, insertUserSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, nextId)
            sqlite3_bind_text(stmt, 2, ("u1" as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, ("p1" as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }

        try ensureUserFolderExists(username: "u1")
    }

    // insert a dummy flashcard and progress row for verification
    private static func seedFlashcardDemo(db: OpaquePointer?) throws {
        guard let db = db else { return }

        // If we already have flashcards, just report and return
        var countStmt: OpaquePointer? = nil
        var existingCount: Int64 = 0
        if sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM flashcards;", -1, &countStmt, nil) == SQLITE_OK {
            if sqlite3_step(countStmt) == SQLITE_ROW {
                existingCount = sqlite3_column_int64(countStmt, 0)
            }
            sqlite3_finalize(countStmt)
        }
        if existingCount > 0 {
            print("[DatabaseManager] Flashcard tables ready. Existing flashcards count: \(existingCount)")
            return
        }

        // Ensure we have a user id (seed user 'u1' should already exist)
        var userId: Int64 = 0
        var stmt: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, "SELECT id FROM users WHERE username=? LIMIT 1;", -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, ("u1" as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if sqlite3_step(stmt) == SQLITE_ROW {
                userId = sqlite3_column_int64(stmt, 0)
            }
            sqlite3_finalize(stmt)
        }
        if userId == 0 {
            try exec(db: db, sql: "INSERT OR IGNORE INTO users (username, password) VALUES ('u1','p1');")
            if sqlite3_prepare_v2(db, "SELECT id FROM users WHERE username='u1' LIMIT 1;", -1, &stmt, nil) == SQLITE_OK {
                if sqlite3_step(stmt) == SQLITE_ROW {
                    userId = sqlite3_column_int64(stmt, 0)
                }
                sqlite3_finalize(stmt)
            }
        }

        // Ensure we have a flashcard set id for this user
        var setId: Int64 = 0
        if sqlite3_prepare_v2(db, "SELECT id FROM flashcard_sets WHERE user_id=? LIMIT 1;", -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, userId)
            if sqlite3_step(stmt) == SQLITE_ROW {
                setId = sqlite3_column_int64(stmt, 0)
            }
            sqlite3_finalize(stmt)
        }
        if setId == 0 {
            let filePath = userFolderURL(username: "u1").appendingPathComponent("Sample Set").appendingPathExtension("json").path
            let nextSetId = nextAvailableId(db: db, table: "flashcard_sets") ?? 1
            let insertSetSQL = "INSERT INTO flashcard_sets (id, user_id, folder_id, name, file_path) VALUES (?,?,?,?,?);"
            var ins: OpaquePointer? = nil
            if sqlite3_prepare_v2(db, insertSetSQL, -1, &ins, nil) == SQLITE_OK {
                sqlite3_bind_int64(ins, 1, nextSetId)
                sqlite3_bind_int64(ins, 2, userId)
                sqlite3_bind_null(ins, 3)
                sqlite3_bind_text(ins, 4, ("Sample Set" as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(ins, 5, (filePath as NSString).utf8String, -1, SQLITE_TRANSIENT)
                _ = sqlite3_step(ins)
                sqlite3_finalize(ins)
                setId = nextSetId
            }
        }

        // Insert a dummy flashcard
        let nextFlashId = nextAvailableId(db: db, table: "flashcards") ?? 1
        let insertFlashSQL = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
        var flashStmt: OpaquePointer? = nil
        var flashcardId: Int64 = 0
        if sqlite3_prepare_v2(db, insertFlashSQL, -1, &flashStmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(flashStmt, 1, nextFlashId)
            sqlite3_bind_int64(flashStmt, 2, setId)
            sqlite3_bind_text(flashStmt, 3, ("Dummy term" as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(flashStmt, 4, ("Dummy definition" as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if sqlite3_step(flashStmt) == SQLITE_DONE {
                flashcardId = nextFlashId
            }
            sqlite3_finalize(flashStmt)
        }

        // Insert a corresponding progress row with defaults
        let nextProgId = nextAvailableId(db: db, table: "user_flashcard_progress") ?? 1
        let insertProgSQL = "INSERT INTO user_flashcard_progress (id, user_id, flashcard_id) VALUES (?,?,?);"
        var progStmt: OpaquePointer? = nil
        var progressId: Int64 = 0
        if sqlite3_prepare_v2(db, insertProgSQL, -1, &progStmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(progStmt, 1, nextProgId)
            sqlite3_bind_int64(progStmt, 2, userId)
            sqlite3_bind_int64(progStmt, 3, flashcardId)
            if sqlite3_step(progStmt) == SQLITE_DONE {
                progressId = nextProgId
            }
            sqlite3_finalize(progStmt)
        }

        print("[DatabaseManager] Inserted dummy flashcard id=\(flashcardId) and progress id=\(progressId) (user_id=\(userId), set_id=\(setId))")
    }
}

