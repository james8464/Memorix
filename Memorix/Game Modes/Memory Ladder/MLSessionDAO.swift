import Foundation
import SQLite3

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

enum LadderPersistenceError: Error
{
    case databaseError(String)
    var message: String
    {
        switch self
        {
            case .databaseError(let msg)
                : return msg
        }
    }
}

// ladder session data access for Memory Ladder, all session management for ladder_sessions, ladder_rounds and item rows
final class LadderSessionDao
{
    static let shared = LadderSessionDao()
    private init()
    {
    }
    private var _didLogLadderRoundsColumns = false

    // logs ladder_rounds columns once for inspection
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
        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            return
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, "PRAGMA table_info(ladder_rounds);", -1, &_stmt, nil) == SQLITE_OK
        {
            var _cols: [String] = []
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                if let _cName = sqlite3_column_text(_stmt, 1)
                {
                    _cols.append(String(cString: _cName))
                }
            }
            sqlite3_finalize(_stmt)
        }
        _didLogLadderRoundsColumns = true
    }

    // creates a session for user and set if none is open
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
            var _db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
            {
                return
            }
            defer
            {
                if let _db { sqlite3_close(_db) }
            }
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            var _stmt: OpaquePointer?
            let _sqlCheck = "SELECT name FROM sqlite_master WHERE type='table' AND name='ladder_sessions';"
            if sqlite3_prepare_v2(_db, _sqlCheck, -1, &_stmt, nil) == SQLITE_OK
            {
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
            let _sqlSelect = "SELECT id FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var _existingId: Int64 = 0
            if sqlite3_prepare_v2(_db, _sqlSelect, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _existingId = sqlite3_column_int64(_stmt, 0)
                }
                sqlite3_finalize(_stmt)
            }
            if _existingId != 0
            {
                return
            }
            let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_sessions") ?? 1
            let _sqlInsert = "INSERT INTO ladder_sessions (id, user_id, set_id, started_at, total_rounds, highest_level_reached, total_score) VALUES (?, ?, ?, ?, 0, 1, 0.0);"
            if sqlite3_prepare_v2(_db, _sqlInsert, -1, &_stmt, nil) == SQLITE_OK
            {
                let _now = ISO8601DateFormatter().string(from: Date())
                sqlite3_bind_int64(_stmt, 1, _nextId)
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 3, sqlite3_int64(setId))
                sqlite3_bind_text(_stmt, 4, (_now as NSString).utf8String, -1, sqliteTransient)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
        }
    }

    // updates session stats for a round after it finishes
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
            var _db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
            {
                return
            }
            defer
            {
                if let _db { sqlite3_close(_db) }
            }
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            var _stmt: OpaquePointer?
            let _sqlSelect = "SELECT id, total_rounds, highest_level_reached, total_score FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var _rowId: Int64 = 0
            var _totalRounds = 0
            var _highestLevel = 1
            var _totalScore = 0.0
            if sqlite3_prepare_v2(_db, _sqlSelect, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _rowId = sqlite3_column_int64(_stmt, 0)
                    _totalRounds = Int(sqlite3_column_int64(_stmt, 1))
                    _highestLevel = Int(sqlite3_column_int64(_stmt, 2))
                    _totalScore = sqlite3_column_double(_stmt, 3)
                }
                sqlite3_finalize(_stmt)
            }
            if _rowId == 0
            {
                return
            }
            let _newRounds = _totalRounds + 1
            let _newHighest = max(_highestLevel, currentLevel)
            let _newScore = _totalScore + roundScore
            let _sqlUpdate = "UPDATE ladder_sessions SET total_rounds=?, highest_level_reached=?, total_score=? WHERE id=?;"
            if sqlite3_prepare_v2(_db, _sqlUpdate, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_newRounds))
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(_newHighest))
                sqlite3_bind_double(_stmt, 3, _newScore)
                sqlite3_bind_int64(_stmt, 4, _rowId)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
        }
    }

    // inserts a round result for the ladder for user and set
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
            var _db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
            {
                return
            }
            defer
            {
                if let _db { sqlite3_close(_db) }
            }
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            var _stmt: OpaquePointer?
            let _sqlSelect = "SELECT id FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var _sessionId: Int64 = 0
            if sqlite3_prepare_v2(_db, _sqlSelect, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _sessionId = sqlite3_column_int64(_stmt, 0)
                }
                else
                {
                }
                sqlite3_finalize(_stmt)
            }
            else { }
            if _sessionId == 0
            {
                return
            }
            let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_rounds") ?? 1
            let _sqlInsert = """
                INSERT INTO ladder_rounds (
                    id, session_id, level, ended_at, accuracy, avg_response_time_seconds,
                    cards_answered, cards_correct, result
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
            if sqlite3_prepare_v2(_db, _sqlInsert, -1, &_stmt, nil) == SQLITE_OK
            {
                let _now = ISO8601DateFormatter().string(from: Date())
                sqlite3_bind_int64(_stmt, 1, _nextId)
                sqlite3_bind_int64(_stmt, 2, _sessionId)
                sqlite3_bind_int64(_stmt, 3, sqlite3_int64(level))
                sqlite3_bind_text(_stmt, 4, (_now as NSString).utf8String, -1, sqliteTransient)
                sqlite3_bind_double(_stmt, 5, accuracy)
                sqlite3_bind_double(_stmt, 6, avgResponseTime)
                sqlite3_bind_int64(_stmt, 7, sqlite3_int64(cardsAnswered))
                sqlite3_bind_int64(_stmt, 8, sqlite3_int64(cardsCorrect))
                sqlite3_bind_text(_stmt, 9, (result as NSString).utf8String, -1, sqliteTransient)
                let _result = sqlite3_step(_stmt)
                if _result == SQLITE_DONE
                {
                    let _ = _nextId
                }
                else
                {
                    let _ = String(cString: sqlite3_errmsg(_db))
                }
                sqlite3_finalize(_stmt)
            }
            else
            {
                let _ = String(cString: sqlite3_errmsg(_db))
                // print("[DAO ERROR] ladderSessionDao: failed to prepare insert statement error=\(_)")
            }
        }
    }


    // ends active session using an existing database connection (for use with GameSessionTracker)
    func endActiveSessionWithConnection(db: OpaquePointer?, userId: Int, setId: Int) -> Int64?
    {
        guard let _db = db else { return nil }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        var _stmt: OpaquePointer?
        let _sqlSelect = "SELECT id FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        var _rowId: Int64 = 0
        if sqlite3_prepare_v2(_db, _sqlSelect, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _rowId = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            let _ = String(cString: sqlite3_errmsg(_db))
            return nil
        }
        if _rowId == 0
        {
            return nil
        }
        let _sqlUpdate = "UPDATE ladder_sessions SET ended_at=? WHERE id=?;"
        if sqlite3_prepare_v2(_db, _sqlUpdate, -1, &_stmt, nil) == SQLITE_OK
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_text(_stmt, 1, (_now as NSString).utf8String, -1, sqliteTransient)
            sqlite3_bind_int64(_stmt, 2, _rowId)
            let _result = sqlite3_step(_stmt)
            if _result == SQLITE_DONE
            {
                sqlite3_finalize(_stmt)
                return _rowId
            }
            else
            {
                let _ = String(cString: sqlite3_errmsg(_db))
                sqlite3_finalize(_stmt)
                return nil
            }
        }
        else
        {
            let _ = String(cString: sqlite3_errmsg(_db))
            return nil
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
            // print("[DAO ERROR] ladderSessionDao: database ensure failed: \(error)")
            return nil
        }
        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            // print("[DAO ERROR] ladderSessionDao: failed to open database")
            return nil
        }
        defer
        {
            if let _db { sqlite3_close(_db) }
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        var _stmt: OpaquePointer?
        let _sqlSelect = "SELECT id FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        var _rowId: Int64 = 0
        if sqlite3_prepare_v2(_db, _sqlSelect, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _rowId = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            let _ = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] ladderSessionDao: failed to prepare select statement error=\(_)")
            return nil
        }
        if _rowId == 0
        {
            // print("ladderSessionDao: no active session to end for userId=\(userId), setId=\(setId)")
            return nil
        }
        let _sqlUpdate = "UPDATE ladder_sessions SET ended_at=? WHERE id=?;"
        if sqlite3_prepare_v2(_db, _sqlUpdate, -1, &_stmt, nil) == SQLITE_OK
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_text(_stmt, 1, (_now as NSString).utf8String, -1, sqliteTransient)
            sqlite3_bind_int64(_stmt, 2, _rowId)
            let _result = sqlite3_step(_stmt)
            if _result == SQLITE_DONE
            {
                // print("ladderSessionDao: closed active session id=\(_rowId)")
                sqlite3_finalize(_stmt)
                return _rowId
            }
            else
            {
                let _ = String(cString: sqlite3_errmsg(_db))
                // print("[DAO ERROR] ladderSessionDao: failed to end session result=\(_result), error=\(_)")
                sqlite3_finalize(_stmt)
                return nil
            }
        }
        else
        {
            let _ = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] ladderSessionDao: failed to prepare update statement error=\(_)")
            return nil
        }
    }

    // closes the current session asynchronously for backward compatibility purposes
    func endSession(userId: Int, setId: Int)
    {
        // print("ladderSessionDao: endSession called - userId=\(userId), setId=\(setId)")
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
            var _db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
            {
                return
            }
            defer { if let _db { sqlite3_close(_db) } }
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            var _stmt: OpaquePointer?
            let _sqlSelect = "SELECT id FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var _rowId: Int64 = 0
            if sqlite3_prepare_v2(_db, _sqlSelect, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _rowId = sqlite3_column_int64(_stmt, 0)
                    // print("ladderSessionDao: found active session id=\(_rowId), ending it now")
                }
                sqlite3_finalize(_stmt)
            }
            else { }
            if _rowId == 0
            {
                // print("ladderSessionDao: no active session to end (already ended or doesn't exist)")
                return
            }
            let _sqlUpdate = "UPDATE ladder_sessions SET ended_at=? WHERE id=?;"
            if sqlite3_prepare_v2(_db, _sqlUpdate, -1, &_stmt, nil) == SQLITE_OK
            {
                let _now = ISO8601DateFormatter().string(from: Date())
                sqlite3_bind_text(_stmt, 1, (_now as NSString).utf8String, -1, sqliteTransient)
                sqlite3_bind_int64(_stmt, 2, _rowId)
                let _result = sqlite3_step(_stmt)
                if _result == SQLITE_DONE
                {
                    // print("ladderSessionDao: successfully ended session id=\(_rowId)")
                }
                else
                {
                    let _ = String(cString: sqlite3_errmsg(_db))
                    // print("[DAO ERROR] ladderSessionDao: failed to end session result=\(_result), error=\(_)")
                }
                sqlite3_finalize(_stmt)
            }
            else
            {
                let _ = String(cString: sqlite3_errmsg(_db))
                // print("[DAO ERROR] ladderSessionDao: failed to prepare update statement error=\(_)")
            }
        }
    }

    // runs complete persistence for a round in a db transaction, updating stats, flashcard progress, set progress and theta
    func persistRoundTransactionally(
        userId: Int,
        setId: Int,
        level: Int,
        summary: RoundSummary,
        cards: [LadderCard]
    ) -> Result<(Int64, Int64), LadderPersistenceError>
    {
        // print("[dao] persistRoundTransactionally called - userId=\(userId), setId=\(setId), level=\(level)")
        logLadderRoundsColumnsOnce()
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            let _msg = "failed to ensure database exists: \(error.localizedDescription)"
            // print("[DAO ERROR] \(_msg)")
            return .failure(.databaseError(_msg))
        }
        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            let _msg = "failed to open database"
            // print("[DAO ERROR] \(_msg)")
            return .failure(.databaseError(_msg))
        }
        defer
        {
            if let _db { sqlite3_close(_db) }
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        if sqlite3_exec(_db, "BEGIN TRANSACTION;", nil, nil, nil) != SQLITE_OK
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] failed to begin transaction: \(_msg)")
            return .failure(.databaseError("failed to begin transaction: \(_msg)"))
        }
        // print("[dao] transaction started")
        func rollback(_msg: String) -> Result<(Int64, Int64), LadderPersistenceError>
        {
            _ = sqlite3_exec(_db, "ROLLBACK;", nil, nil, nil)
            // print("[DAO ERROR] \(_msg)")
            return .failure(.databaseError(_msg))
        }
        var _sessionId: Int64 = 0
        var _stmt: OpaquePointer?
        let _sqlSelect = "SELECT id, total_rounds, highest_level_reached, total_score FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        if sqlite3_prepare_v2(_db, _sqlSelect, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _sessionId = sqlite3_column_int64(_stmt, 0)
                let _ = sqlite3_column_int64(_stmt, 1)
                let _ = sqlite3_column_int64(_stmt, 2)
                let _ = sqlite3_column_double(_stmt, 3)
                // print("[dao] found existing session: id=\(_sessionId), rounds=\(_), highest=\(_), score=\(_)")
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] failed to query session: \(_msg)")
            return rollback(_msg: "failed to query session: \(_msg)")
        }
        if _sessionId == 0
        {
            let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_sessions") ?? 1
            let _sqlInsert = "INSERT INTO ladder_sessions (id, user_id, set_id, started_at, total_rounds, highest_level_reached, total_score) VALUES (?, ?, ?, ?, 0, 1, 0.0);"
            if sqlite3_prepare_v2(_db, _sqlInsert, -1, &_stmt, nil) == SQLITE_OK
            {
                let _now = ISO8601DateFormatter().string(from: Date())
                sqlite3_bind_int64(_stmt, 1, _nextId)
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 3, sqlite3_int64(setId))
                sqlite3_bind_text(_stmt, 4, (_now as NSString).utf8String, -1, sqliteTransient)
                if sqlite3_step(_stmt) == SQLITE_DONE
                {
                    _sessionId = _nextId
                    // print("[dao] created new session: id=\(_sessionId)")
                }
                else
                {
                    let _msg = String(cString: sqlite3_errmsg(_db))
                    // print("[DAO ERROR] failed to insert session: \(_msg)")
                    sqlite3_finalize(_stmt)
                    return rollback(_msg: "failed to insert session: \(_msg)")
                }
                sqlite3_finalize(_stmt)
            }
            else
            {
                let _msg = String(cString: sqlite3_errmsg(_db))
                // print("[DAO ERROR] failed to prepare session insert: \(_msg)")
                return rollback(_msg: "failed to prepare session insert: \(_msg)")
            }
        }
        let _sqlUpdate = """
            UPDATE ladder_sessions
            SET total_rounds = total_rounds + 1,
                highest_level_reached = MAX(highest_level_reached, ?),
                total_score = total_score + ?
            WHERE id = ?;
        """
        if sqlite3_prepare_v2(_db, _sqlUpdate, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(level))
            sqlite3_bind_double(_stmt, 2, summary.compositeScore)
            sqlite3_bind_int64(_stmt, 3, _sessionId)
            if sqlite3_step(_stmt) == SQLITE_DONE
            {
                let _ = sqlite3_changes(_db)
                // print("[dao] updated session id=\(_sessionId), changes=\(_)")
            }
            else
            {
                let _msg = String(cString: sqlite3_errmsg(_db))
                // print("[DAO ERROR] failed to update session: \(_msg)")
                sqlite3_finalize(_stmt)
                return rollback(_msg: "failed to update session: \(_msg)")
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] failed to prepare session update: \(_msg)")
            return rollback(_msg: "failed to prepare session update: \(_msg)")
        }
        let _nextRoundId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_rounds") ?? 1
        let _sqlRoundInsert = """
            INSERT INTO ladder_rounds (
                id, session_id, level, ended_at, accuracy, avg_response_time_seconds,
                cards_answered, cards_correct, result
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        var _roundId: Int64 = 0
        if sqlite3_prepare_v2(_db, _sqlRoundInsert, -1, &_stmt, nil) == SQLITE_OK
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_int64(_stmt, 1, _nextRoundId)
            sqlite3_bind_int64(_stmt, 2, _sessionId)
            sqlite3_bind_int64(_stmt, 3, sqlite3_int64(level))
            sqlite3_bind_text(_stmt, 4, (_now as NSString).utf8String, -1, sqliteTransient)
            sqlite3_bind_double(_stmt, 5, summary.accuracy)
            sqlite3_bind_double(_stmt, 6, summary.averageResponseTime)
            sqlite3_bind_int64(_stmt, 7, sqlite3_int64(summary.cardsAnswered))
            sqlite3_bind_int64(_stmt, 8, sqlite3_int64(summary.cardsCorrect))
            sqlite3_bind_text(_stmt, 9, (summary.result.databaseValue as NSString).utf8String, -1, sqliteTransient)
            if sqlite3_step(_stmt) == SQLITE_DONE
            {
                _roundId = _nextRoundId
                // print("[dao] inserted round: id=\(_roundId), level=\(level), accuracy=\(String(format: "%.2f", summary.accuracy)), cards=\(summary.cardsCorrect)/\(summary.cardsAnswered)")
            }
            else
            {
                let _msg = String(cString: sqlite3_errmsg(_db))
                // print("[DAO ERROR] failed to insert round: \(_msg)")
                sqlite3_finalize(_stmt)
                return rollback(_msg: "failed to insert round: \(_msg)")
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] failed to prepare round insert: \(_msg)")
            return rollback(_msg: "failed to prepare round insert: \(_msg)")
        }
        let _answeredCards = cards.filter { $0.isCorrect != nil && $0.flashcardId != nil }
        let _sqlItemInsert = """
            INSERT INTO ladder_round_items (
                id, round_id, flashcard_id, response_time_seconds, is_correct,
                difficulty, sm2_quality_q
            ) VALUES (?, ?, ?, ?, ?, ?, ?);
        """
        let _scheduler = SM2Scheduler()
        var _itemsInserted = 0
        var _flashcardsUpdated = 0
        
        // Process each answered card: SM2 update first, then insert round item
        for card in _answeredCards
        {
            // Step 1: Resolve flashcardId (skip if nil)
            guard let _flashcardId = card.flashcardId else { continue }
            
            // Step 2: Determine q from the round card (fallback q=0 if absent)
            let _q = card.sm2Quality ?? 0
            
            // Step 3: Map q to Evaluation via helper (4/5 → .good, 3 → .hard, else .blackout)
            let _eval: Evaluation
            switch _q
            {
                case 5: _eval = Evaluation(score: .perfect)
                case 4: _eval = Evaluation(score: .good)
                case 3: _eval = Evaluation(score: .hard)
                case 2: _eval = Evaluation(score: .nearMiss)
                case 1: _eval = Evaluation(score: .blackout)
                default: _eval = Evaluation(score: .blackout)
            }
            
            // Step 4: Call SM2Scheduler().updateProgressWithConnection using the same DB connection
            _scheduler.updateProgressWithConnection(
                db: _db,
                for: _flashcardId,
                userId: userId,
                evaluation: _eval,
                skipSetProgressUpdate: true,
                skipDifficultyUpdate: true
            )
            _flashcardsUpdated += 1
            
            // Step 5: INSERT into ladder_round_items with that exact q
            guard let _isCorrect = card.isCorrect,
                  let _responseTime = card.responseTime
            else { continue }
            let _nextItemId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_round_items") ?? 1
            if sqlite3_prepare_v2(_db, _sqlItemInsert, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _nextItemId)
                sqlite3_bind_int64(_stmt, 2, _roundId)
                sqlite3_bind_int64(_stmt, 3, sqlite3_int64(_flashcardId))
                sqlite3_bind_double(_stmt, 4, _responseTime)
                sqlite3_bind_int(_stmt, 5, _isCorrect ? 1 : 0)
                sqlite3_bind_double(_stmt, 6, card.difficulty)
                sqlite3_bind_int(_stmt, 7, Int32(_q))
                if sqlite3_step(_stmt) == SQLITE_DONE
                {
                    _itemsInserted += 1
                    // print("[DAO] card \(_flashcardId) q=\(_q) isCorrect=\(_isCorrect) rt=\(_responseTime) — SM2 updated, item inserted")
                    
                    // Update flashcard_progress.avg_difficulty with time-adjusted difficulty
                    self.updateFlashcardProgressDifficulty(db: _db, flashcardId: _flashcardId, userId: userId, timeAdjustedDifficulty: card.difficulty)
                }
                else
                {
                    let _msg = String(cString: sqlite3_errmsg(_db))
                    // print("[DAO ERROR] failed to insert round item for flashcard \(_flashcardId): \(_msg)")
                    sqlite3_finalize(_stmt)
                    return rollback(_msg: "failed to insert round item for flashcard \(_flashcardId): \(_msg)")
                }
                sqlite3_finalize(_stmt)
            }
            else
            {
                let _msg = String(cString: sqlite3_errmsg(_db))
                // print("[DAO ERROR] failed to prepare round item insert: \(_msg)")
                return rollback(_msg: "failed to prepare round item insert: \(_msg)")
            }
        }
        // print("[dao] updated flashcard_progress for \(_flashcardsUpdated) cards, inserted \(_itemsInserted) round items")
        var _setTotalAttempts: Int64 = 0
        var _setCorrectAttempts: Int64 = 0
        var _setAvgDifficulty: Double = 0.0
        var _dueToday: Int64 = 0
        let _sqlAgg = """
            SELECT 
                IFNULL(SUM(total_attempts),0),
                IFNULL(SUM(correct_attempts),0),
                IFNULL(AVG(NULLIF(avg_difficulty,0.0)),0.0)
            FROM flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id=? AND f.set_id=?;
        """
        if sqlite3_prepare_v2(_db, _sqlAgg, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _setTotalAttempts = sqlite3_column_int64(_stmt, 0)
                _setCorrectAttempts = sqlite3_column_int64(_stmt, 1)
                _setAvgDifficulty = sqlite3_column_double(_stmt, 2)
                // print("[DAO] Aggregated from flashcard_progress: attempts=\(_setTotalAttempts), correct=\(_setCorrectAttempts), difficulty=\(String(format: "%.2f", _setAvgDifficulty))")
            }
            else
            {
                // print("[DAO] No flashcard_progress records found for aggregation")
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] failed to aggregate flashcard_progress: \(_msg)")
            return rollback(_msg: "failed to aggregate flashcard_progress: \(_msg)")
        }
        let _sqlDue = """
            SELECT 
                SUM(CASE WHEN p.next_due_at IS NULL OR date(p.next_due_at) = date('now') THEN 1 ELSE 0 END) AS due_today
            FROM flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id=? AND f.set_id=?;
        """
        if sqlite3_prepare_v2(_db, _sqlDue, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _dueToday = sqlite3_column_int64(_stmt, 0)
                // print("[DAO] Computed due count: \(_dueToday) cards due today")
            }
            else
            {
                // print("[DAO] No due count query result")
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] failed to compute due counts: \(_msg)")
            return rollback(_msg: "failed to compute due counts: \(_msg)")
        }
        // Session counting is now handled in ML.swift updateUserSetProgress()
        // This function only handles round persistence, not session counting
        let _sqlUpsert = """
            INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
            VALUES (?,?,?,?,?,?,?)
            ON CONFLICT(user_id, set_id) DO UPDATE SET
                last_reviewed_at=excluded.last_reviewed_at,
                total_attempts=excluded.total_attempts,
                correct_attempts=excluded.correct_attempts,
                avg_difficulty=excluded.avg_difficulty,
                cards_due_today=excluded.cards_due_today;
        """
        if sqlite3_prepare_v2(_db, _sqlUpsert, -1, &_stmt, nil) == SQLITE_OK
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            sqlite3_bind_text(_stmt, 3, (_now as NSString).utf8String, -1, sqliteTransient)
            sqlite3_bind_int64(_stmt, 4, _setTotalAttempts)
            sqlite3_bind_int64(_stmt, 5, _setCorrectAttempts)
            sqlite3_bind_double(_stmt, 6, _setAvgDifficulty)
            sqlite3_bind_int64(_stmt, 7, _dueToday)
            if sqlite3_step(_stmt) == SQLITE_DONE
            {
                let _ = sqlite3_changes(_db)
                // print("[dao] updated set_progress: attempts=\(_setTotalAttempts), correct=\(_setCorrectAttempts), difficulty=\(String(format: "%.2f", _setAvgDifficulty)), due=\(_dueToday), changes=\(_)")
            }
            else
            {
                let _msg = String(cString: sqlite3_errmsg(_db))
                // print("[DAO ERROR] failed to upsert set_progress: \(_msg)")
                sqlite3_finalize(_stmt)
                return rollback(_msg: "failed to upsert set_progress: \(_msg)")
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] failed to prepare set_progress upsert: \(_msg)")
            return rollback(_msg: "failed to prepare set_progress upsert: \(_msg)")
        }
        // Get current theta for calibration
        var _currentTheta: Double = 0.0
        var _thetaStmt: OpaquePointer?
        let _sqlTheta = "SELECT user_theta FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        if sqlite3_prepare_v2(_db, _sqlTheta, -1, &_thetaStmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_thetaStmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_thetaStmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_thetaStmt) == SQLITE_ROW
            {
                _currentTheta = sqlite3_column_double(_thetaStmt, 0)
            }
            sqlite3_finalize(_thetaStmt)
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
        if sqlite3_exec(_db, "COMMIT;", nil, nil, nil) != SQLITE_OK
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] failed to commit: \(_msg)")
            return rollback(_msg: "failed to commit: \(_msg)")
        }
        // print("[dao] transaction committed successfully - sessionId=\(_sessionId), roundId=\(_roundId)")
        return .success((sessionId: _sessionId, roundId: _roundId))
    }

    // Static helper for Rasch model prediction: P(theta, d) = 1 / (1 + exp(-(theta - d)))
    private static func predictedP(theta: Double, difficulty: Double) -> Double
    {
        let _raw = 1.0 / (1.0 + exp(-(theta - difficulty)))
        return max(0.05, min(0.95, _raw))
    }
    
    // calculates and updates user_theta for a set using exponential moving average on Rasch MSE
    private func computeAndUpdateUserTheta(
        db: OpaquePointer?,
        userId: Int,
        setId: Int,
        cards: [LadderCard],
        currentTheta: Double = 0.0
    ) -> Bool
    {
        guard let _db = db else { return false }
        var _signedErrors: [Double] = []
        for card in cards
        {
            guard let _isCorrect = card.isCorrect else { continue }
            // Use Rasch model prediction: P(theta, d) = 1 / (1 + exp(-(theta - d)))
            let _predicted = LadderSessionDao.predictedP(theta: currentTheta, difficulty: card.difficulty)
            let _actual = _isCorrect ? 1.0 : 0.0
            let _err = _actual - _predicted
            _signedErrors.append(_err)
        }
        if _signedErrors.isEmpty
        {
            // print("[dao] no answered cards for theta computation")
            return true
        }
        let _meanError = _signedErrors.reduce(0, +) / Double(_signedErrors.count)
        var _stmt: OpaquePointer?
        var _oldTheta: Double = 0.0
        let _sqlSelect = "SELECT user_theta FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        if sqlite3_prepare_v2(_db, _sqlSelect, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _oldTheta = sqlite3_column_double(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            let _ = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] failed to query existing theta: \(_)")
            return false
        }
        let _lambda = 0.5  // Learning rate λ=0.5
        var _newTheta = _oldTheta * (1 - _lambda) + _meanError * _lambda
        _newTheta = max(-3.0, min(3.0, _newTheta))
        let _sqlUpdate = "UPDATE set_progress SET user_theta=? WHERE user_id=? AND set_id=?;"
        if sqlite3_prepare_v2(_db, _sqlUpdate, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_double(_stmt, 1, _newTheta)
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 3, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_DONE
            {
                // print("[DAO] user_theta updated to \(String(format: "%.3f", _newTheta)) for user \(userId), set \(setId)")
                sqlite3_finalize(_stmt)
                return true
            }
            else
            {
                let _ = String(cString: sqlite3_errmsg(_db))
                // print("[DAO ERROR] failed to update user_theta: \(_)")
                sqlite3_finalize(_stmt)
                return false
            }
        }
        else
        {
            let _ = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] failed to prepare theta update: \(_)")
            return false
        }
    }

    // inserts an aborted round without running SM-2 updates, returns round id or error
    func persistAbortedRound(
        userId: Int,
        setId: Int,
        level: Int,
        cardsAnswered: Int,
        answeredCards: [LadderCard]
    ) -> Result<Int64, LadderPersistenceError>
    {
        // print("[dao] persistAbortedRound called - userId=\(userId), setId=\(setId), level=\(level), answered=\(cardsAnswered)")
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            let _msg = "failed to ensure database exists: \(error.localizedDescription)"
            // print("[DAO ERROR] \(_msg)")
            return .failure(.databaseError(_msg))
        }
        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            let _msg = "failed to open database"
            // print("[DAO ERROR] \(_msg)")
            return .failure(.databaseError(_msg))
        }
        defer { if let _db { sqlite3_close(_db) } }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        if sqlite3_exec(_db, "BEGIN TRANSACTION;", nil, nil, nil) != SQLITE_OK
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] failed to begin transaction: \(_msg)")
            return .failure(.databaseError("failed to begin transaction: \(_msg)"))
        }
        // print("[dao] transaction started for aborted round")
        func rollback(_msg: String) -> Result<Int64, LadderPersistenceError>
        {
            _ = sqlite3_exec(_db, "ROLLBACK;", nil, nil, nil)
            // print("[DAO ERROR] \(_msg)")
            return .failure(.databaseError(_msg))
        }
        var _sessionId: Int64 = 0
        var _stmt: OpaquePointer?
        let _sqlSelect = "SELECT id FROM ladder_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
        if sqlite3_prepare_v2(_db, _sqlSelect, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _sessionId = sqlite3_column_int64(_stmt, 0)
                // print("[dao] found existing session: id=\(_sessionId)")
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] failed to query session: \(_msg)")
            return rollback(_msg: "failed to query session: \(_msg)")
        }
        if _sessionId == 0
        {
            let _nextId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_sessions") ?? 1
            let _sqlInsert = "INSERT INTO ladder_sessions (id, user_id, set_id, started_at, total_rounds, highest_level_reached, total_score) VALUES (?, ?, ?, ?, 0, 1, 0.0);"
            if sqlite3_prepare_v2(_db, _sqlInsert, -1, &_stmt, nil) == SQLITE_OK
            {
                let _now = ISO8601DateFormatter().string(from: Date())
                sqlite3_bind_int64(_stmt, 1, _nextId)
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 3, sqlite3_int64(setId))
                sqlite3_bind_text(_stmt, 4, (_now as NSString).utf8String, -1, sqliteTransient)
                if sqlite3_step(_stmt) == SQLITE_DONE
                {
                    _sessionId = _nextId
                    // print("[dao] created new session for aborted round: id=\(_sessionId)")
                }
                else
                {
                    let _msg = String(cString: sqlite3_errmsg(_db))
                    // print("[DAO ERROR] failed to insert session: \(_msg)")
                    sqlite3_finalize(_stmt)
                    return rollback(_msg: "failed to insert session: \(_msg)")
                }
                sqlite3_finalize(_stmt)
            }
            else
            {
                let _msg = String(cString: sqlite3_errmsg(_db))
                // print("[DAO ERROR] failed to prepare session insert: \(_msg)")
                return rollback(_msg: "failed to prepare session insert: \(_msg)")
            }
        }
        let _nextRoundId = DatabaseManager.nextAvailableId(db: _db, table: "ladder_rounds") ?? 1
        let _sqlInsertRound = """
            INSERT INTO ladder_rounds (
                id, session_id, level, ended_at, accuracy, avg_response_time_seconds,
                cards_answered, cards_correct, result
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        var _roundId: Int64 = 0
        let _correctCount = answeredCards.filter { $0.isCorrect == true }.count
        let _accuracy = cardsAnswered > 0 ? Double(_correctCount) / Double(cardsAnswered) : 0.0
        let _responseTimes = answeredCards.compactMap { $0.responseTime }
        let _avgResponseTime = _responseTimes.isEmpty ? 0.0 : _responseTimes.reduce(0, +) / Double(_responseTimes.count)
        if sqlite3_prepare_v2(_db, _sqlInsertRound, -1, &_stmt, nil) == SQLITE_OK
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_int64(_stmt, 1, _nextRoundId)
            sqlite3_bind_int64(_stmt, 2, _sessionId)
            sqlite3_bind_int64(_stmt, 3, sqlite3_int64(level))
            sqlite3_bind_text(_stmt, 4, (_now as NSString).utf8String, -1, sqliteTransient)
            sqlite3_bind_double(_stmt, 5, _accuracy)
            sqlite3_bind_double(_stmt, 6, _avgResponseTime)
            sqlite3_bind_int64(_stmt, 7, sqlite3_int64(cardsAnswered))
            sqlite3_bind_int64(_stmt, 8, sqlite3_int64(_correctCount))
            sqlite3_bind_text(_stmt, 9, ("aborted" as NSString).utf8String, -1, sqliteTransient)
            if sqlite3_step(_stmt) == SQLITE_DONE
            {
                _roundId = _nextRoundId
                // print("[dao] inserted aborted round: id=\(_roundId), level=\(level), answered=\(cardsAnswered), correct=\(_correctCount)")
            }
            else
            {
                let _msg = String(cString: sqlite3_errmsg(_db))
                // print("[DAO ERROR] failed to insert aborted round: \(_msg)")
                sqlite3_finalize(_stmt)
                return rollback(_msg: "failed to insert aborted round: \(_msg)")
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] failed to prepare aborted round insert: \(_msg)")
            return rollback(_msg: "failed to prepare aborted round insert: \(_msg)")
        }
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
            if sqlite3_prepare_v2(_db, _sqlInsertItem, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _nextItemId)
                sqlite3_bind_int64(_stmt, 2, _roundId)
                sqlite3_bind_int64(_stmt, 3, sqlite3_int64(_flashcardId))
                sqlite3_bind_double(_stmt, 4, _responseTime)
                sqlite3_bind_int(_stmt, 5, _isCorrect ? 1 : 0)
                sqlite3_bind_double(_stmt, 6, card.difficulty)
                sqlite3_bind_int(_stmt, 7, Int32(_sm2Quality))
                if sqlite3_step(_stmt) == SQLITE_DONE
                {
                    _itemsInserted += 1
                }
                else
                {
                    let _msg = String(cString: sqlite3_errmsg(_db))
                    // print("[DAO ERROR] failed to insert aborted round item for flashcard \(_flashcardId): \(_msg)")
                    sqlite3_finalize(_stmt)
                    return rollback(_msg: "failed to insert aborted round item for flashcard \(_flashcardId): \(_msg)")
                }
                sqlite3_finalize(_stmt)
            }
            else
            {
                let _msg = String(cString: sqlite3_errmsg(_db))
                // print("[DAO ERROR] failed to prepare aborted round item insert: \(_msg)")
                return rollback(_msg: "failed to prepare aborted round item insert: \(_msg)")
            }
        }
        // print("[dao] inserted \(_itemsInserted) round items for aborted round")
        if sqlite3_exec(_db, "COMMIT;", nil, nil, nil) != SQLITE_OK
        {
            let _msg = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] failed to commit: \(_msg)")
            return rollback(_msg: "failed to commit: \(_msg)")
        }
        // print("[dao] aborted round transaction committed - sessionId=\(_sessionId), roundId=\(_roundId)")
        return .success(_roundId)
    }
    
    // Updates flashcard_progress.avg_difficulty with time-adjusted difficulty
    private func updateFlashcardProgressDifficulty(db: OpaquePointer?, flashcardId: Int, userId: Int, timeAdjustedDifficulty: Double)
    {
        guard let _db = db else { return }
        
        var _stmt: OpaquePointer?
        
        // Get current avg_difficulty to calculate simple average
        let _selectSQL = "SELECT avg_difficulty FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
        var _existingDifficulty: Double = 0.0
        var _recordExists = false
        
        if sqlite3_prepare_v2(_db, _selectSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(flashcardId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _existingDifficulty = sqlite3_column_double(_stmt, 0)
                _recordExists = true
            }
            sqlite3_finalize(_stmt)
        }
        
        let _newDifficulty: Double
        if _recordExists && _existingDifficulty > 0.0
        {
            // EMA: new = α * new_value + (1-α) * old_value
            // α = 0.3 for responsive tracking
            let alpha: Double = 0.3
            _newDifficulty = alpha * timeAdjustedDifficulty + (1.0 - alpha) * _existingDifficulty
        }
        else
        {
            // First attempt - use time-adjusted difficulty directly
            _newDifficulty = timeAdjustedDifficulty
        }
        
        // Update the avg_difficulty field only (don't touch other fields)
        let _updateSQL = "UPDATE flashcard_progress SET avg_difficulty=? WHERE user_id=? AND flashcard_id=?;"
        
        if sqlite3_prepare_v2(_db, _updateSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_double(_stmt, 1, _newDifficulty)
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 3, sqlite3_int64(flashcardId))
            
            if sqlite3_step(_stmt) == SQLITE_DONE
            {
                // print("[MemoryLadder] Updated flashcard_progress.avg_difficulty for card \(flashcardId): \(String(format: "%.6f", _newDifficulty)) (was: \(String(format: "%.6f", _existingDifficulty)), EMA α=0.3)")
            }
            else
            {
                let _ = String(cString: sqlite3_errmsg(_db))
                // print("[DAO ERROR] Failed to update flashcard_progress.avg_difficulty: \(_)")
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            let _ = String(cString: sqlite3_errmsg(_db))
            // print("[DAO ERROR] Failed to prepare flashcard_progress update: \(_)")
        }
    }
    
    // MARK: - Analytics Queries
    
    /// Get comprehensive analytics data for Memory Ladder sessions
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
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            print("[ML][DAO ERROR] Failed to open database")
            return nil
        }
        defer { if let _db { sqlite3_close(_db) } }
        
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var _stmt: OpaquePointer?
        
        // Get aggregated stats (setId == 0 means "All Sets")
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
        var _highestLevel: Int = 1
        var _avgLevel: Double = 1.0
        var _totalScore: Double = 0.0
        var _avgScore: Double = 0.0
        
        if sqlite3_prepare_v2(_db, _statsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if setId != 0
            {
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            }
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _totalSessions = Int(sqlite3_column_int64(_stmt, 0))
                _totalRounds = Int(sqlite3_column_int64(_stmt, 1))
                _highestLevel = Int(sqlite3_column_int64(_stmt, 2))
                _avgLevel = sqlite3_column_double(_stmt, 3)
                _totalScore = sqlite3_column_double(_stmt, 4)
                _avgScore = sqlite3_column_double(_stmt, 5)
            }
            sqlite3_finalize(_stmt)
        }
        
        // Get recent sessions (setId == 0 means "All Sets")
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
        
        var _recentSessions: [MLSessionSummary] = []
        
        if sqlite3_prepare_v2(_db, _recentSessionsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if setId != 0
            {
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            }
            
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _sessionId = sqlite3_column_int64(_stmt, 0)
                let _rounds = Int(sqlite3_column_int64(_stmt, 1))
                let _level = Int(sqlite3_column_int64(_stmt, 2))
                let _score = sqlite3_column_double(_stmt, 3)
                
                var _startDate = Date()
                if let _startStr = sqlite3_column_text(_stmt, 4)
                {
                    let _startString = String(cString: _startStr)
                    if let _date = ISO8601DateFormatter().date(from: _startString)
                    {
                        _startDate = _date
                    }
                }
                
                var _endDate: Date?
                if let _endStr = sqlite3_column_text(_stmt, 5)
                {
                    let _endString = String(cString: _endStr)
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
            sqlite3_finalize(_stmt)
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
    
    /// Get all sessions for a user and set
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
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            print("[ML][DAO ERROR] Failed to open database")
            return []
        }
        defer { if let _db { sqlite3_close(_db) } }
        
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var _stmt: OpaquePointer?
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
        
        if sqlite3_prepare_v2(_db, _sessionsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if setId != 0
            {
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            }
            
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _sessionId = sqlite3_column_int64(_stmt, 0)
                let _rounds = Int(sqlite3_column_int64(_stmt, 1))
                let _level = Int(sqlite3_column_int64(_stmt, 2))
                let _score = sqlite3_column_double(_stmt, 3)
                
                var _startDate = Date()
                if let _startStr = sqlite3_column_text(_stmt, 4)
                {
                    let _startString = String(cString: _startStr)
                    if let _date = ISO8601DateFormatter().date(from: _startString)
                    {
                        _startDate = _date
                    }
                }
                
                var _duration: TimeInterval?
                if let _endStr = sqlite3_column_text(_stmt, 5)
                {
                    let _endString = String(cString: _endStr)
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
            sqlite3_finalize(_stmt)
        }
        
        return _sessions
    }
    
    /// Get detailed information for a specific session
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
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            print("[ML][DAO ERROR] Failed to open database")
            return nil
        }
        defer { if let _db { sqlite3_close(_db) } }
        
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        var _stmt: OpaquePointer?
        
        // Get session info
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
        
        if sqlite3_prepare_v2(_db, _sessionSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sessionId)
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _totalRounds = Int(sqlite3_column_int64(_stmt, 0))
                _highestLevel = Int(sqlite3_column_int64(_stmt, 1))
                _totalScore = sqlite3_column_double(_stmt, 2)
                
                if let _startStr = sqlite3_column_text(_stmt, 3)
                {
                    let _startString = String(cString: _startStr)
                    if let _date = ISO8601DateFormatter().date(from: _startString)
                    {
                        _startDate = _date
                    }
                }
                
                if let _endStr = sqlite3_column_text(_stmt, 4)
                {
                    let _endString = String(cString: _endStr)
                    if let _date = ISO8601DateFormatter().date(from: _endString)
                    {
                        _endDate = _date
                        _duration = _date.timeIntervalSince(_startDate)
                    }
                }
            }
            sqlite3_finalize(_stmt)
        }
        
        // Get rounds for this session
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
        
        if sqlite3_prepare_v2(_db, _roundsSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sessionId)
            
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _roundId = sqlite3_column_int64(_stmt, 0)
                let _level = Int(sqlite3_column_int64(_stmt, 1))
                let _score = sqlite3_column_double(_stmt, 2)
                
                var _roundStartDate = Date()
                if let _startStr = sqlite3_column_text(_stmt, 3)
                {
                    let _startString = String(cString: _startStr)
                    if let _date = ISO8601DateFormatter().date(from: _startString)
                    {
                        _roundStartDate = _date
                    }
                }
                
                var _roundEndDate: Date?
                var _roundDuration: TimeInterval?
                if let _endStr = sqlite3_column_text(_stmt, 4)
                {
                    let _endString = String(cString: _endStr)
                    if let _date = ISO8601DateFormatter().date(from: _endString)
                    {
                        _roundEndDate = _date
                        _roundDuration = _date.timeIntervalSince(_roundStartDate)
                    }
                }
                
                // Get round items for accuracy calculation
                let _itemsSQL = """
                    SELECT COUNT(*) as total, SUM(CASE WHEN is_correct = 1 THEN 1 ELSE 0 END) as correct
                    FROM ladder_round_items 
                    WHERE round_id=?;
                """
                
                var _itemsStmt: OpaquePointer?
                var _cardsAnswered = 0
                var _correctAnswers = 0
                
                if sqlite3_prepare_v2(_db, _itemsSQL, -1, &_itemsStmt, nil) == SQLITE_OK
                {
                    sqlite3_bind_int64(_itemsStmt, 1, _roundId)
                    
                    if sqlite3_step(_itemsStmt) == SQLITE_ROW
                    {
                        _cardsAnswered = Int(sqlite3_column_int64(_itemsStmt, 0))
                        _correctAnswers = Int(sqlite3_column_int64(_itemsStmt, 1))
                    }
                    sqlite3_finalize(_itemsStmt)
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
            sqlite3_finalize(_stmt)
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
