import Foundation
import SQLite

public enum DatabaseManager
{
    // prevents database locking
    public static let databaseQueue = DispatchQueue(label: "com.memorix.database", qos: .userInitiated)

    // app support base path
    private static let requiredDirectoryPath = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!.appendingPathComponent("Memorix").path

    // file name for the database itself
    private static let databaseFileName = "memorix.sqlite"

    public static var databaseURL: URL
    {
        // path to the file which contains the database in the user's device
        return URL(fileURLWithPath: requiredDirectoryPath, isDirectory: true).appendingPathComponent(databaseFileName, conformingTo: .database)
    }


    public static var baseAppSupportURL: URL
    {
        // path to the file which contains the base memorix folder
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!.appendingPathComponent("Memorix", isDirectory: true)
    }

    public static var appDataURL: URL
    {
        // path to the user files folder (AppData)
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!.appendingPathComponent("appData", isDirectory: true)
    }


    // handles
    public static func userFolderURL(username: String) -> URL
    {
        // path to a specific user's folder in AppData
        appDataURL.appendingPathComponent(username, isDirectory: true)
    }


    @discardableResult
    public static func checkIfDatabaseExists() throws -> URL
    {
        // base folders on disk
        try checkIfBaseFolderExists()
        try checkIfAppDataFolderExists()

        // checks database folder path
        let _dirURL = URL(fileURLWithPath: requiredDirectoryPath, isDirectory: true)
        try createDirectoryIfNeeded(at: _dirURL)

        // file location of the database
        let _URLOfDatabase = databaseURL
        if !FileOperations.fileExists(at: _URLOfDatabase)
        {
            // creates empty sqlite file for the database
            try createDatabase(at: _URLOfDatabase)
        }


        try initialiseSchema(at: _URLOfDatabase)

        return _URLOfDatabase
    }

    @discardableResult
    public static func checkIfBaseFolderExists() throws -> URL
    {
        // memorix app support folder
        let _baseURL = baseAppSupportURL
        try createDirectoryIfNeeded(at: _baseURL)
        return _baseURL
    }

    @discardableResult
    public static func checkIfAppDataFolderExists() throws -> URL
    {
        // appData folder
        let _url = appDataURL
        try createDirectoryIfNeeded(at: _url)
        return _url
    }

    @discardableResult
    public static func checkIfUserFolderExists(username: String) throws -> URL
    {
        // ensures appData exists
        try checkIfAppDataFolderExists()
        let _url = userFolderURL(username: username)
        try createDirectoryIfNeeded(at: _url)

        // default settings file
        let _settingsFileURL = _url.appendingPathComponent("userSettings.json")
        if !FileOperations.fileExists(at: _settingsFileURL)
        {
            try createDefaultUserSettings(at: _settingsFileURL)
        }

        return _url
    }


    // handles
    private static func createDefaultUserSettings(at url: URL) throws
    {
        // default settings object
        let _defaultSettings = UserSettings()
        let _encoder = JSONEncoder()
        _encoder.outputFormatting = .prettyPrinted
        let _data = try _encoder.encode(_defaultSettings)
        // writes json file
        try _data.write(to: url)
    }

    @discardableResult
    public static func checkIfFolderPathExists(username: String, relativePath: [String]) throws -> URL
    {
        // starts from user folder
        var _url = try checkIfUserFolderExists(username: username)
        for _component in relativePath
        {
            // steps down folders
            _url.appendPathComponent(_component, isDirectory: true)
            try createDirectoryIfNeeded(at: _url)
        }
        return _url
    }


    // handles
    public static func flashcardSetFileURL(username: String, relativePath: [String] = [], setName: String, fileExtension: String = "json") throws -> URL
    {
        // ensures parent folders exist
        let _folderURL = try checkIfFolderPathExists(username: username, relativePath: relativePath)
        // final file url
        return _folderURL.appendingPathComponent(setName).appendingPathExtension(fileExtension)
    }

