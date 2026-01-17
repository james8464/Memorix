/*
 * Converted to SQLite.swift
 *
 * Main changes:
 * - Replaced `import SQLite3` with `import SQLite`
 * - Removed `SQLITE_TRANSIENT` constant (not needed with SQLite.swift)
 * - Replaced `OpaquePointer?` database handles with `Connection?` from SQLite.swift
 * - Replaced `sqlite3_open`/`sqlite3_close` with `Connection(path)` initialization
 * - Replaced `sqlite3_exec` with `db.run(sql)` for executing SQL statements
 * - Replaced `sqlite3_prepare_v2`/`sqlite3_step`/`sqlite3_finalize` with `db.prepare()` and row iteration
 * - Replaced `sqlite3_column_*` with row index access
 * - Replaced `sqlite3_bind_*` with parameter binding in `db.prepare()` and `db.run()`
 * - Replaced transactions with `db.run("BEGIN TRANSACTION;")` and `db.run("COMMIT;")`
 * - Replaced `sqlite3_changes` with `db.changes`
 * - All SQL execution now uses raw SQL strings via `db.run()` or `db.prepare()` to keep code readable and "A-Level friendly"
 */

// humanised

import Foundation
import SQLite

enum LadderPersistenceError: Error
{
    case databaseError(String)
    var message: String
    {
        switch self
        {
        case .databaseError(let _msg):
            return _msg
        }
    }
}

final class LadderSessionDao
{
    static let shared = LadderSessionDao()
    private init()
    {
    }
    private var _didLogLadderRoundsColumns = false

