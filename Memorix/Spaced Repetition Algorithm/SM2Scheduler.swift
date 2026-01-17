/*
 * Converted to SQLite.swift
 *
 * Main changes:
 * - Removed `import SQLite3` (kept `import SQLite`)
 * - Removed `SQLITE_TRANSIENT` constant (not needed with SQLite.swift)
 * - Replaced remaining `OpaquePointer?` database handles with `Connection?` from SQLite.swift
 * - Replaced `sqlite3_open`/`sqlite3_close` with `Connection(path)` initialization
 * - Replaced `sqlite3_exec` with `db.run(sql)` for executing SQL statements
 * - Replaced `sqlite3_prepare_v2`/`sqlite3_step`/`sqlite3_finalize` with `db.prepare()` and row iteration
 * - Replaced `sqlite3_column_*` with row index access
 * - Replaced `sqlite3_bind_*` with parameter binding in `db.prepare()` and `db.run()`
 * - Replaced `sqlite3_busy_timeout` with `db.busyTimeout`
 * - All SQL execution now uses raw SQL strings via `db.run()` or `db.prepare()` to keep code readable and "A-Level friendly"
 */

// humanised

import Foundation
import SQLite

public final class SM2Scheduler
{
    public init() {}

    public func nextReview(lastReview: Review, evaluation: Evaluation) -> Review
    {
        let _sm2 = SM2()
        return _sm2.nextReview(
            lastReview: lastReview,
            currentEvaluation: evaluation
        )
    }

    public func updateProgress(
        for flashcardId: Int,
        userId: Int,
        evaluation: Evaluation,
        skipSetProgressUpdate: Bool = false
    )
    {
        print("SM2Scheduler: updateProgress called - flashcardId=\(flashcardId), userId=\(userId), evaluation=\(evaluation.score.rawValue)")

        DatabaseManager.databaseQueue.async
        {
            self.updateProgressSync(
                for: flashcardId,
                userId: userId,
                evaluation: evaluation,
                skipSetProgressUpdate: skipSetProgressUpdate
            )
        }
    }
    