    // handles
    private static func createDirectoryIfNeeded(at url: URL) throws
    {
        // avoids hitting file system twice
        let _exists = FileOperations.fileExists(at: url)
        if _exists
        {
            var _isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &_isDir) && _isDir.boolValue
            {
                // already a folder
                return
            }
            // file where folder should be
            throw NSError(domain: "DatabaseManager", code: 1, userInfo: [NSLocalizedDescriptionKey: "A file exists where the database directory should be: \(url.path)"])
        }
        // creates folder if missing
        try FileOperations.createDirectoryIfNeeded(at: url)
    }

    // handles
    private static func createDatabase(at url: URL) throws
    {
        do
        {
            // triggers sqlite file creation
            _ = try Connection(url.path)
        }
        catch
        {
            // bubbles up as app error
            throw NSError(domain: "DatabaseManager", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create/open database: \(error.localizedDescription)"])
        }
    }

    // handles
    private static func initialiseSchema(at url: URL) throws
    {
        let _database = try Connection(url.path)

        try runSQLQuery(database: _database, sql: "PRAGMA foreign_keys = ON;")

        // table: users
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

        try runSQLQuery(database: _database, sql: _createUsersSQL)

        // table: folders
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

        try runSQLQuery(database: _database, sql: _createFoldersSQL)

        // table: flashcard_sets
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

        try runSQLQuery(database: _database, sql: _createFlashcardSetsSQL)

        // indexes for folder and set lookups
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_folders_user_parent ON folders(user_id, parent_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_sets_user_folder ON flashcard_sets(user_id, folder_id);")

        // table: search_nodes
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

        try runSQLQuery(database: _database, sql: _createSearchNodesSQL)

        // table: search_edges
        let _createSearchEdgesSQL =
            """
            CREATE TABLE IF NOT EXISTS search_edges (
                parent_id INTEGER NOT NULL REFERENCES search_nodes(id) ON DELETE CASCADE,
                child_id INTEGER NOT NULL REFERENCES search_nodes(id) ON DELETE CASCADE,
                PRIMARY KEY (parent_id, child_id)
            );

            """

        try runSQLQuery(database: _database, sql: _createSearchEdgesSQL)

        // table: flashcards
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

        try runSQLQuery(database: _database, sql: _createFlashcardsSQL)

        // table: flashcard_progress
        let _createUserFlashcardProgressSQL =
            """
            CREATE TABLE IF NOT EXISTS flashcard_progress (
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

        try runSQLQuery(database: _database, sql: _createUserFlashcardProgressSQL)

        // table: set_progress
        let _createUserSetProgressSQL =
            """
            CREATE TABLE IF NOT EXISTS set_progress (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                set_id INTEGER NOT NULL REFERENCES flashcard_sets(id) ON DELETE CASCADE,
                last_reviewed_at TEXT,
                total_attempts INTEGER DEFAULT 0,
                correct_attempts INTEGER DEFAULT 0,
                avg_difficulty REAL DEFAULT 0.0,
                cards_due_today INTEGER DEFAULT 0,
                avg_time_taken_flashcardReview REAL DEFAULT 0.0,
                avg_time_taken_quiz REAL DEFAULT 0.0,
                user_theta REAL DEFAULT 0.0,
                avg_time_taken_blocks REAL DEFAULT 0.0,
                avg_time_taken_ML REAL DEFAULT 0.0,
                avg_time_taken_TicTacToe REAL DEFAULT 0.0,
                sessions_count_flashcardReview INTEGER DEFAULT 0,
                sessions_count_quiz INTEGER DEFAULT 0,
                sessions_count_blocks INTEGER DEFAULT 0,
                sessions_count_ML INTEGER DEFAULT 0,
                sessions_count_TicTacToe INTEGER DEFAULT 0,
                UNIQUE(user_id, set_id)
            );

            """

        try runSQLQuery(database: _database, sql: _createUserSetProgressSQL)

        // indexes for progress lookups
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_set_progress_user ON set_progress(user_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_set_progress_set ON set_progress(set_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_flashcards_set_id ON flashcards(set_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_progress_user ON flashcard_progress(user_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_progress_flashcard ON flashcard_progress(flashcard_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_progress_user_flashcard ON flashcard_progress(user_id, flashcard_id);")

        // table: ladder_sessions
        let _createLadderSessionsSQL =
            """
            CREATE TABLE IF NOT EXISTS ladder_sessions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                set_id INTEGER NOT NULL REFERENCES flashcard_sets(id) ON DELETE CASCADE,
                started_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
                ended_at TEXT,
                total_rounds INTEGER DEFAULT 0,
                highest_level_reached INTEGER DEFAULT 1,
                total_score REAL DEFAULT 0.0
            );

            """

        try runSQLQuery(database: _database, sql: _createLadderSessionsSQL)

        // table: ladder_rounds
        let _createLadderRoundsSQL =
            """
            CREATE TABLE IF NOT EXISTS ladder_rounds (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                session_id INTEGER NOT NULL REFERENCES ladder_sessions(id) ON DELETE CASCADE,
                level INTEGER NOT NULL,
                started_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
                ended_at TEXT,
                accuracy REAL DEFAULT 0.0,
                avg_response_time_seconds REAL DEFAULT 0.0,
                cards_answered INTEGER DEFAULT 0,
                cards_correct INTEGER DEFAULT 0,
                result TEXT DEFAULT 'hold'
            );

            """

        try runSQLQuery(database: _database, sql: _createLadderRoundsSQL)

        var _hasLevel = false
        var _hasRung = false
        let _pragmaSQL =
            """
            PRAGMA table_info(ladder_rounds);

            """

        for _row in try _database.prepare(_pragmaSQL)
        {
            // reads ladder_rounds column names
            if let _columnName = _row[1] as? String
            {
                if _columnName == "level"
                {
                    _hasLevel = true
                }
                if _columnName == "rung"
                {
                    _hasRung = true
                }
            }
        }

        if !_hasLevel
        {
            try runSQLQuery(database: _database, sql: "ALTER TABLE ladder_rounds ADD COLUMN level INTEGER;")
            if _hasRung
            {
                try runSQLQuery(database: _database, sql: "UPDATE ladder_rounds SET level = rung WHERE level IS NULL;")
            }
            else
            {
                // fills missing level values
                try runSQLQuery(database: _database, sql: "UPDATE ladder_rounds SET level = 1 WHERE level IS NULL;")
            }
        }

        // table: ladder_round_items
        let _createLadderRoundItemsSQL =
            """
            CREATE TABLE IF NOT EXISTS ladder_round_items (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                round_id INTEGER NOT NULL REFERENCES ladder_rounds(id) ON DELETE CASCADE,
                flashcard_id INTEGER REFERENCES flashcards(id) ON DELETE SET NULL,
                response_time_seconds REAL DEFAULT 0.0,
                is_correct INTEGER DEFAULT 0,
                difficulty REAL DEFAULT 0.0,
                sm2_quality_q INTEGER DEFAULT 0,
                submitted_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
            );

            """

        try runSQLQuery(database: _database, sql: _createLadderRoundItemsSQL)

        // indexes for ladder lookups
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_ladder_sessions_user ON ladder_sessions(user_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_ladder_sessions_set ON ladder_sessions(set_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_ladder_rounds_session ON ladder_rounds(session_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_ladder_round_items_round ON ladder_round_items(round_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_ladder_round_items_flashcard ON ladder_round_items(flashcard_id);")

        // table: ttt_sessions
        let _createTTTSessionsSQL =
            """
            CREATE TABLE IF NOT EXISTS ttt_sessions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                set_id INTEGER NOT NULL REFERENCES flashcard_sets(id) ON DELETE CASCADE,
                started_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
                ended_at TEXT,
                total_games INTEGER DEFAULT 0,
                last_ai_depth INTEGER,
                last_ai_tau REAL
            );

            """

        try runSQLQuery(database: _database, sql: _createTTTSessionsSQL)

        // table: ttt_games
        let _createTTTGamesSQL =
            """
            CREATE TABLE IF NOT EXISTS ttt_games (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                session_id INTEGER NOT NULL REFERENCES ttt_sessions(id) ON DELETE CASCADE,
                started_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
                ended_at TEXT,
                result TEXT NOT NULL CHECK (result IN ('win','loss','draw')),
                ai_depth INTEGER NOT NULL,
                ai_tau REAL NOT NULL,
                human_accuracy REAL,
                avg_q_time REAL,
                moves_total INTEGER,
                remediation_count INTEGER DEFAULT 0
            );

            """

        try runSQLQuery(database: _database, sql: _createTTTGamesSQL)

        // indexes for tic tac toe lookups
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_ttt_sessions_user ON ttt_sessions(user_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_ttt_sessions_set ON ttt_sessions(set_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_ttt_games_session ON ttt_games(session_id);")

        // table: blocks_sessions
        let _createBlocksSessionsSQL =
            """
            CREATE TABLE IF NOT EXISTS blocks_sessions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                set_id INTEGER NOT NULL REFERENCES flashcard_sets(id) ON DELETE CASCADE,
                started_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
                ended_at TEXT,
                score INTEGER DEFAULT 0,
                blocks_placed INTEGER DEFAULT 0,
                lines_cleared INTEGER DEFAULT 0,
                hints_used INTEGER DEFAULT 0,
                questions_correct INTEGER DEFAULT 0,
                questions_total INTEGER DEFAULT 0,
                placement_data TEXT
            );

            """

        try runSQLQuery(database: _database, sql: _createBlocksSessionsSQL)

        // indexes for blocks lookups
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_blocks_sessions_user ON blocks_sessions(user_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_blocks_sessions_set ON blocks_sessions(set_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_blocks_sessions_score ON blocks_sessions(user_id, set_id, score);")

        var _hasHintsUsed = false
        var _hasQuestionsCorrect = false
        var _hasQuestionsTotal = false
        var _hasPlacementData = false

        // checks blocks_sessions columns
        let _blocksPragmaSQL =
            """
            PRAGMA table_info(blocks_sessions);

            """

        for _row in try _database.prepare(_blocksPragmaSQL)
        {
            if let _columnName = _row[1] as? String
            {
                if _columnName == "hints_used"
                {
                    _hasHintsUsed = true
                }
                if _columnName == "questions_correct"
                {
                    _hasQuestionsCorrect = true
                }
                if _columnName == "questions_total"
                {
                    _hasQuestionsTotal = true
                }
                if _columnName == "placement_data"
                {
                    _hasPlacementData = true
                }
            }
        }

        if !_hasHintsUsed
        {
            try runSQLQuery(database: _database, sql: "ALTER TABLE blocks_sessions ADD COLUMN hints_used INTEGER DEFAULT 0;")
        }
        if !_hasQuestionsCorrect
        {
            try runSQLQuery(database: _database, sql: "ALTER TABLE blocks_sessions ADD COLUMN questions_correct INTEGER DEFAULT 0;")
        }
        if !_hasQuestionsTotal
        {
            try runSQLQuery(database: _database, sql: "ALTER TABLE blocks_sessions ADD COLUMN questions_total INTEGER DEFAULT 0;")
        }
        if !_hasPlacementData
        {
            try runSQLQuery(database: _database, sql: "ALTER TABLE blocks_sessions ADD COLUMN placement_data TEXT;")
        }

        // table: quiz_sessions
        let _createQuizSessionsSQL =
            """
            CREATE TABLE IF NOT EXISTS quiz_sessions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                set_id INTEGER NOT NULL REFERENCES flashcard_sets(id) ON DELETE CASCADE,
                started_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
                ended_at TEXT,
                duration_sec INTEGER,
                questions_total INTEGER NOT NULL DEFAULT 0,
                questions_correct INTEGER NOT NULL DEFAULT 0,
                mode TEXT NOT NULL DEFAULT 'multiple_choice',
                almost_accepted INTEGER NOT NULL DEFAULT 0,
                typed_answers INTEGER NOT NULL DEFAULT 0
            );

            """

        try runSQLQuery(database: _database, sql: _createQuizSessionsSQL)

        // indexes for quiz lookups
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_quiz_sessions_user ON quiz_sessions(user_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_quiz_sessions_set ON quiz_sessions(set_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_quiz_sessions_user_set_started ON quiz_sessions(user_id, set_id, started_at);")

        // table: flashcard_review_sessions
        let _createFRSessionsSQL =
            """
            CREATE TABLE IF NOT EXISTS flashcard_review_sessions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                set_id INTEGER NOT NULL REFERENCES flashcard_sets(id) ON DELETE CASCADE,
                started_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
                ended_at TEXT,
                duration_sec INTEGER,
                cards_reviewed INTEGER NOT NULL DEFAULT 0,
                correct INTEGER NOT NULL DEFAULT 0,
                incorrect INTEGER NOT NULL DEFAULT 0,
                avg_difficulty REAL DEFAULT 0.0,
                scheduled_tomorrow INTEGER NOT NULL DEFAULT 0
            );

            """

        try runSQLQuery(database: _database, sql: _createFRSessionsSQL)

        // indexes for flashcard review lookups
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_fr_sessions_user ON flashcard_review_sessions(user_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_fr_sessions_set ON flashcard_review_sessions(set_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_fr_sessions_user_set_started ON flashcard_review_sessions(user_id, set_id, started_at);")

        // table: achievements
        let _createAchievementsSQL =
            """
            CREATE TABLE IF NOT EXISTS achievements (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                key TEXT NOT NULL UNIQUE,
                title TEXT NOT NULL,
                description TEXT NOT NULL,
                icon TEXT NOT NULL,
                points INTEGER NOT NULL DEFAULT 0,
                category TEXT NOT NULL,
                is_hidden INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
                updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
            );

            """

        try runSQLQuery(database: _database, sql: _createAchievementsSQL)

        // table: user_achievements
        let _createUserAchievementsSQL =
            """
            CREATE TABLE IF NOT EXISTS user_achievements (
                user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                achievement_id INTEGER NOT NULL REFERENCES achievements(id) ON DELETE CASCADE,
                unlocked_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
                PRIMARY KEY (user_id, achievement_id)
            );

            """

        try runSQLQuery(database: _database, sql: _createUserAchievementsSQL)

        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_user_achievements_user ON user_achievements(user_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_user_achievements_ach ON user_achievements(achievement_id);")

        // table: locked_items
        let _createLockedItemsSQL =
            """
            CREATE TABLE IF NOT EXISTS locked_items (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                item_type TEXT NOT NULL CHECK (item_type IN ('set','folder')),
                item_name TEXT NOT NULL,
                password_hash TEXT NOT NULL,
                locked_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
                UNIQUE(user_id, item_type, item_name)
            );

            """

        try runSQLQuery(database: _database, sql: _createLockedItemsSQL)
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_locked_items_user ON locked_items(user_id);")
        try runSQLQuery(database: _database, sql: "CREATE INDEX IF NOT EXISTS idx_locked_items_lookup ON locked_items(user_id, item_type, item_name);")

        try seedAchievements(database: _database)

        try syncWithDatabase(database: _database)
    }

    // handles
    private static func runSQLQuery(database: Connection, sql: String) throws
    {
        do
        {
            try database.run(sql)
        }
        catch
        {
            // adds sql string to error
            throw NSError(domain: "DatabaseManager", code: 1, userInfo: [NSLocalizedDescriptionKey: "SQL error: \(error.localizedDescription) | SQL: \(sql)"])
        }
    }


    // handles
    private static func seedAchievements(database: Connection) throws
    {
        // insert achievement definitions
        let _insertSQL =
            """
            INSERT OR IGNORE INTO achievements (key, title, description, icon, points, category, is_hidden)
            VALUES (?,?,?,?,?,?,?);
            """

        var _achievements: [(String, String, String, String, Int, String, Int)] = []
        _achievements.append(("onboarding.first_login", "First Steps", "log in for the first time", "person.crop.circle.badge.checkmark", 5, "onboarding", 0))
        _achievements.append(("set.first_created", "First Set", "create your first flashcard set", "folder.badge.plus", 5, "onboarding", 0))
        _achievements.append(("review.first_session", "First Review", "complete your first flashcard review session", "rectangle.stack.badge.play", 5, "review", 0))
        _achievements.append(("quiz.first_session", "Pop Quiz", "complete your first quiz session", "doc.on.clipboard.fill", 5, "quiz", 0))
        _achievements.append(("blocks.first_session", "Block Party", "complete your first blocks session", "square.grid.3x3.fill", 5, "blocks", 0))
        _achievements.append(("ml.first_session", "First Climb", "complete your first memory ladder session", "chart.bar.fill", 5, "ladder", 0))
        _achievements.append(("ttt.first_session", "Opening Move", "complete your first tic tac toe session", "gamecontroller.fill", 5, "tictactoe", 0))
        _achievements.append(("review.perfect_100_once", "Perfect Recall", "score 100% accuracy in a review session", "checkmark.seal.fill", 10, "review", 0))
        _achievements.append(("quiz.perfect_100_once", "Quiz Ace", "score 100% accuracy in a quiz", "target", 10, "quiz", 0))
        _achievements.append(("blocks.score_500", "Getting There", "reach a score of 500 in blocks", "star.fill", 10, "blocks", 0))
        _achievements.append(("ml.level_5", "Climber", "reach level 5 in memory ladder", "arrow.up.circle.fill", 10, "ladder", 0))
        _achievements.append(("variety.play_3_modes_day", "Variety Pack", "play three modes in one day", "sparkles", 10, "variety", 0))
        _achievements.append(("time.play_30_min_total", "Half Hour", "play 30 minutes in total", "clock", 5, "time", 0))
        _achievements.append(("time.play_120_min_total", "Marathon", "play 2 hours in total", "clock.badge.checkmark", 10, "time", 0))
        _achievements.append(("streak.3_days", "Getting Warm", "play 3 days in a row", "flame", 10, "streak", 0))
        _achievements.append(("streak.7_days", "One Week", "play 7 days in a row", "flame.fill", 20, "streak", 0))
        _achievements.append(("volume.100_questions", "Century", "answer 100 questions total", "number.circle", 10, "volume", 0))
        _achievements.append(("volume.500_questions", "Five Hundred", "answer 500 questions total", "number.circle.fill", 15, "volume", 0))
        _achievements.append(("volume.1000_questions", "Millennium", "answer 1000 questions total", "sum", 20, "volume", 0))
        _achievements.append(("review.10_sessions", "Review Regular", "complete 10 review sessions", "rectangle.stack", 10, "review", 0))
        _achievements.append(("quiz.10_sessions", "Quiz Regular", "complete 10 quiz sessions", "doc.on.doc", 10, "quiz", 0))
        _achievements.append(("blocks.10_sessions", "Blocks Regular", "complete 10 blocks sessions", "square.grid.2x2", 10, "blocks", 0))
        _achievements.append(("ml.10_sessions", "Ladder Regular", "complete 10 ladder sessions", "barometer", 10, "ladder", 0))
        _achievements.append(("ttt.10_sessions", "Board Regular", "complete 10 tic tac toe sessions", "grid", 10, "tictactoe", 0))

        var _modes: [(prefix: String, title: String, icon: String, category: String)] = []
        _modes.append(("review", "Review", "rectangle.stack", "review"))
        _modes.append(("quiz", "Quiz", "doc.on.clipboard", "quiz"))
        _modes.append(("blocks", "Blocks", "square.grid.3x3", "blocks"))
        _modes.append(("ml", "Ladder", "chart.bar", "ladder"))
        _modes.append(("ttt", "Board", "gamecontroller", "tictactoe"))

        for (_p,_t,_i,_c) in _modes
        {
            for _n in [25,50,100]
            {
                let _key = "\(_p).\(_n)_sessions"
                let _title = "\(_t) \(_n)"
                let _desc = "complete \(_n) \(_t.lowercased()) sessions"
                _achievements.append((_key,_title,_desc,_i,15,_c,0))
            }

            for _pct in [70,80,90]
            {
                let _key = "\(_p).accuracy_\(_pct)"
                let _title = "Sharp \(_pct)%"
                let _desc = "achieve \(_pct)% accuracy in a single \(_t.lowercased())"
                _achievements.append((_key,_title,_desc,"target",15,_c,0))
            }
        }

        for _q in [2000,3000,5000]
        {
            _achievements.append(("volume.\(_q)_questions","\(_q) Club","answer \(_q) questions total","number.circle",20,"volume",0))
        }

        for _m in [300,600,1200]
        {
            _achievements.append(("time.\(_m)_min","Time Spent \(_m/60)h","play \(_m/60) hours in total","clock",20,"time",0))
        }

        for _d in [14,30]
        {
            _achievements.append(("streak.\(_d)_days","Streak \(_d)","play \(_d) days in a row","flame",30,"streak",0))
        }


        for (_k, _t, _d, _i, _p, _c, _h) in _achievements
        {
            try database.run(_insertSQL, _k, _t, _d, _i, _p, _c, _h)
        }
    }


    // find next available id for table
    public static func nextAvailableId(database: Connection?, table: String) -> Int64?
    {
        guard let _database = database
        else
        {
            return nil
        }
        let _sql =
            """
            SELECT id
            FROM \(table)
            ORDER BY id ASC;
            """

        do
        {
            var _expected: Int64 = 1
            for _row in try _database.prepare(_sql)
            {
                if let _current = _row[0] as? Int64
                {
                    if _current > _expected
                    {
                        break
                    }
                    if _current == _expected
                    {
                        _expected += 1
                    }
                }
            }
            return _expected
        }
        catch
        {
            return nil
        }
    }

    // ensures user folders exist in database and in user's device folder system
    private static func syncWithDatabase(database: Connection) throws
    {
        let _query =
            """
            SELECT username
            FROM users;
            """

        for _row in try database.prepare(_query)
        {
            if let _username = _row[0] as? String
            {
                try checkIfUserFolderExists(username: _username)
            }
        }
    }

}
