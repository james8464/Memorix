import Foundation
import SQLite3

// provide SQLITE_TRANSIENT for Swift SQLite3 bindings
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public enum DatabaseManager
{
    private static let requiredDirectoryPath = 
    "/Users/james/Library/Containers/James.Memorix/Data/Library/Application Support/Memorix"

    private static let databaseFileName = 
    "memorix.sqlite"

    // getters/setters (computed properties & helpers)
    public static var databaseURL: URL
    {
        URL(fileURLWithPath: requiredDirectoryPath, isDirectory: true)
            .appendingPathComponent(databaseFileName, conformingTo: .database)
    }

    public static var baseAppSupportURL: URL
    {
        URL(
            fileURLWithPath: 
            "/Users/james/Library/Containers/James.Memorix/Data/Library/Application Support",
            isDirectory: true
        )
        .appendingPathComponent("Memorix", isDirectory: true)
    }

    public static var appDataURL: URL
    {
        URL(
            fileURLWithPath: 
            "/Users/james/Library/Containers/James.Memorix/Data/Library/Application Support",
            isDirectory: true
        )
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

        let _dirURL = URL(
            fileURLWithPath: requiredDirectoryPath,
            isDirectory: true
        )
        try createDirectoryIfNeeded(at: _dirURL)

        let _dbURL = databaseURL
        if !FileManager.default.fileExists(atPath: _dbURL.path)
        {
            try createEmptySQLiteDatabase(at: _dbURL)
        }

        try initializeSchema(at: _dbURL)

        return _dbURL
    }

    // ensure the base application support folder exists
    @discardableResult
    public static func ensureBaseFolderExists() throws -> URL
    {
        let _baseURL = baseAppSupportURL
        try createDirectoryIfNeeded(at: _baseURL)
        return _baseURL
    }

    // ensure the appData folder exists
    @discardableResult
    public static func ensureAppDataFolderExists() throws -> URL
    {
        let _url = appDataURL
        try createDirectoryIfNeeded(at: _url)
        return _url
    }

    // ensure a user's folder exists and return its url
    @discardableResult
    public static func ensureUserFolderExists(username: String) throws -> URL
    {
        try ensureAppDataFolderExists()
        let _url = userFolderURL(username: username)
        try createDirectoryIfNeeded(at: _url)
        
        // Create default userSettings.json file if it doesn't exist
        let settingsFileURL = _url.appendingPathComponent("userSettings.json")
        if !FileManager.default.fileExists(atPath: settingsFileURL.path) {
            try createDefaultUserSettings(at: settingsFileURL)
        }
        
        return _url
    }
    
    // creates a default userSettings.json file with default values
    private static func createDefaultUserSettings(at url: URL) throws {
        let defaultSettings = UserSettings()
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        let data = try encoder.encode(defaultSettings)
        try data.write(to: url)
    }

    // ensure a nested folder path exists under a user's folder
    @discardableResult
    public static func ensureFolderPathExists(
        username: String,
        relativePath: [String]
    ) throws -> URL
    {
        var _url = try ensureUserFolderExists(username: username)
        for _component in relativePath
        {
            _url.appendPathComponent(_component, isDirectory: true)
            try createDirectoryIfNeeded(at: _url)
        }
        return _url
    }

    // build a file url for a flashcard set under a user's folder
    public static func flashcardSetFileURL(
        username: String,
        relativePath: [String] = [],
        setName: String,
        fileExtension: String = "json"
    ) throws -> URL
    {
        let _folderURL = try ensureFolderPathExists(
            username: username,
            relativePath: relativePath
        )
        return _folderURL
            .appendingPathComponent(setName)
            .appendingPathExtension(fileExtension)
    }

    // create a directory if it does not already exist
    private static func createDirectoryIfNeeded(at url: URL) throws
    {
        var _isDir: ObjCBool = false
        let _exists = FileManager.default.fileExists(
            atPath: url.path,
            isDirectory: &_isDir
        )
        if _exists
        {
            if _isDir.boolValue
            {
                return
            }
            throw NSError(
                domain: "DatabaseManager",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey: 
                    "A file exists where the database directory should be: \(url.path)"
                ]
            )
        }
        try FileManager.default.createDirectory(
            at: url,
            withIntermediateDirectories: true
        )
    }

    // create an empty sqlite database at a url
    private static func createEmptySQLiteDatabase(at url: URL) throws
    {
        var _db: OpaquePointer?
        let _result = sqlite3_open(url.path, &_db)
        if _result != SQLITE_OK
        {
            let _message = String(cString: sqlite3_errstr(Int32(_result)))
            throw NSError(
                domain: "DatabaseManager",
                code: Int(_result),
                userInfo: [
                    NSLocalizedDescriptionKey: 
                    "Failed to create/open database: \(_message)"
                ]
            )
        }
        if let _db
        {
            sqlite3_close(_db)
        }
    }

    // initialise database schema if needed
    private static func initializeSchema(at url: URL) throws
    {
        var _db: OpaquePointer?
        if sqlite3_open(url.path, &_db) != SQLITE_OK
        {
            let _message = String(cString: sqlite3_errmsg(_db))
            throw NSError(
                domain: "DatabaseManager",
                code: 2,
                userInfo: [
                    NSLocalizedDescriptionKey: 
                    "Failed to open database for schema initialisation: \(_message)"
                ]
            )
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }

        try exec(db: _db, sql: "PRAGMA foreign_keys = ON;")

        let _createUsersSQL = 
        """
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT NOT NULL UNIQUE,
            password TEXT NOT NULL,
            created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
            updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
        );
        """
        try exec(db: _db, sql: _createUsersSQL)

        // new schema: folders and flashcard_sets tables
        let _createFoldersSQL = 
        """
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
        try exec(db: _db, sql: _createFoldersSQL)

        let _createFlashcardSetsSQL = 
        """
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
        try exec(db: _db, sql: _createFlashcardSetsSQL)

        // helpful indexes for lookups
        try exec(
            db: _db,
            sql: "CREATE INDEX IF NOT EXISTS idx_folders_user_parent ON folders(user_id, parent_id);"
        )
        try exec(
            db: _db,
            sql: "CREATE INDEX IF NOT EXISTS idx_sets_user_folder ON flashcard_sets(user_id, folder_id);"
        )

        // new schema: persistent graph-based search index
        let _createSearchNodesSQL = 
        """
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
        try exec(db: _db, sql: _createSearchNodesSQL)

        let _createSearchEdgesSQL = 
        """
        CREATE TABLE IF NOT EXISTS search_edges (
            parent_id INTEGER NOT NULL REFERENCES search_nodes(id) ON DELETE CASCADE,
            child_id INTEGER NOT NULL REFERENCES search_nodes(id) ON DELETE CASCADE,
            PRIMARY KEY (parent_id, child_id)
        );
        """
        try exec(db: _db, sql: _createSearchEdgesSQL)

        // new schema: flashcards and user progress tables
        let _createFlashcardsSQL = 
        """
        CREATE TABLE IF NOT EXISTS flashcards (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            set_id INTEGER NOT NULL REFERENCES flashcard_sets(id) ON DELETE CASCADE,
            term TEXT NOT NULL,
            definition TEXT NOT NULL,
            created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
            updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
        );
        """
        try exec(db: _db, sql: _createFlashcardsSQL)

        let _createUserFlashcardProgressSQL = 
        """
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
        try exec(db: _db, sql: _createUserFlashcardProgressSQL)

        // new schema: aggregated per-(user,set) progress table
        let _createUserSetProgressSQL = 
        """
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
            avg_time_taken_TicTacToe REAL DEFAULT 0.0,
            sessions_count_flashcardReview INTEGER DEFAULT 0,
            sessions_count_quiz INTEGER DEFAULT 0,
            sessions_count_blocks INTEGER DEFAULT 0,
            sessions_count_memory_maze INTEGER DEFAULT 0,
            sessions_count_TicTacToe INTEGER DEFAULT 0,
            UNIQUE(user_id, set_id)
        );
        """
        try exec(db: _db, sql: _createUserSetProgressSQL)

        // helpful indexes for user_set_progress
        try exec(
            db: _db,
            sql: "CREATE INDEX IF NOT EXISTS idx_user_set_progress_user ON user_set_progress(user_id);"
        )
        try exec(
            db: _db,
            sql: "CREATE INDEX IF NOT EXISTS idx_user_set_progress_set ON user_set_progress(set_id);"
        )

        // helpful indexes for flashcards and user progress
        try exec(
            db: _db,
            sql: "CREATE INDEX IF NOT EXISTS idx_flashcards_set_id ON flashcards(set_id);"
        )
        try exec(
            db: _db,
            sql: "CREATE INDEX IF NOT EXISTS idx_progress_user ON user_flashcard_progress(user_id);"
        )
        try exec(
            db: _db,
            sql: "CREATE INDEX IF NOT EXISTS idx_progress_flashcard ON user_flashcard_progress(flashcard_id);"
        )
        try exec(
            db: _db,
            sql: "CREATE INDEX IF NOT EXISTS idx_progress_user_flashcard ON user_flashcard_progress(user_id, flashcard_id);"
        )

        try seedInitialData(db: _db)
        try syncUserFoldersWithDatabase(db: _db)
    }

    // execute a sql statement or throw an error
    private static func exec(db: OpaquePointer?, sql: String) throws
    {
        var _errMsg: UnsafeMutablePointer<Int8>? = nil
        let _rc = sqlite3_exec(db, sql, nil, nil, &_errMsg)
        if _rc != SQLITE_OK
        {
            let _message = _errMsg
                .flatMap { String(cString: $0) } 
                ?? String(cString: sqlite3_errmsg(db))
            sqlite3_free(_errMsg)
            throw NSError(
                domain: "DatabaseManager",
                code: Int(_rc),
                userInfo: [
                    NSLocalizedDescriptionKey: 
                    "SQL error: \(_message) | SQL: \(sql)"
                ]
            )
        }
    }

    // return the smallest positive integer not currently used in the id column of the given table
    public static func nextAvailableId(db: OpaquePointer?, table: String) -> Int64?
    {
        guard let db = db else { return nil }
        let _sql = "SELECT id FROM \(table) ORDER BY id ASC;"
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) != SQLITE_OK
        {
            return nil
        }
        defer { sqlite3_finalize(_stmt) }
        var _expected: Int64 = 1
        while sqlite3_step(_stmt) == SQLITE_ROW
        {
            let _current = sqlite3_column_int64(_stmt, 0)
            if _current > _expected { break }
            if _current == _expected { _expected += 1 }
        }
        return _expected
    }

    // ensure each user has a corresponding folder on disk
    private static func syncUserFoldersWithDatabase(db: OpaquePointer?) throws
    {
        let _query = "SELECT username FROM users;"
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, _query, -1, &_stmt, nil) != SQLITE_OK
        {
            let _message = String(cString: sqlite3_errmsg(db))
            throw NSError(
                domain: "DatabaseManager",
                code: 3,
                userInfo: [
                    NSLocalizedDescriptionKey: 
                    "Failed to prepare user query: \(_message)"
                ]
            )
        }
        defer
        {
            if let _stmt
            {
                sqlite3_finalize(_stmt)
            }
        }

        while sqlite3_step(_stmt) == SQLITE_ROW
        {
            if let _cString = sqlite3_column_text(_stmt, 0)
            {
                let _username = String(cString: _cString)
                try ensureUserFolderExists(username: _username)
            }
        }
    }

    // insert a seed user and ensure their folder exists
    private static func seedInitialData(db: OpaquePointer?) throws
    {
        let _nextId = nextAvailableId(db: db, table: "users") ?? 1
        var _stmt: OpaquePointer? = nil
        let _insertUserSQL = 
        "INSERT OR IGNORE INTO users (id, username, password) VALUES (?,?,?);"
        if sqlite3_prepare_v2(db, _insertUserSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, _nextId)
            sqlite3_bind_text(
                _stmt,
                2,
                ("u1" as NSString).utf8String,
                -1,
                SQLITE_TRANSIENT
            )
            // store a salted hash instead of plaintext (format: "<base64Salt>:<hexHash>")
            let _seededHash = PasswordHash.hash(password: "p1")
            sqlite3_bind_text(
                _stmt,
                3,
                (_seededHash as NSString).utf8String,
                -1,
                SQLITE_TRANSIENT
            )
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }

        try ensureUserFolderExists(username: "u1")
    }
}