    // synchronous version for batch operations already on the database queue
    internal func updateProgressSync(
        for flashcardId: Int,
        userId: Int,
        evaluation: Evaluation,
        skipSetProgressUpdate: Bool = false
    )
    {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                print("SM2Scheduler: Database ensure failed: \(error)")
                return
            }
            // SQLite.swift: Create connection (replaces sqlite3_open)
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return
            }
            // SQLite.swift: Connection automatically closes when it goes out of scope (no need for sqlite3_close)
            // SQLite.swift: Set busy timeout using db.busyTimeout (replaces sqlite3_busy_timeout)
            _db.busyTimeout = 5.0 // 5 second timeout
        
        updateProgressWithConnection(
            db: _db,
            for: flashcardId,
            userId: userId,
            evaluation: evaluation,
            skipSetProgressUpdate: skipSetProgressUpdate
        )
    }
    
    // SQLite.swift: Converted to use Connection? instead of OpaquePointer?
    // version that uses an existing database connection (for transactional operations)
    public func updateProgressWithConnection(
        db: Connection?,
        for flashcardId: Int,
        userId: Int,
        evaluation: Evaluation,
        skipSetProgressUpdate: Bool = false,
        skipDifficultyUpdate: Bool = false
    )
    {
        guard let _db = db else
        {
            print("[SM2Scheduler ERROR] No database connection provided")
            return
        }
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        try? _db.run("PRAGMA foreign_keys = ON;")

        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // fetch last state
        let _selectSQL = """
            SELECT id, interval_days, ease_factor, streak, total_attempts, correct_attempts, avg_difficulty
            FROM flashcard_progress
            WHERE user_id=? AND flashcard_id=?
            LIMIT 1
            """
        var _rowId: Int64 = 0
        var _lastInterval: Int = 0
        var _lastEF: Double = 2.5
        var _lastStreak: Int = 0
        var _totalAttemptsBefore: Int64 = 0
        var _correctAttemptsBefore: Int64 = 0
        var _oldAvgDifficulty: Double = 0.0
        let _selectStmt = try? _db.prepare(_selectSQL, userId, flashcardId)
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
            
            if let _interval = _row[1] as? Int64
            {
                _lastInterval = Int(_interval)
            }
            else if let _interval = _row[1] as? Int
            {
                _lastInterval = _interval
            }
            
            if let _ef = _row[2] as? Double
            {
                _lastEF = _ef
            }
            else if let _ef = _row[2] as? Int64
            {
                _lastEF = Double(_ef)
            }
            else if let _ef = _row[2] as? Int
            {
                _lastEF = Double(_ef)
            }
            
            if let _streak = _row[3] as? Int64
            {
                _lastStreak = Int(_streak)
            }
            else if let _streak = _row[3] as? Int
            {
                _lastStreak = _streak
            }
            
            if let _attempts = _row[4] as? Int64
            {
                _totalAttemptsBefore = _attempts
            }
            else if let _attempts = _row[4] as? Int
            {
                _totalAttemptsBefore = Int64(_attempts)
            }
            
            if let _correct = _row[5] as? Int64
            {
                _correctAttemptsBefore = _correct
            }
            else if let _correct = _row[5] as? Int
            {
                _correctAttemptsBefore = Int64(_correct)
            }
            
            if let _diff = _row[6] as? Double
            {
                _oldAvgDifficulty = _diff
            }
            else if let _diff = _row[6] as? Int64
            {
                _oldAvgDifficulty = Double(_diff)
            }
            else if let _diff = _row[6] as? Int
            {
                _oldAvgDifficulty = Double(_diff)
            }
            
            #if DEBUG
            print("[SM2Scheduler] Found existing progress record for flashcardId=\(flashcardId), userId=\(userId), rowId=\(_rowId)")
            #endif
        }
        else
        {
            #if DEBUG
            print("[SM2Scheduler] No existing progress record found for flashcardId=\(flashcardId), userId=\(userId) - will create new one")
            #endif
        }

        if _rowId == 0
        {
            // SQLite.swift: Use db.run() with parameter binding and retry mechanism (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            // create a new row if missing - with retry mechanism
            var _insertSuccess = false
            var _retryCount = 0
            let _maxRetries = 3
            
            while !_insertSuccess && _retryCount < _maxRetries
            {
                let _nextProgId = DatabaseManager.nextAvailableId(
                    db: _db,
                    table: "flashcard_progress"
                ) ?? 1
                let _insertSQL = """
                    INSERT INTO flashcard_progress (id, user_id, flashcard_id, interval_days, ease_factor, streak, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty)
                    VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'), 0, 0, 0.0)
                    """
                
                do
                {
                    try _db.run(_insertSQL, _nextProgId, userId, flashcardId, 0, 2.5, 0)
                    _insertSuccess = true
                    #if DEBUG
                    print("[SM2Scheduler] Created new progress record for flashcardId=\(flashcardId), userId=\(userId), progressId=\(_nextProgId)")
                    #endif
                }
                catch
                {
                    // SQLite.swift: Check for constraint errors (code 19 = SQLITE_CONSTRAINT)
                    if case .error(_, let code, _) = error as? SQLite.Result, code == 19
                    {
                        let _error = error.localizedDescription
                        print("[SM2Scheduler ERROR] Constraint violation creating flashcard_progress record (attempt \(_retryCount + 1)): \(_error)")
                    }
                    else
                    {
                        let _error = error.localizedDescription
                        print("[SM2Scheduler ERROR] Failed to create flashcard_progress record (attempt \(_retryCount + 1)): \(_error)")
                    }
                    _retryCount += 1
                    if _retryCount < _maxRetries
                    {
                        // brief delay before retry
                        usleep(100000) // 100ms delay
                    }
                }
            }
            
            // if all retries failed, continue with existing record or skip this flashcard
            if !_insertSuccess
            {
                print("[SM2Scheduler ERROR] All retries failed for flashcardId=\(flashcardId), userId=\(userId) - skipping this flashcard")
                return
            }
            
            // SQLite.swift: Re-fetch id and defaults using db.prepare() (replaces sqlite3_prepare_v2/sqlite3_step)
            // re-fetch id and defaults
            let _refetchStmt = try? _db.prepare(_selectSQL, userId, flashcardId)
            if let _row = _refetchStmt?.makeIterator().next()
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
                
                if let _interval = _row[1] as? Int64
                {
                    _lastInterval = Int(_interval)
                }
                else if let _interval = _row[1] as? Int
                {
                    _lastInterval = _interval
                }
                
                if let _ef = _row[2] as? Double
                {
                    _lastEF = _ef
                }
                else if let _ef = _row[2] as? Int64
                {
                    _lastEF = Double(_ef)
                }
                else if let _ef = _row[2] as? Int
                {
                    _lastEF = Double(_ef)
                }
                
                if let _streak = _row[3] as? Int64
                {
                    _lastStreak = Int(_streak)
                }
                else if let _streak = _row[3] as? Int
                {
                    _lastStreak = _streak
                }
                
                if let _attempts = _row[4] as? Int64
                {
                    _totalAttemptsBefore = _attempts
                }
                else if let _attempts = _row[4] as? Int
                {
                    _totalAttemptsBefore = Int64(_attempts)
                }
                
                if let _correct = _row[5] as? Int64
                {
                    _correctAttemptsBefore = _correct
                }
                else if let _correct = _row[5] as? Int
                {
                    _correctAttemptsBefore = Int64(_correct)
                }
                
                if let _diff = _row[6] as? Double
                {
                    _oldAvgDifficulty = _diff
                }
                else if let _diff = _row[6] as? Int64
                {
                    _oldAvgDifficulty = Double(_diff)
                }
                else if let _diff = _row[6] as? Int
                {
                    _oldAvgDifficulty = Double(_diff)
                }
                
                print("[SM2Scheduler] Successfully re-fetched new record - rowId=\(_rowId)")
            }
            else
            {
                print("[SM2Scheduler ERROR] Failed to re-fetch newly created record")
                return // exit early if re-fetch failed
            }
        }
        
        // ensure we have a valid rowId before proceeding
        guard _rowId != 0 else
        {
            print("[SM2Scheduler ERROR] No valid rowId found, aborting update")
            return
        }

        // build last review and compute next
        let _last = Review(
            intervalDays: Double(_lastInterval),
            correctStreak: _lastStreak,
            easeFactor: _lastEF
        )
        let _next = self.nextReview(lastReview: _last, evaluation: evaluation)
        let _nextIntervalDaysInt = max(1, Int(ceil(_next.intervalDays)))
        let _nextDue = self.isoString(
            for: Calendar.current.date(byAdding: .day, value: _nextIntervalDaysInt, to: Date()) ?? Date()
        )
        
        let _totalBefore = Int(_totalAttemptsBefore)
        let _newTotalAttempts = _totalBefore + 1
        let _recalled = evaluation.score.wasRecalled()
        let _newCorrectAttempts = Int(_correctAttemptsBefore) + (_recalled ? 1 : 0)
        let _newAvgDifficulty: Double
        if skipDifficultyUpdate
        {
            // keep existing avg_difficulty unchanged (will be updated by caller with time-adjusted value)
            _newAvgDifficulty = _oldAvgDifficulty
        }
        else
        {
            // calculate using SM2 quality score
            let _oldWeighted = _oldAvgDifficulty * Double(_totalBefore)
            let _added = Double(evaluation.score.rawValue)
            let _sum = _oldWeighted + _added
            _newAvgDifficulty = _sum / Double(_newTotalAttempts)
        }

        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        // update row
        let _updateSQL = """
            UPDATE flashcard_progress
            SET interval_days=?, ease_factor=?, streak=?, last_reviewed_at=?, next_due_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?
            WHERE id=?
            """
        do
        {
            try _db.run(_updateSQL, _nextIntervalDaysInt, _next.easeFactor, _next.correctStreak, self.isoNow(), _nextDue, _newTotalAttempts, _newCorrectAttempts, _newAvgDifficulty, _rowId)
            print("[SM2Scheduler] Updated flashcard_progress id=\(_rowId) flashcardId=\(flashcardId) attempts=\(_newTotalAttempts) correct=\(_newCorrectAttempts) difficulty=\(String(format: "%.2f", _newAvgDifficulty))")
        }
        catch
        {
            let _msg = error.localizedDescription
            print("[SM2Scheduler ERROR] Failed to update flashcard_progress: \(_msg)")
        }

        // skip set_progress update if requested (e.g., during Memory Ladder gameplay)
        // the caller will batch update set_progress at the end of the round
        guard !skipSetProgressUpdate else
        {
            print("SM2Scheduler: Skipping set_progress update as requested")
            return
        }

        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // update aggregated per-set progress (set_progress) - AFTER individual card update
        // resolve set_id for this flashcard
        var _setIdForFlashcard: Int64 = 0
        let _setIdSQL = """
            SELECT set_id
            FROM flashcards
            WHERE id=?
            LIMIT 1
            """
        let _setIdStmt = try? _db.prepare(_setIdSQL, flashcardId)
        if let _row = _setIdStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _setId = _row[0] as? Int64
            {
                _setIdForFlashcard = _setId
            }
            else if let _setId = _row[0] as? Int
            {
                _setIdForFlashcard = Int64(_setId)
            }
        }
        #if DEBUG
        print("[SM2Scheduler] Found set_id=\(_setIdForFlashcard) for flashcard_id=\(flashcardId)")
        #endif
        if _setIdForFlashcard != 0
        {
            // aggregate totals across all cards in this set for the user
            var _setTotalAttempts: Int64 = 0
            var _setCorrectAttempts: Int64 = 0
            var _setAvgDifficulty: Double = 0.0
            
            // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
            // get all flashcard IDs for this set
            var _flashcardIds: [Int64] = []
            let _getFlashcardIdsSQL = """
                SELECT id
                FROM flashcards
                WHERE set_id=?
                """
            if let _stmt = try? _db.prepare(_getFlashcardIdsSQL, _setIdForFlashcard)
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
            
            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            // calculate totals for each flashcard
            var _totalSum: Int64 = 0
            var _correctSum: Int64 = 0
            var _difficultySum: Double = 0.0
            var _difficultyCount: Int64 = 0
            
            for _flashcardId in _flashcardIds
            {
                let _getProgressSQL = """
                    SELECT total_attempts, correct_attempts, avg_difficulty
                    FROM flashcard_progress
                    WHERE user_id=? AND flashcard_id=?
                    LIMIT 1
                    """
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
            // compute due counts (today only)
            var _dueToday: Int64 = 0
            
            // count cards that are due (NULL or past due date)
            for _flashcardId in _flashcardIds
            {
                let _getDueSQL = """
                    SELECT next_due_at
                    FROM flashcard_progress
                    WHERE user_id=? AND flashcard_id=?
                    LIMIT 1
                    """
                let _dueStmt = try? _db.prepare(_getDueSQL, userId, _flashcardId)
                if let _row = _dueStmt?.makeIterator().next()
                {
                    // SQLite.swift: Read column value using row index (replaces sqlite3_column_text)
                    if let _dueAt = _row[0] as? String
                    {
                        let _now = self.isoNow()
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
                    // no progress record means card is due
                    _dueToday += 1
                }
            }

            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            // simple upsert for set_progress - check if exists first
            print("[SM2Scheduler] About to upsert set_progress - user_id=\(userId), set_id=\(_setIdForFlashcard), total_attempts=\(_setTotalAttempts), correct_attempts=\(_setCorrectAttempts), avg_difficulty=\(String(format: "%.2f", _setAvgDifficulty)), due_today=\(_dueToday)")
            
            var _setProgressExists = false
            let _checkExistsSQL = """
                SELECT id
                FROM set_progress
                WHERE user_id=? AND set_id=?
                LIMIT 1
                """
            let _checkStmt = try? _db.prepare(_checkExistsSQL, userId, _setIdForFlashcard)
            if let _row = _checkStmt?.makeIterator().next()
            {
                _setProgressExists = true
            }
            
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            if _setProgressExists
            {
                // update existing record
                let _updateSQL = """
                    UPDATE set_progress
                    SET last_reviewed_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?, cards_due_today=?
                    WHERE user_id=? AND set_id=?
                    """
                do
                {
                    try _db.run(_updateSQL, self.isoNow(), _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday, userId, _setIdForFlashcard)
                    print("[SM2Scheduler] set_progress update successful")
                }
                catch
                {
                    let _error = error.localizedDescription
                    print("[SM2Scheduler ERROR] Failed to update set_progress: \(_error)")
                }
            }
            else
            {
                // insert new record
                let _insertSQL = """
                    INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
                    VALUES (?,?,?,?,?,?,?)
                    """
                do
                {
                    try _db.run(_insertSQL, userId, _setIdForFlashcard, self.isoNow(), _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday)
                    print("[SM2Scheduler] set_progress insert successful")
                }
                catch
                {
                    let _error = error.localizedDescription
                    print("[SM2Scheduler ERROR] Failed to insert set_progress: \(_error)")
                }
            }
            #if DEBUG
            let _setAvgStr = String(format: "%.2f", _setAvgDifficulty)
            print(
                "[SM2Scheduler] Updated set progress — set_id=\(_setIdForFlashcard), user_id=\(userId), total_attempts=\(_setTotalAttempts), correct_attempts=\(_setCorrectAttempts), avg_difficulty=\(_setAvgStr), cards_due_today=\(_dueToday)"
            )
            #endif
        }
        else
        {
            #if DEBUG
            print("[SM2Scheduler] WARNING: No set_id found for flashcard_id=\(flashcardId), skipping set progress update")
            #endif
        }


        print("SM2Scheduler: Successfully updated flashcard progress - flashcardId=\(flashcardId), userId=\(userId)")

        #if DEBUG
        let _efStr = String(format: "%.3f", _next.easeFactor)
        let _avgStr = String(format: "%.2f", _newAvgDifficulty)
        print(
            "[SM2Scheduler] Updated progress — flashcard_id=\(flashcardId), user_id=\(userId), interval_days=\(_nextIntervalDaysInt), ease_factor=\(_efStr), next_due_at=\(_nextDue), total_attempts=\(_newTotalAttempts), correct_attempts=\(_newCorrectAttempts), avg_difficulty=\(_avgStr)"
        )
        #endif
    }

    // aggregate flashcard urgency into set-level recommendations for a user
    public func rankSetsForUser(userId: Int) -> [(setId: Int, score: Double)]
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return []
        }
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return []
        }
        // SQLite.swift: Connection automatically closes when it goes out of scope (no need for sqlite3_close)
        // SQLite.swift: Set busy timeout using db.busyTimeout (replaces sqlite3_busy_timeout)
        _db.busyTimeout = 5.0 // 5 second timeout
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        try? _db.run("PRAGMA foreign_keys = ON;")

        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        // get all progress records for this user
        var _progressRecords: [(flashcardId: Int64, nextDueAt: String?)] = []
        let _getProgressSQL = """
            SELECT flashcard_id, next_due_at
            FROM flashcard_progress
            WHERE user_id=?
            """
        if let _stmt = try? _db.prepare(_getProgressSQL, userId)
        {
            // SQLite.swift: Iterate rows (replaces sqlite3_step)
            for _row in _stmt
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_text)
                var _flashcardId: Int64 = 0
                if let _id = _row[0] as? Int64
                {
                    _flashcardId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _flashcardId = Int64(_id)
                }
                
                var _dueStr: String? = nil
                if let _due = _row[1] as? String
                {
                    _dueStr = _due
                }
                
                _progressRecords.append((flashcardId: _flashcardId, nextDueAt: _dueStr))
            }
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // get set_id for each flashcard
        var _scoresBySet: [Int64: Double] = [:]
        for _record in _progressRecords
        {
            let _getSetIdSQL = """
                SELECT set_id
                FROM flashcards
                WHERE id=?
                LIMIT 1
                """
            if let _stmt = try? _db.prepare(_getSetIdSQL, _record.flashcardId)
            {
                if let _row = _stmt.makeIterator().next()
                {
                    // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                    var _setId: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _setId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _setId = Int64(_id)
                    }
                    let _score = computeDueScore(nextDueAt: _record.nextDueAt)
                    _scoresBySet[_setId, default: 0.0] += _score
                }
            }
        }
        var _ranked: [(setId: Int, score: Double)] = []
        for (_setIdKey, _scoreValue) in _scoresBySet
        {
            _ranked.append((setId: Int(_setIdKey), score: _scoreValue))
        }
        
        // sort by score descending, then by setId ascending
        for _i in 0..<(_ranked.count - 1)
        {
            for _j in (_i + 1)..<_ranked.count
            {
                let _a = _ranked[_i]
                let _b = _ranked[_j]
                var _shouldSwap = false
                
                if _a.score < _b.score
                {
                    _shouldSwap = true
                }
                else if _a.score == _b.score && _a.setId > _b.setId
                {
                    _shouldSwap = true
                }
                
                if _shouldSwap
                {
                    let _temp = _ranked[_i]
                    _ranked[_i] = _ranked[_j]
                    _ranked[_j] = _temp
                }
            }
        }
        #if DEBUG
        if _ranked.isEmpty
        {
            print("[SM2Scheduler] No progress found for user_id=\(userId)")
        }
        else
        {
            print("[SM2Scheduler] Ranked sets for user_id=\(userId):")
            for (_sid, _sc) in _ranked
            {
                print("  • set_id=\(_sid) score=\(String(format: "%.3f", _sc))")
            }
            if let _top = _ranked.first
            {
                print(
                    "[SM2Scheduler] Most urgent set_id=\(_top.setId) score=\(String(format: "%.3f", _top.score))"
                )
            }
        }
        #endif
        return _ranked
    }

    // return flashcard ids in a set that are due now or overdue for a user
    public func dueFlashcards(for userId: Int, setId: Int) -> [Int]
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return []
        }
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return []
        }
        // SQLite.swift: Connection automatically closes when it goes out of scope (no need for sqlite3_close)
        // SQLite.swift: Set busy timeout using db.busyTimeout (replaces sqlite3_busy_timeout)
        _db.busyTimeout = 5.0 // 5 second timeout
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        try? _db.run("PRAGMA foreign_keys = ON;")

        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        // get all flashcard IDs for this set
        var _flashcardIds: [Int64] = []
        let _getFlashcardIdsSQL = """
            SELECT id
            FROM flashcards
            WHERE set_id=?
            """
        if let _stmt = try? _db.prepare(_getFlashcardIdsSQL, setId)
        {
            // SQLite.swift: Iterate rows (replaces sqlite3_step)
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
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // check each flashcard to see if it's due
        var _result: [Int] = []
        let _now = self.isoNow()
        for _flashcardId in _flashcardIds
        {
            let _getDueSQL = """
                SELECT next_due_at
                FROM flashcard_progress
                WHERE user_id=? AND flashcard_id=?
                LIMIT 1
                """
            if let _stmt = try? _db.prepare(_getDueSQL, userId, _flashcardId)
            {
                if let _row = _stmt.makeIterator().next()
                {
                    // SQLite.swift: Read column value using row index (replaces sqlite3_column_text)
                    if let _dueAt = _row[0] as? String
                    {
                        if _dueAt <= _now
                        {
                            _result.append(Int(_flashcardId))
                        }
                    }
                    else
                    {
                        // NULL means card is due
                        _result.append(Int(_flashcardId))
                    }
                }
                else
                {
                    // no progress record means card is due
                    _result.append(Int(_flashcardId))
                }
            }
        }
        #if DEBUG
        print(
            "[SM2Scheduler] Found \(_result.count) due flashcards for user_id=\(userId), set_id=\(setId)"
        )
        #endif
        return _result
    }
}