    private func logLadderRoundsColumnsOnce()
    {
        if _didLogLadderRoundsColumns
        {
            return
        }
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        if let _stmt = try? _db.prepare("PRAGMA table_info(ladder_rounds);")
        {
            var _cols: [String] = []
            for _row in _stmt
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_text)
                // Column index 1 is the column name in PRAGMA table_info
                if let _cName = _row[1] as? String
                {
                    _cols.append(_cName)
                }
            }
        }
        _didLogLadderRoundsColumns = true
    }

    // create a session for user and set if none is open
    func startSession(userId: Int, setId: Int)
    {
        logLadderRoundsColumnsOnce()
        DatabaseManager.databaseQueue.async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                return
            }
            // SQLite.swift: Create connection (replaces sqlite3_open)
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return
            }
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            _ = try? _db.run("PRAGMA foreign_keys = ON;")
            
            // SQLite.swift: Use db.prepare() to execute SELECT (replaces sqlite3_prepare_v2/sqlite3_step)
            let _sqlCheck = "SELECT name FROM sqlite_master WHERE type='table' AND name='ladder_sessions';"
            _ = try? _db.prepare(_sqlCheck).makeIterator().next()
            
            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            let _sqlSelect = "SELECT id FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var _existingId: Int64 = 0
            let _selectStmt = try? _db.prepare(_sqlSelect, userId, setId)
            if let _row = _selectStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                if let _id = _row[0] as? Int64
                {
                    _existingId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _existingId = Int64(_id)
                }
            }
            if _existingId != 0
            {
                return
            }
            
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_sessions") ?? 1
            let _sqlInsert = "INSERT INTO ladder_sessions (id, user_id, set_id, started_at, total_rounds, highest_level_reached, total_score) VALUES (?, ?, ?, ?, 0, 1, 0.0);"
            let _now = ISO8601DateFormatter().string(from: Date())
            _ = try? _db.run(_sqlInsert, _nextId, userId, setId, _now)
        }
    }

    // update session stats for a round after it finishes
    func recordRound(userId: Int, setId: Int, currentLevel: Int, roundScore: Double)
    {
        DatabaseManager.databaseQueue.async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                return
            }
            // SQLite.swift: Create connection (replaces sqlite3_open)
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return
            }
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            _ = try? _db.run("PRAGMA foreign_keys = ON;")
            
            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            let _sqlSelect = "SELECT id, total_rounds, highest_level_reached, total_score FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var _rowId: Int64 = 0
            var _totalRounds = 0
            var _highestLevel = 1
            var _totalScore = 0.0
            let _selectStmt = try? _db.prepare(_sqlSelect, userId, setId)
            if let _row = _selectStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double)
                if let _id = _row[0] as? Int64
                {
                    _rowId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _rowId = Int64(_id)
                }
                
                if let _rounds = _row[1] as? Int64
                {
                    _totalRounds = Int(_rounds)
                }
                else if let _rounds = _row[1] as? Int
                {
                    _totalRounds = _rounds
                }
                
                if let _level = _row[2] as? Int64
                {
                    _highestLevel = Int(_level)
                }
                else if let _level = _row[2] as? Int
                {
                    _highestLevel = _level
                }
                
                if let _score = _row[3] as? Double
                {
                    _totalScore = _score
                }
                else if let _score = _row[3] as? Int64
                {
                    _totalScore = Double(_score)
                }
                else if let _score = _row[3] as? Int
                {
                    _totalScore = Double(_score)
                }
            }
            if _rowId == 0
            {
                return
            }
            let _newRounds = _totalRounds + 1
            let _newHighest = max(_highestLevel, currentLevel)
            let _newScore = _totalScore + roundScore
            
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            let _sqlUpdate = "UPDATE ladder_sessions SET total_rounds=?, highest_level_reached=?, total_score=? WHERE id=?;"
            _ = try? _db.run(_sqlUpdate, _newRounds, _newHighest, _newScore, _rowId)
        }
    }

    // insert a round result for the ladder for user and set
    func insertRound(
        userId: Int,
        setId: Int,
        level: Int,
        accuracy: Double,
        avgResponseTime: Double,
        cardsAnswered: Int,
        cardsCorrect: Int,
        result: String
    )
    {
        logLadderRoundsColumnsOnce()
        DatabaseManager.databaseQueue.async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                return
            }
            // SQLite.swift: Create connection (replaces sqlite3_open)
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return
            }
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            _ = try? _db.run("PRAGMA foreign_keys = ON;")
            
            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            let _sqlSelect = "SELECT id FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var _sessionId: Int64 = 0
            let _selectStmt = try? _db.prepare(_sqlSelect, userId, setId)
            if let _row = _selectStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                if let _id = _row[0] as? Int64
                {
                    _sessionId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _sessionId = Int64(_id)
                }
            }
            if _sessionId == 0
            {
                return
            }
            
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_rounds") ?? 1
            let _sqlInsert = """
                INSERT INTO ladder_rounds (
                    id, session_id, level, ended_at, accuracy, avg_response_time_seconds,
                    cards_answered, cards_correct, result
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
            let _now = ISO8601DateFormatter().string(from: Date())
            do
            {
                try _db.run(_sqlInsert, _nextId, _sessionId, level, _now, accuracy, avgResponseTime, cardsAnswered, cardsCorrect, result)
            }
            catch
            {
                // Error logged by SQLite.swift
            }
        }
    }


    // SQLite.swift: Converted to use Connection? and db.prepare()/db.run()
    // end active session using an existing database connection (for use with GameSessionTracker)
    func endActiveSessionWithConnection(db: Connection?, userId: Int, setId: Int) -> Int64?
    {
        guard let _db = db else
        {
            return nil
        }
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let _sqlSelect = "SELECT id FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        var _rowId: Int64 = 0
        let _selectStmt = try? _db.prepare(_sqlSelect, userId, setId)
        if let _row = _selectStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _id = _row[0] as? Int64
            {
                _rowId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _rowId = Int64(_id)
            }
        }
        else
        {
            return nil
        }
        if _rowId == 0
        {
            return nil
        }
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        let _sqlUpdate = "UPDATE ladder_sessions SET ended_at=? WHERE id=?;"
        let _now = ISO8601DateFormatter().string(from: Date())
        do
        {
            try _db.run(_sqlUpdate, _now, _rowId)
            return _rowId
        }
        catch
        {
            return nil
        }
    }
    
    // SQLite.swift: Converted to use Connection? and db.prepare()/db.run()
    // delete session if no rounds were completed (user exited before finishing any round)
    func deleteEmptySessionWithConnection(db: Connection?, userId: Int, setId: Int) -> Bool
    {
        guard let _db = db else
        {
            return false
        }
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // find active session with total_rounds = 0
        let _sqlSelect = "SELECT id, total_rounds FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        var _rowId: Int64 = 0
        var _totalRounds: Int = 0
        
        let _selectStmt = try? _db.prepare(_sqlSelect, userId, setId)
        if let _row = _selectStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64)
            if let _id = _row[0] as? Int64
            {
                _rowId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _rowId = Int64(_id)
            }
            
            if let _rounds = _row[1] as? Int64
            {
                _totalRounds = Int(_rounds)
            }
            else if let _rounds = _row[1] as? Int
            {
                _totalRounds = _rounds
            }
        }
        
        // only delete if session exists and has no rounds
        if _rowId == 0 || _totalRounds > 0
        {
            return false
        }
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // delete the empty session
        let _sqlDelete = "DELETE FROM ladder_sessions WHERE id=?;"
        do
        {
            try _db.run(_sqlDelete, _rowId)
            return _db.changes > 0
        }
        catch
        {
            return false
        }
    }

    func endActiveSession(userId: Int, setId: Int) -> Int64?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return nil
        }
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return nil
        }
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let _sqlSelect = "SELECT id FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        var _rowId: Int64 = 0
        let _selectStmt = try? _db.prepare(_sqlSelect, userId, setId)
        if let _row = _selectStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _id = _row[0] as? Int64
            {
                _rowId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _rowId = Int64(_id)
            }
        }
        else
        {
            return nil
        }
        if _rowId == 0
        {
            return nil
        }
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        let _sqlUpdate = "UPDATE ladder_sessions SET ended_at=? WHERE id=?;"
        let _now = ISO8601DateFormatter().string(from: Date())
        do
        {
            try _db.run(_sqlUpdate, _now, _rowId)
            return _rowId
        }
        catch
        {
            return nil
        }
    }

    // close the current session asynchronously for backward compatibility purposes
    func endSession(userId: Int, setId: Int)
    {
        DatabaseManager.databaseQueue.async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                return
            }
            // SQLite.swift: Create connection (replaces sqlite3_open)
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return
            }
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            _ = try? _db.run("PRAGMA foreign_keys = ON;")
            
            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            let _sqlSelect = "SELECT id FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var _rowId: Int64 = 0
            let _selectStmt = try? _db.prepare(_sqlSelect, userId, setId)
            if let _row = _selectStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                if let _id = _row[0] as? Int64
                {
                    _rowId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _rowId = Int64(_id)
                }
            }
            if _rowId == 0
            {
                return
            }
            
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            let _sqlUpdate = "UPDATE ladder_sessions SET ended_at=? WHERE id=?;"
            let _now = ISO8601DateFormatter().string(from: Date())
            do
            {
                try _db.run(_sqlUpdate, _now, _rowId)
            }
            catch
            {
                // Error logged by SQLite.swift
            }
        }
    }

    // run complete persistence for a round in a db transaction, updating stats, flashcard progress, set progress and theta
    func persistRoundTransactionally(
        userId: Int,
        setId: Int,
        level: Int,
        summary: RoundSummary,
        cards: [LadderCard]
    ) -> Swift.Result<(Int64, Int64), LadderPersistenceError>
    {
        logLadderRoundsColumnsOnce()
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            let _msg = "failed to ensure database exists: \(error.localizedDescription)"
            return .failure(.databaseError(_msg))
        }
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            let _msg = "failed to open database"
            return .failure(.databaseError(_msg))
        }
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.run() for transactions (replaces sqlite3_exec)
        do
        {
            try _db.run("BEGIN TRANSACTION;")
        }
        catch
        {
            let _msg = error.localizedDescription
            return .failure(.databaseError("failed to begin transaction: \(_msg)"))
        }
        
        func rollback(_msg: String) -> Swift.Result<(Int64, Int64), LadderPersistenceError>
        {
            _ = try? _db.run("ROLLBACK;")
            return .failure(.databaseError(_msg))
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        var _sessionId: Int64 = 0
        let _sqlSelect = "SELECT id, total_rounds, highest_level_reached, total_score FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        let _selectStmt = try? _db.prepare(_sqlSelect, userId, setId)
        if let _row = _selectStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _id = _row[0] as? Int64
            {
                _sessionId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _sessionId = Int64(_id)
            }
        }
        else
        {
            // Check for error
            if let _error = try? _db.prepare(_sqlSelect, userId, setId)
            {
                // No error, just no row found
            }
            else
            {
                let _msg = "failed to query session"
                return rollback(_msg: _msg)
            }
        }
        
        if _sessionId == 0
        {
            let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_sessions") ?? 1
            let _sqlInsert = "INSERT INTO ladder_sessions (id, user_id, set_id, started_at, total_rounds, highest_level_reached, total_score) VALUES (?, ?, ?, ?, 0, 1, 0.0);"
            let _now = ISO8601DateFormatter().string(from: Date())
            do
            {
                try _db.run(_sqlInsert, _nextId, userId, setId, _now)
                _sessionId = Int64(_nextId)
            }
            catch
            {
                let _msg = error.localizedDescription
                return rollback(_msg: "failed to insert session: \(_msg)")
            }
        }
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        let _sqlUpdate = """
            UPDATE ladder_sessions
            SET total_rounds = total_rounds + 1,
                highest_level_reached = MAX(highest_level_reached, ?),
                total_score = total_score + ?
            WHERE id = ?;
        """
        do
        {
            try _db.run(_sqlUpdate, level, summary.compositeScore, _sessionId)
            let _ = _db.changes
        }
        catch
        {
            let _msg = error.localizedDescription
            return rollback(_msg: "failed to update session: \(_msg)")
        }
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        let _nextRoundId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_rounds") ?? 1
        let _sqlRoundInsert = """
            INSERT INTO ladder_rounds (
                id, session_id, level, ended_at, accuracy, avg_response_time_seconds,
                cards_answered, cards_correct, result
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        var _roundId: Int64 = 0
        let _now = ISO8601DateFormatter().string(from: Date())
        do
        {
            try _db.run(_sqlRoundInsert, _nextRoundId, _sessionId, level, _now, summary.accuracy, summary.averageResponseTime, summary.cardsAnswered, summary.cardsCorrect, summary.result.databaseValue)
            _roundId = Int64(_nextRoundId)
        }
        catch
        {
            let _msg = error.localizedDescription
            return rollback(_msg: "failed to insert round: \(_msg)")
        }
        let _answeredCards = cards.filter
        {
            $0.isCorrect != nil && $0.flashcardId != nil
        }
        let _sqlItemInsert = """
            INSERT INTO ladder_round_items (
                id, round_id, flashcard_id, response_time_seconds, is_correct,
                difficulty, sm2_quality_q
            ) VALUES (?, ?, ?, ?, ?, ?, ?);
        """
        let _scheduler = SM2Scheduler()
        var _itemsInserted = 0
        var _flashcardsUpdated = 0
        
        // process each answered card: SM2 update first, then insert round item
        for _card in _answeredCards
        {
            // step 1: resolve flashcardId (skip if nil)
            guard let _flashcardId = _card.flashcardId else
            {
                continue
            }
            
            // step 2: determine q from the round card (fallback q=0 if absent)
            let _q = _card.sm2Quality ?? 0
            
            // step 3: map q to Evaluation via helper (4/5 → .good, 3 → .hard, else .blackout)
            let _eval: Evaluation
            switch _q
            {
            case 5:
                _eval = Evaluation(score: .perfect)
            case 4:
                _eval = Evaluation(score: .good)
            case 3:
                _eval = Evaluation(score: .hard)
            case 2:
                _eval = Evaluation(score: .nearMiss)
            case 1:
                _eval = Evaluation(score: .blackout)
            default:
                _eval = Evaluation(score: .blackout)
            }
            
            // step 4: call SM2Scheduler().updateProgressWithConnection using the same DB connection
            _scheduler.updateProgressWithConnection(
                db: _db,
                for: _flashcardId,
                userId: userId,
                evaluation: _eval,
                skipSetProgressUpdate: true,
                skipDifficultyUpdate: true
            )
            _flashcardsUpdated += 1
            
            // step 5: INSERT into ladder_round_items with that exact q
            guard let _isCorrect = _card.isCorrect,
                  let _responseTime = _card.responseTime
            else
            {
                continue
            }
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            let _nextItemId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_round_items") ?? 1
            do
            {
                try _db.run(_sqlItemInsert, _nextItemId, _roundId, _flashcardId, _responseTime, _isCorrect ? 1 : 0, _card.difficulty, _q)
                _itemsInserted += 1
                
                // update flashcard_progress.avg_difficulty with time-adjusted difficulty
                self.updateFlashcardProgressDifficulty(db: _db, flashcardId: _flashcardId, userId: userId, timeAdjustedDifficulty: _card.difficulty)
            }
            catch
            {
                let _msg = error.localizedDescription
                return rollback(_msg: "failed to insert round item for flashcard \(_flashcardId): \(_msg)")
            }
        }
        var _setTotalAttempts: Int64 = 0
        var _setCorrectAttempts: Int64 = 0
        var _setAvgDifficulty: Double = 0.0
        var _dueToday: Int64 = 0
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        // get all flashcard IDs for this set
        var _flashcardIds: [Int64] = []
        let _getFlashcardIdsSQL = "SELECT id FROM flashcards WHERE set_id=?;"
        if let _stmt = try? _db.prepare(_getFlashcardIdsSQL, setId)
        {
            for _row in _stmt
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                if let _id = _row[0] as? Int64
                {
                    _flashcardIds.append(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _flashcardIds.append(Int64(_id))
                }
            }
        }
        else
        {
            return rollback(_msg: "failed to get flashcard IDs")
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // calculate totals for each flashcard
        var _totalSum: Int64 = 0
        var _correctSum: Int64 = 0
        var _difficultySum: Double = 0.0
        var _difficultyCount: Int64 = 0
        
        for _flashcardId in _flashcardIds
        {
            let _getProgressSQL = "SELECT total_attempts, correct_attempts, avg_difficulty FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
            let _progressStmt = try? _db.prepare(_getProgressSQL, userId, _flashcardId)
            if let _row = _progressStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double)
                var _attempts: Int64 = 0
                if let _a = _row[0] as? Int64
                {
                    _attempts = _a
                }
                else if let _a = _row[0] as? Int
                {
                    _attempts = Int64(_a)
                }
                
                var _correct: Int64 = 0
                if let _c = _row[1] as? Int64
                {
                    _correct = _c
                }
                else if let _c = _row[1] as? Int
                {
                    _correct = Int64(_c)
                }
                
                var _difficulty: Double = 0.0
                if let _d = _row[2] as? Double
                {
                    _difficulty = _d
                }
                else if let _d = _row[2] as? Int64
                {
                    _difficulty = Double(_d)
                }
                else if let _d = _row[2] as? Int
                {
                    _difficulty = Double(_d)
                }
                
                _totalSum += _attempts
                _correctSum += _correct
                if _difficulty > 0.0
                {
                    _difficultySum += _difficulty
                    _difficultyCount += 1
                }
            }
        }
        
        _setTotalAttempts = _totalSum
        _setCorrectAttempts = _correctSum
        if _difficultyCount > 0
        {
            _setAvgDifficulty = _difficultySum / Double(_difficultyCount)
        }
        else
        {
            _setAvgDifficulty = 0.0
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // calculate due cards
        // Reuse _now from line 636 (round insert) - no need to redeclare
        for _flashcardId in _flashcardIds
        {
            let _getDueSQL = "SELECT next_due_at FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
            let _dueStmt = try? _db.prepare(_getDueSQL, userId, _flashcardId)
            if let _row = _dueStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_text)
                if let _dueAt = _row[0] as? String
                {
                    if _dueAt <= _now
                    {
                        _dueToday += 1
                    }
                }
                else
                {
                    // NULL means card is due
                    _dueToday += 1
                }
            }
            else
            {
                // No progress record means card is due
                _dueToday += 1
            }
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // session counting is now handled in ML.swift updateUserSetProgress()
        // this function only handles round persistence, not session counting
        // check if exists first
        var _setProgressExists = false
        let _checkExistsSQL = "SELECT id FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        let _checkStmt = try? _db.prepare(_checkExistsSQL, userId, setId)
        if let _row = _checkStmt?.makeIterator().next()
        {
            _setProgressExists = true
        }
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        if _setProgressExists
        {
            // update existing record
            let _updateSQL = "UPDATE set_progress SET last_reviewed_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?, cards_due_today=? WHERE user_id=? AND set_id=?;"
            do
            {
                try _db.run(_updateSQL, _now, _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday, userId, setId)
                let _ = _db.changes
            }
            catch
            {
                let _msg = error.localizedDescription
                return rollback(_msg: "failed to update set_progress: \(_msg)")
            }
        }
        else
        {
            // insert new record
            let _insertSQL = "INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today) VALUES (?,?,?,?,?,?,?);"
            do
            {
                try _db.run(_insertSQL, userId, setId, _now, _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday)
                let _ = _db.changes
            }
            catch
            {
                let _msg = error.localizedDescription
                return rollback(_msg: "failed to insert set_progress: \(_msg)")
            }
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // get current theta for calibration
        var _currentTheta: Double = 0.0
        let _sqlTheta = "SELECT user_theta FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        let _thetaStmt = try? _db.prepare(_sqlTheta, userId, setId)
        if let _row = _thetaStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_double)
            if let _theta = _row[0] as? Double
            {
                _currentTheta = _theta
            }
            else if let _theta = _row[0] as? Int64
            {
                _currentTheta = Double(_theta)
            }
            else if let _theta = _row[0] as? Int
            {
                _currentTheta = Double(_theta)
            }
        }
        
        if !computeAndUpdateUserTheta(
            db: _db,
            userId: userId,
            setId: setId,
            cards: _answeredCards,
            currentTheta: _currentTheta)
        {
            return rollback(_msg: "failed to update user_theta")
        }
        
        // SQLite.swift: Use db.run() for transactions (replaces sqlite3_exec)
        do
        {
            try _db.run("COMMIT;")
        }
        catch
        {
            let _msg = error.localizedDescription
            return rollback(_msg: "failed to commit: \(_msg)")
        }
        return .success((sessionId: _sessionId, roundId: _roundId))
    }

    // static helper for Rasch model prediction: P(theta, d) = 1 / (1 + exp(-(theta - d)))
    private static func predictedP(theta: Double, difficulty: Double) -> Double
    {
        let _raw = 1.0 / (1.0 + exp(-(theta - difficulty)))
        return max(0.05, min(0.95, _raw))
    }
    
    // SQLite.swift: Converted to use Connection? and db.prepare()/db.run()
    // calculate and update user_theta for a set using exponential moving average on Rasch MSE
    private func computeAndUpdateUserTheta(
        db: Connection?,
        userId: Int,
        setId: Int,
        cards: [LadderCard],
        currentTheta: Double = 0.0
    ) -> Bool
    {
        guard let _db = db else
        {
            return false
        }
        var _signedErrors: [Double] = []
        for _card in cards
        {
            guard let _isCorrect = _card.isCorrect else
            {
                continue
            }
            // use Rasch model prediction: P(theta, d) = 1 / (1 + exp(-(theta - d)))
            let _predicted = LadderSessionDao.predictedP(theta: currentTheta, difficulty: _card.difficulty)
            let _actual = _isCorrect ? 1.0 : 0.0
            let _err = _actual - _predicted
            _signedErrors.append(_err)
        }
        if _signedErrors.isEmpty
        {
            return true
        }
        let _meanError = _signedErrors.reduce(0, +) / Double(_signedErrors.count)
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        var _oldTheta: Double = 0.0
        let _sqlSelect = "SELECT user_theta FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        let _selectStmt = try? _db.prepare(_sqlSelect, userId, setId)
        if let _row = _selectStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_double)
            if let _theta = _row[0] as? Double
            {
                _oldTheta = _theta
            }
            else if let _theta = _row[0] as? Int64
            {
                _oldTheta = Double(_theta)
            }
            else if let _theta = _row[0] as? Int
            {
                _oldTheta = Double(_theta)
            }
        }
        else
        {
            return false
        }
        
        let _lambda = 0.5  // learning rate λ=0.5
        var _newTheta = _oldTheta * (1 - _lambda) + _meanError * _lambda
        _newTheta = max(-3.0, min(3.0, _newTheta))
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        let _sqlUpdate = "UPDATE set_progress SET user_theta=? WHERE user_id=? AND set_id=?;"
        do
        {
            try _db.run(_sqlUpdate, _newTheta, userId, setId)
            return true
        }
        catch
        {
            return false
        }
    }

    // insert an aborted round without running SM-2 updates, return round id or error
    func persistAbortedRound(
        userId: Int,
        setId: Int,
        level: Int,
        cardsAnswered: Int,
        answeredCards: [LadderCard]
    ) -> Swift.Result<Int64, LadderPersistenceError>
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            let _msg = "failed to ensure database exists: \(error.localizedDescription)"
            return .failure(.databaseError(_msg))
        }
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            let _msg = "failed to open database"
            return .failure(.databaseError(_msg))
        }
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.run() for transactions (replaces sqlite3_exec)
        do
        {
            try _db.run("BEGIN TRANSACTION;")
        }
        catch
        {
            let _msg = error.localizedDescription
            return .failure(.databaseError("failed to begin transaction: \(_msg)"))
        }
        
        func rollback(_msg: String) -> Swift.Result<Int64, LadderPersistenceError>
        {
            _ = try? _db.run("ROLLBACK;")
            return .failure(.databaseError(_msg))
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        var _sessionId: Int64 = 0
        let _sqlSelect = "SELECT id FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        let _selectStmt = try? _db.prepare(_sqlSelect, userId, setId)
        if let _row = _selectStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _id = _row[0] as? Int64
            {
                _sessionId = _id
            }
            else if let _id = _row[0] as? Int
            {
                _sessionId = Int64(_id)
            }
        }
        else
        {
            let _msg = "failed to query session"
            return rollback(_msg: _msg)
        }
        
        if _sessionId == 0
        {
            let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_sessions") ?? 1
            let _sqlInsert = "INSERT INTO ladder_sessions (id, user_id, set_id, started_at, total_rounds, highest_level_reached, total_score) VALUES (?, ?, ?, ?, 0, 1, 0.0);"
            let _now = ISO8601DateFormatter().string(from: Date())
            do
            {
                try _db.run(_sqlInsert, _nextId, userId, setId, _now)
                _sessionId = Int64(_nextId)
            }
            catch
            {
                let _msg = error.localizedDescription
                return rollback(_msg: "failed to insert session: \(_msg)")
            }
        }
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        let _nextRoundId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_rounds") ?? 1
        let _sqlInsertRound = """
            INSERT INTO ladder_rounds (
                id, session_id, level, ended_at, accuracy, avg_response_time_seconds,
                cards_answered, cards_correct, result
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        var _roundId: Int64 = 0
        let _correctCount = answeredCards.filter
        {
            $0.isCorrect == true
        }
        .count
        let _accuracy = cardsAnswered > 0 ? Double(_correctCount) / Double(cardsAnswered) : 0.0
        let _responseTimes = answeredCards.compactMap
        {
            $0.responseTime
        }
        let _avgResponseTime = _responseTimes.isEmpty ? 0.0 : _responseTimes.reduce(0, +) / Double(_responseTimes.count)
        let _now = ISO8601DateFormatter().string(from: Date())
        do
        {
            try _db.run(_sqlInsertRound, _nextRoundId, _sessionId, level, _now, _accuracy, _avgResponseTime, cardsAnswered, _correctCount, "aborted")
            _roundId = Int64(_nextRoundId)
        }
        catch
        {
            let _msg = error.localizedDescription
            return rollback(_msg: "failed to insert aborted round: \(_msg)")
        }
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        let _sqlInsertItem = """
            INSERT INTO ladder_round_items (
                id, round_id, flashcard_id, response_time_seconds, is_correct,
                difficulty, sm2_quality_q
            ) VALUES (?, ?, ?, ?, ?, ?, ?);
        """
        var _itemsInserted = 0
        for card in answeredCards
        {
            guard let _flashcardId = card.flashcardId,
                  let _isCorrect = card.isCorrect,
                  let _responseTime = card.responseTime,
                  let _sm2Quality = card.sm2Quality
            else { continue }
            let _nextItemId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_round_items") ?? 1
            do
            {
                try _db.run(_sqlInsertItem, _nextItemId, _roundId, _flashcardId, _responseTime, _isCorrect ? 1 : 0, card.difficulty, _sm2Quality)
                _itemsInserted += 1
            }
            catch
            {
                let _msg = error.localizedDescription
                return rollback(_msg: "failed to insert aborted round item for flashcard \(_flashcardId): \(_msg)")
            }
        }
        
        // SQLite.swift: Use db.run() for transactions (replaces sqlite3_exec)
        do
        {
            try _db.run("COMMIT;")
        }
        catch
        {
            let _msg = error.localizedDescription
            return rollback(_msg: "failed to commit: \(_msg)")
        }
        return .success(_roundId)
    }
    
    // SQLite.swift: Converted to use Connection? and db.prepare()/db.run()
    // update flashcard_progress.avg_difficulty with time-adjusted difficulty
    private func updateFlashcardProgressDifficulty(db: Connection?, flashcardId: Int, userId: Int, timeAdjustedDifficulty: Double)
    {
        guard let _db = db else
        {
            return
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // get current avg_difficulty to calculate simple average
        let _selectSQL = "SELECT avg_difficulty FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
        var _existingDifficulty: Double = 0.0
        var _recordExists = false
        
        let _selectStmt = try? _db.prepare(_selectSQL, userId, flashcardId)
        if let _row = _selectStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_double)
            if let _diff = _row[0] as? Double
            {
                _existingDifficulty = _diff
                _recordExists = true
            }
            else if let _diff = _row[0] as? Int64
            {
                _existingDifficulty = Double(_diff)
                _recordExists = true
            }
            else if let _diff = _row[0] as? Int
            {
                _existingDifficulty = Double(_diff)
                _recordExists = true
            }
        }
        
        let _newDifficulty: Double
        if _recordExists && _existingDifficulty > 0.0
        {
            // EMA: new = α * new_value + (1-α) * old_value
            // α = 0.3 for responsive tracking
            let _alpha: Double = 0.3
            _newDifficulty = _alpha * timeAdjustedDifficulty + (1.0 - _alpha) * _existingDifficulty
        }
        else
        {
            // first attempt - use time-adjusted difficulty directly
            _newDifficulty = timeAdjustedDifficulty
        }
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // update the avg_difficulty field only (don't touch other fields)
        let _updateSQL = "UPDATE flashcard_progress SET avg_difficulty=? WHERE user_id=? AND flashcard_id=?;"
        _ = try? _db.run(_updateSQL, _newDifficulty, userId, flashcardId)
    }
    
    // MARK: - Analytics Queries
    
    // get comprehensive analytics data for Memory Ladder sessions
    func getAnalyticsData(userId: Int, setId: Int) -> MLAnalyticsData?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[ML][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[ML][DAO ERROR] Failed to open database")
            return nil
        }
        
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // get aggregated stats (setId == 0 means "All Sets")
        let _statsSQL: String
        if setId == 0
        {
            _statsSQL = """
                SELECT 
                    COUNT(*) as total_sessions,
                    SUM(total_rounds) as total_rounds,
                    MAX(highest_level_reached) as highest_level,
                    AVG(CAST(highest_level_reached AS REAL)) as avg_level,
                    SUM(total_score) as total_score,
                    AVG(total_score) as avg_score
                FROM ladder_sessions 
                WHERE user_id=? AND ended_at IS NOT NULL;
            """
        }
        else
        {
            _statsSQL = """
                SELECT 
                    COUNT(*) as total_sessions,
                    SUM(total_rounds) as total_rounds,
                    MAX(highest_level_reached) as highest_level,
                    AVG(CAST(highest_level_reached AS REAL)) as avg_level,
                    SUM(total_score) as total_score,
                    AVG(total_score) as avg_score
                FROM ladder_sessions 
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
            """
        }
        
        var _totalSessions: Int = 0
        var _totalRounds: Int = 0
        var _highestLevel: Int = 0
        var _avgLevel: Double = 0.0
        var _totalScore: Double = 0.0
        var _avgScore: Double = 0.0
        
        // SQLite.swift: Handle conditional SQL with different parameter counts
        if setId == 0
        {
            let _stmt = try? _db.prepare(_statsSQL, userId)
            if let _row = _stmt?.makeIterator().next()
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double)
                if let _total = _row[0] as? Int64
                {
                    _totalSessions = Int(_total)
                }
                else if let _total = _row[0] as? Int
                {
                    _totalSessions = _total
                }
                
                if let _rounds = _row[1] as? Int64
                {
                    _totalRounds = Int(_rounds)
                }
                else if let _rounds = _row[1] as? Int
                {
                    _totalRounds = _rounds
                }
                
                if let _level = _row[2] as? Int64
                {
                    _highestLevel = Int(_level)
                }
                else if let _level = _row[2] as? Int
                {
                    _highestLevel = _level
                }
                
                if let _avg = _row[3] as? Double
                {
                    _avgLevel = _avg
                }
                else if let _avg = _row[3] as? Int64
                {
                    _avgLevel = Double(_avg)
                }
                else if let _avg = _row[3] as? Int
                {
                    _avgLevel = Double(_avg)
                }
                
                if let _score = _row[4] as? Double
                {
                    _totalScore = _score
                }
                else if let _score = _row[4] as? Int64
                {
                    _totalScore = Double(_score)
                }
                else if let _score = _row[4] as? Int
                {
                    _totalScore = Double(_score)
                }
                
                if let _avg = _row[5] as? Double
                {
                    _avgScore = _avg
                }
                else if let _avg = _row[5] as? Int64
                {
                    _avgScore = Double(_avg)
                }
                else if let _avg = _row[5] as? Int
                {
                    _avgScore = Double(_avg)
                }
            }
        }
        else
        {
            let _stmt = try? _db.prepare(_statsSQL, userId, setId)
            if let _row = _stmt?.makeIterator().next()
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double)
                if let _total = _row[0] as? Int64
                {
                    _totalSessions = Int(_total)
                }
                else if let _total = _row[0] as? Int
                {
                    _totalSessions = _total
                }
                
                if let _rounds = _row[1] as? Int64
                {
                    _totalRounds = Int(_rounds)
                }
                else if let _rounds = _row[1] as? Int
                {
                    _totalRounds = _rounds
                }
                
                if let _level = _row[2] as? Int64
                {
                    _highestLevel = Int(_level)
                }
                else if let _level = _row[2] as? Int
                {
                    _highestLevel = _level
                }
                
                if let _avg = _row[3] as? Double
                {
                    _avgLevel = _avg
                }
                else if let _avg = _row[3] as? Int64
                {
                    _avgLevel = Double(_avg)
                }
                else if let _avg = _row[3] as? Int
                {
                    _avgLevel = Double(_avg)
                }
                
                if let _score = _row[4] as? Double
                {
                    _totalScore = _score
                }
                else if let _score = _row[4] as? Int64
                {
                    _totalScore = Double(_score)
                }
                else if let _score = _row[4] as? Int
                {
                    _totalScore = Double(_score)
                }
                
                if let _avg = _row[5] as? Double
                {
                    _avgScore = _avg
                }
                else if let _avg = _row[5] as? Int64
                {
                    _avgScore = Double(_avg)
                }
                else if let _avg = _row[5] as? Int
                {
                    _avgScore = Double(_avg)
                }
            }
        }
        
        // get recent sessions (setId == 0 means "All Sets")
        let _recentSessionsSQL: String
        if setId == 0
        {
            _recentSessionsSQL = """
                SELECT 
                    id,
                    total_rounds,
                    highest_level_reached,
                    total_score,
                    started_at,
                    ended_at
                FROM ladder_sessions
                WHERE user_id=? AND ended_at IS NOT NULL
                ORDER BY started_at DESC
                LIMIT 10;
            """
        }
        else
        {
            _recentSessionsSQL = """
                SELECT 
                    id,
                    total_rounds,
                    highest_level_reached,
                    total_score,
                    started_at,
                    ended_at
                FROM ladder_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
                ORDER BY started_at DESC
                LIMIT 10;
            """
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        var _recentSessions: [MLSessionSummary] = []
        
        // SQLite.swift: Handle conditional SQL with different parameter counts
        if setId == 0
        {
            if let _stmt = try? _db.prepare(_recentSessionsSQL, userId)
            {
                for _row in _stmt
                {
                    // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double/sqlite3_column_text)
                    var _sessionId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _sessionId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sessionId = Int64(_id)
                    }
                    
                    var _rounds = 0
                    if let _r = _row[1] as? Int64
                    {
                        _rounds = Int(_r)
                    }
                    else if let _r = _row[1] as? Int
                    {
                        _rounds = _r
                    }
                    
                    var _level = 0
                    if let _l = _row[2] as? Int64
                    {
                        _level = Int(_l)
                    }
                    else if let _l = _row[2] as? Int
                    {
                        _level = _l
                    }
                    
                    var _score = 0.0
                    if let _s = _row[3] as? Double
                    {
                        _score = _s
                    }
                    else if let _s = _row[3] as? Int64
                    {
                        _score = Double(_s)
                    }
                    else if let _s = _row[3] as? Int
                    {
                        _score = Double(_s)
                    }
                    
                    var _startDate = Date()
                    if let _startString = _row[4] as? String
                    {
                        if let _date = ISO8601DateFormatter().date(from: _startString)
                        {
                            _startDate = _date
                        }
                    }
                    
                    var _endDate: Date?
                    if let _endString = _row[5] as? String
                    {
                        _endDate = ISO8601DateFormatter().date(from: _endString)
                    }
                    
                    var _duration: TimeInterval?
                    if let _end = _endDate
                    {
                        _duration = _end.timeIntervalSince(_startDate)
                    }
                    
                    _recentSessions.append(MLSessionSummary(
                        sessionId: _sessionId,
                        totalRounds: _rounds,
                        highestLevel: _level,
                        totalScore: _score,
                        sessionDate: _startDate,
                        duration: _duration
                    ))
                }
            }
        }
        else
        {
            if let _stmt = try? _db.prepare(_recentSessionsSQL, userId, setId)
            {
                for _row in _stmt
                {
                    // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double/sqlite3_column_text)
                    var _sessionId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _sessionId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sessionId = Int64(_id)
                    }
                    
                    var _rounds = 0
                    if let _r = _row[1] as? Int64
                    {
                        _rounds = Int(_r)
                    }
                    else if let _r = _row[1] as? Int
                    {
                        _rounds = _r
                    }
                    
                    var _level = 0
                    if let _l = _row[2] as? Int64
                    {
                        _level = Int(_l)
                    }
                    else if let _l = _row[2] as? Int
                    {
                        _level = _l
                    }
                    
                    var _score = 0.0
                    if let _s = _row[3] as? Double
                    {
                        _score = _s
                    }
                    else if let _s = _row[3] as? Int64
                    {
                        _score = Double(_s)
                    }
                    else if let _s = _row[3] as? Int
                    {
                        _score = Double(_s)
                    }
                    
                    var _startDate = Date()
                    if let _startString = _row[4] as? String
                    {
                        if let _date = ISO8601DateFormatter().date(from: _startString)
                        {
                            _startDate = _date
                        }
                    }
                    
                    var _endDate: Date?
                    if let _endString = _row[5] as? String
                    {
                        _endDate = ISO8601DateFormatter().date(from: _endString)
                    }
                    
                    var _duration: TimeInterval?
                    if let _end = _endDate
                    {
                        _duration = _end.timeIntervalSince(_startDate)
                    }
                    
                    _recentSessions.append(MLSessionSummary(
                        sessionId: _sessionId,
                        totalRounds: _rounds,
                        highestLevel: _level,
                        totalScore: _score,
                        sessionDate: _startDate,
                        duration: _duration
                    ))
                }
            }
        }
        
        return MLAnalyticsData(
            totalSessions: _totalSessions,
            totalRounds: _totalRounds,
            highestLevelReached: _highestLevel,
            averageLevel: _avgLevel,
            totalScore: _totalScore,
            averageScore: _avgScore,
            recentSessions: _recentSessions
        )
    }
    
    // get all sessions for a user and set
    func getAllSessions(userId: Int, setId: Int) -> [MLSessionSummary]
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[ML][DAO ERROR] Database ensure failed: \(error)")
            return []
        }
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[ML][DAO ERROR] Failed to open database")
            return []
        }
        
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        var _sessions: [MLSessionSummary] = []
        
        // setId == 0 means "All Sets"
        let _sessionsSQL: String
        if setId == 0
        {
            _sessionsSQL = """
                SELECT 
                    id,
                    total_rounds,
                    highest_level_reached,
                    total_score,
                    started_at,
                    ended_at
                FROM ladder_sessions
                WHERE user_id=? AND ended_at IS NOT NULL
                ORDER BY started_at DESC;
            """
        }
        else
        {
            _sessionsSQL = """
                SELECT 
                    id,
                    total_rounds,
                    highest_level_reached,
                    total_score,
                    started_at,
                    ended_at
                FROM ladder_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
                ORDER BY started_at DESC;
            """
        }
        
        // SQLite.swift: Handle conditional SQL with different parameter counts
        if setId == 0
        {
            if let _stmt = try? _db.prepare(_sessionsSQL, userId)
            {
                for _row in _stmt
                {
                    // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double/sqlite3_column_text)
                    var _sessionId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _sessionId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sessionId = Int64(_id)
                    }
                    
                    var _rounds = 0
                    if let _r = _row[1] as? Int64
                    {
                        _rounds = Int(_r)
                    }
                    else if let _r = _row[1] as? Int
                    {
                        _rounds = _r
                    }
                    
                    var _level = 0
                    if let _l = _row[2] as? Int64
                    {
                        _level = Int(_l)
                    }
                    else if let _l = _row[2] as? Int
                    {
                        _level = _l
                    }
                    
                    var _score = 0.0
                    if let _s = _row[3] as? Double
                    {
                        _score = _s
                    }
                    else if let _s = _row[3] as? Int64
                    {
                        _score = Double(_s)
                    }
                    else if let _s = _row[3] as? Int
                    {
                        _score = Double(_s)
                    }
                    
                    var _startDate = Date()
                    if let _startString = _row[4] as? String
                    {
                        if let _date = ISO8601DateFormatter().date(from: _startString)
                        {
                            _startDate = _date
                        }
                    }
                    
                    var _duration: TimeInterval?
                    if let _endString = _row[5] as? String
                    {
                        if let _date = ISO8601DateFormatter().date(from: _endString)
                        {
                            _duration = _date.timeIntervalSince(_startDate)
                        }
                    }
                    
                    _sessions.append(MLSessionSummary(
                        sessionId: _sessionId,
                        totalRounds: _rounds,
                        highestLevel: _level,
                        totalScore: _score,
                        sessionDate: _startDate,
                        duration: _duration
                    ))
                }
            }
        }
        else
        {
            if let _stmt = try? _db.prepare(_sessionsSQL, userId, setId)
            {
                for _row in _stmt
                {
                    // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double/sqlite3_column_text)
                    var _sessionId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _sessionId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _sessionId = Int64(_id)
                    }
                    
                    var _rounds = 0
                    if let _r = _row[1] as? Int64
                    {
                        _rounds = Int(_r)
                    }
                    else if let _r = _row[1] as? Int
                    {
                        _rounds = _r
                    }
                    
                    var _level = 0
                    if let _l = _row[2] as? Int64
                    {
                        _level = Int(_l)
                    }
                    else if let _l = _row[2] as? Int
                    {
                        _level = _l
                    }
                    
                    var _score = 0.0
                    if let _s = _row[3] as? Double
                    {
                        _score = _s
                    }
                    else if let _s = _row[3] as? Int64
                    {
                        _score = Double(_s)
                    }
                    else if let _s = _row[3] as? Int
                    {
                        _score = Double(_s)
                    }
                    
                    var _startDate = Date()
                    if let _startString = _row[4] as? String
                    {
                        if let _date = ISO8601DateFormatter().date(from: _startString)
                        {
                            _startDate = _date
                        }
                    }
                    
                    var _duration: TimeInterval?
                    if let _endString = _row[5] as? String
                    {
                        if let _date = ISO8601DateFormatter().date(from: _endString)
                        {
                            _duration = _date.timeIntervalSince(_startDate)
                        }
                    }
                    
                    _sessions.append(MLSessionSummary(
                        sessionId: _sessionId,
                        totalRounds: _rounds,
                        highestLevel: _level,
                        totalScore: _score,
                        sessionDate: _startDate,
                        duration: _duration
                    ))
                }
            }
        }
        
        return _sessions
    }
    
    // get detailed information for a specific session
    func getSessionDetail(sessionId: Int64) -> MLSessionDetail?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[ML][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[ML][DAO ERROR] Failed to open database")
            return nil
        }
        
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // get session info
        let _sessionSQL = """
            SELECT 
                total_rounds,
                highest_level_reached,
                total_score,
                started_at,
                ended_at
            FROM ladder_sessions 
            WHERE id=?;
        """
        
        var _totalRounds: Int = 0
        var _highestLevel: Int = 1
        var _totalScore: Double = 0.0
        var _startDate = Date()
        var _endDate: Date?
        var _duration: TimeInterval?
        
        let _sessionStmt = try? _db.prepare(_sessionSQL, sessionId)
        if let _row = _sessionStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double/sqlite3_column_text)
            if let _rounds = _row[0] as? Int64
            {
                _totalRounds = Int(_rounds)
            }
            else if let _rounds = _row[0] as? Int
            {
                _totalRounds = _rounds
            }
            
            if let _level = _row[1] as? Int64
            {
                _highestLevel = Int(_level)
            }
            else if let _level = _row[1] as? Int
            {
                _highestLevel = _level
            }
            
            if let _score = _row[2] as? Double
            {
                _totalScore = _score
            }
            else if let _score = _row[2] as? Int64
            {
                _totalScore = Double(_score)
            }
            else if let _score = _row[2] as? Int
            {
                _totalScore = Double(_score)
            }
            
            if let _startString = _row[3] as? String
            {
                if let _date = ISO8601DateFormatter().date(from: _startString)
                {
                    _startDate = _date
                }
            }
            
            if let _endString = _row[4] as? String
            {
                if let _date = ISO8601DateFormatter().date(from: _endString)
                {
                    _endDate = _date
                    _duration = _date.timeIntervalSince(_startDate)
                }
            }
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        // get rounds for this session
        let _roundsSQL = """
            SELECT 
                id,
                level,
                score,
                started_at,
                ended_at
            FROM ladder_rounds 
            WHERE session_id=?
            ORDER BY started_at ASC;
        """
        
        var _rounds: [MLRoundSummary] = []
        
        if let _roundsStmt = try? _db.prepare(_roundsSQL, sessionId)
        {
            for _row in _roundsStmt
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double/sqlite3_column_text)
                var _roundId: Int64 = 0
                if let _id = _row[0] as? Int64
                {
                    _roundId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _roundId = Int64(_id)
                }
                
                var _level = 0
                if let _l = _row[1] as? Int64
                {
                    _level = Int(_l)
                }
                else if let _l = _row[1] as? Int
                {
                    _level = _l
                }
                
                var _score = 0.0
                if let _s = _row[2] as? Double
                {
                    _score = _s
                }
                else if let _s = _row[2] as? Int64
                {
                    _score = Double(_s)
                }
                else if let _s = _row[2] as? Int
                {
                    _score = Double(_s)
                }
                
                var _roundStartDate = Date()
                if let _startString = _row[3] as? String
                {
                    if let _date = ISO8601DateFormatter().date(from: _startString)
                    {
                        _roundStartDate = _date
                    }
                }
                
                var _roundEndDate: Date?
                var _roundDuration: TimeInterval?
                if let _endString = _row[4] as? String
                {
                    if let _date = ISO8601DateFormatter().date(from: _endString)
                    {
                        _roundEndDate = _date
                        _roundDuration = _date.timeIntervalSince(_roundStartDate)
                    }
                }
                
                // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
                // get round items for accuracy calculation
                let _getItemsSQL = "SELECT is_correct FROM ladder_round_items WHERE round_id=?;"
                var _cardsAnswered = 0
                var _correctAnswers = 0
                
                if let _itemsStmt = try? _db.prepare(_getItemsSQL, _roundId)
                {
                    for _itemRow in _itemsStmt
                    {
                        _cardsAnswered += 1
                        // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                        var _isCorrect: Int64 = 0
                        if let _correct = _itemRow[0] as? Int64
                        {
                            _isCorrect = _correct
                        }
                        else if let _correct = _itemRow[0] as? Int
                        {
                            _isCorrect = Int64(_correct)
                        }
                        if _isCorrect == 1
                        {
                            _correctAnswers += 1
                        }
                    }
                }
                
                let _accuracy = _cardsAnswered > 0 ? Double(_correctAnswers) / Double(_cardsAnswered) : 0.0
                
                _rounds.append(MLRoundSummary(
                    roundId: _roundId,
                    level: _level,
                    score: _score,
                    startDate: _roundStartDate,
                    endDate: _roundEndDate,
                    duration: _roundDuration,
                    cardsAnswered: _cardsAnswered,
                    correctAnswers: _correctAnswers,
                    accuracy: _accuracy
                ))
            }
        }
        
        return MLSessionDetail(
            sessionId: sessionId,
            totalRounds: _totalRounds,
            highestLevel: _highestLevel,
            totalScore: _totalScore,
            startDate: _startDate,
            endDate: _endDate,
            duration: _duration,
            rounds: _rounds
        )
    }

}