// MARK: - Private helpers
private extension SM2Scheduler
{
    // compute a due score based on when the card is due relative to now
    func computeDueScore(nextDueAt: String?) -> Double
    {
        guard let _s = nextDueAt, let _due = parseISO(_s) else
        {
            // if we do not have a due date, treat as urgent to surface unknowns
            return 1.0
        }
        let _now = Date()
        if _due <= _now
        {
            return 1.0
        }
        let _seconds = _due.timeIntervalSince(_now)
        let _secondsPerDay = 86400.0
        let _days = max(0.0, ceil(_seconds / _secondsPerDay))
        let _denominator = _days + 1.0
        return 1.0 / _denominator
    }

    // parse an ISO-8601 UTC string used by the database into a date
    func parseISO(_ s: String) -> Date?
    {
        let _fmt = DateFormatter()
        _fmt.locale = Locale(identifier: "en_US_POSIX")
        _fmt.timeZone = TimeZone(secondsFromGMT: 0)
        _fmt.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        return _fmt.date(from: s)
    }

    func isoNow() -> String { isoString(for: Date()) }

    func isoString(for date: Date) -> String
    {
        let _fmt = DateFormatter()
        _fmt.locale = Locale(identifier: "en_US_POSIX")
        _fmt.timeZone = TimeZone(secondsFromGMT: 0)
        _fmt.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        return _fmt.string(from: date)
    }
}
