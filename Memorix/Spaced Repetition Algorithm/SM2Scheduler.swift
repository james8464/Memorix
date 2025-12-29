// humanised

import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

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
            var _db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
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
            
            // set busy timeout to handle locking gracefully
            sqlite3_busy_timeout(_db, 5000) // 5 second timeout
        
        updateProgressWithConnection(
            db: _db,
            for: flashcardId,
            userId: userId,
            evaluation: evaluation,
            skipSetProgressUpdate: skipSetProgressUpdate
        )
    }
    
    // version that uses an existing database connection (for transactional operations)
    public func updateProgressWithConnection(
        db: OpaquePointer?,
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
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        // fetch last state
        var _stmt: OpaquePointer?
        let _selectSQL =
        "SELECT id, interval_days, ease_factor, streak, total_attempts, correct_attempts, avg_difficulty " +
        "FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
        var _rowId: Int64 = 0
        var _lastInterval: Int = 0
        var _lastEF: Double = 2.5
        var _lastStreak: Int = 0
        var _totalAttemptsBefore: Int64 = 0
        var _correctAttemptsBefore: Int64 = 0
        var _oldAvgDifficulty: Double = 0.0
        if sqlite3_prepare_v2(_db, _selectSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(flashcardId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _rowId = sqlite3_column_int64(_stmt, 0)
                _lastInterval = Int(sqlite3_column_int64(_stmt, 1))
                _lastEF = sqlite3_column_double(_stmt, 2)
                _lastStreak = Int(sqlite3_column_int64(_stmt, 3))
                _totalAttemptsBefore = sqlite3_column_int64(_stmt, 4)
                _correctAttemptsBefore = sqlite3_column_int64(_stmt, 5)
                _oldAvgDifficulty = sqlite3_column_double(_stmt, 6)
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
            sqlite3_finalize(_stmt)
        }

        if _rowId == 0
        {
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
                let _insertSQL =
                "INSERT INTO flashcard_progress (id, user_id, flashcard_id, interval_days, ease_factor, streak, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty) " +
                "VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'), 0, 0, 0.0);"
                
                if sqlite3_prepare_v2(_db, _insertSQL, -1, &_stmt, nil) == SQLITE_OK
                {
                    sqlite3_bind_int64(_stmt, 1, _nextProgId)
                    sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
                    sqlite3_bind_int64(_stmt, 3, sqlite3_int64(flashcardId))
                    sqlite3_bind_int64(_stmt, 4, 0)
                    sqlite3_bind_double(_stmt, 5, 2.5)
                    sqlite3_bind_int64(_stmt, 6, 0)
                    
                    let _insertResult = sqlite3_step(_stmt)
                    sqlite3_finalize(_stmt)
                    
                    if _insertResult == SQLITE_DONE
                    {
                        _insertSuccess = true
                        #if DEBUG
                        print("[SM2Scheduler] Created new progress record for flashcardId=\(flashcardId), userId=\(userId), progressId=\(_nextProgId)")
                        #endif
                    }
                    else
                    {
                        let _error = String(cString: sqlite3_errmsg(_db))
                        print("[SM2Scheduler ERROR] Failed to create flashcard_progress record (attempt \(_retryCount + 1)): \(_error)")
                        _retryCount += 1
                        if _retryCount < _maxRetries
                        {
                            // brief delay before retry
                            usleep(100000) // 100ms delay
                        }
                    }
                }
                else
                {
                    let _error = String(cString: sqlite3_errmsg(_db))
                    print("[SM2Scheduler ERROR] Failed to prepare flashcard_progress INSERT (attempt \(_retryCount + 1)): \(_error)")
                    _retryCount += 1
                    if _retryCount < _maxRetries
                    {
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
            
            // re-fetch id and defaults
            if sqlite3_prepare_v2(_db, _selectSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(flashcardId))
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _rowId = sqlite3_column_int64(_stmt, 0)
                    _lastInterval = Int(sqlite3_column_int64(_stmt, 1))
                    _lastEF = sqlite3_column_double(_stmt, 2)
                    _lastStreak = Int(sqlite3_column_int64(_stmt, 3))
                    _totalAttemptsBefore = sqlite3_column_int64(_stmt, 4)
                    _correctAttemptsBefore = sqlite3_column_int64(_stmt, 5)
                    _oldAvgDifficulty = sqlite3_column_double(_stmt, 6)
                    print("[SM2Scheduler] Successfully re-fetched new record - rowId=\(_rowId)")
                }
                else
                {
                    print("[SM2Scheduler ERROR] Failed to re-fetch newly created record")
                    return // exit early if re-fetch failed
                }
                sqlite3_finalize(_stmt)
            }
            else
            {
                let _error = String(cString: sqlite3_errmsg(_db))
                print("[SM2Scheduler ERROR] Failed to prepare re-fetch SELECT: \(_error)")
                return // exit early if prepare failed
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

        // update row
        let _updateSQL =
        "UPDATE flashcard_progress SET interval_days=?, ease_factor=?, streak=?, last_reviewed_at=?, next_due_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=? WHERE id=?;"
        if sqlite3_prepare_v2(_db, _updateSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_nextIntervalDaysInt))
            sqlite3_bind_double(_stmt, 2, _next.easeFactor)
            sqlite3_bind_int64(_stmt, 3, sqlite3_int64(_next.correctStreak))
            sqlite3_bind_text(_stmt, 4, (self.isoNow() as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 5, (_nextDue as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(_stmt, 6, sqlite3_int64(_newTotalAttempts))
            sqlite3_bind_int64(_stmt, 7, sqlite3_int64(_newCorrectAttempts))
            sqlite3_bind_double(_stmt, 8, _newAvgDifficulty)
            sqlite3_bind_int64(_stmt, 9, _rowId)
            if sqlite3_step(_stmt) == SQLITE_DONE
            {
                print("[SM2Scheduler] Updated flashcard_progress id=\(_rowId) flashcardId=\(flashcardId) attempts=\(_newTotalAttempts) correct=\(_newCorrectAttempts) difficulty=\(String(format: "%.2f", _newAvgDifficulty))")
            }
            else
            {
                let _msg = String(cString: sqlite3_errmsg(_db))
                print("[SM2Scheduler ERROR] Failed to update flashcard_progress: \(_msg)")
            }
            sqlite3_finalize(_stmt)
        }

        // skip set_progress update if requested (e.g., during Memory Ladder gameplay)
        // the caller will batch update set_progress at the end of the round
        guard !skipSetProgressUpdate else
        {
            print("SM2Scheduler: Skipping set_progress update as requested")
            return
        }

        // update aggregated per-set progress (set_progress) - AFTER individual card update
        // resolve set_id for this flashcard
        var _setIdForFlashcard: Int64 = 0
        let _setIdSQL = "SELECT set_id FROM flashcards WHERE id=? LIMIT 1;"
        if sqlite3_prepare_v2(_db, _setIdSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(flashcardId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _setIdForFlashcard = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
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
            let _aggSQL =
            """
            SELECT 
                IFNULL(SUM(total_attempts),0),
                IFNULL(SUM(correct_attempts),0),
                IFNULL(AVG(NULLIF(avg_difficulty,0.0)),0.0)
            FROM flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id=? AND f.set_id=?;
            """
            if sqlite3_prepare_v2(_db, _aggSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 2, _setIdForFlashcard)
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _setTotalAttempts = sqlite3_column_int64(_stmt, 0)
                    _setCorrectAttempts = sqlite3_column_int64(_stmt, 1)
                    _setAvgDifficulty = sqlite3_column_double(_stmt, 2)
                }
                sqlite3_finalize(_stmt)
            }

            // compute due counts (today only)
            var _dueToday: Int64 = 0
            let _dueSQL =
            """
            SELECT 
                SUM(CASE WHEN p.next_due_at IS NULL OR date(p.next_due_at) = date('now') THEN 1 ELSE 0 END) AS due_today
            FROM flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id=? AND f.set_id=?;
            """
            if sqlite3_prepare_v2(_db, _dueSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 2, _setIdForFlashcard)
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _dueToday = sqlite3_column_int64(_stmt, 0)
                }
                sqlite3_finalize(_stmt)
            }

            // simple upsert for set_progress - only update SM2Scheduler columns
            print("[SM2Scheduler] About to upsert set_progress - user_id=\(userId), set_id=\(_setIdForFlashcard), total_attempts=\(_setTotalAttempts), correct_attempts=\(_setCorrectAttempts), avg_difficulty=\(String(format: "%.2f", _setAvgDifficulty)), due_today=\(_dueToday)")
            
            let _upsertSQL =
            """
            INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
            VALUES (?,?,?,?,?,?,?)
            ON CONFLICT(user_id, set_id) DO UPDATE SET
                last_reviewed_at=excluded.last_reviewed_at,
                total_attempts=excluded.total_attempts,
                correct_attempts=excluded.correct_attempts,
                avg_difficulty=excluded.avg_difficulty,
                cards_due_today=excluded.cards_due_today;
            """
            if sqlite3_prepare_v2(_db, _upsertSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 2, _setIdForFlashcard)
                sqlite3_bind_text(_stmt, 3, (self.isoNow() as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_int64(_stmt, 4, _setTotalAttempts)
                sqlite3_bind_int64(_stmt, 5, _setCorrectAttempts)
                sqlite3_bind_double(_stmt, 6, _setAvgDifficulty)
                sqlite3_bind_int64(_stmt, 7, _dueToday)
                let _result = sqlite3_step(_stmt)
                print("[SM2Scheduler] set_progress upsert result=\(_result) (SQLITE_DONE=\(SQLITE_DONE))")
                sqlite3_finalize(_stmt)
            }
            else
            {
                let _error = String(cString: sqlite3_errmsg(_db))
                print("[SM2Scheduler ERROR] Failed to prepare set_progress upsert: \(_error)")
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
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return []
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }
        
        // set busy timeout to handle locking gracefully
        sqlite3_busy_timeout(_db, 5000) // 5 second timeout
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        let _sql =
        """
        SELECT f.set_id, p.next_due_at
        FROM flashcard_progress p
        JOIN flashcards f ON f.id = p.flashcard_id
        JOIN flashcard_sets s ON s.id = f.set_id
        WHERE p.user_id=?;
        """
        var _stmt: OpaquePointer?
        var _scoresBySet: [Int64: Double] = [:]
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _setId = sqlite3_column_int64(_stmt, 0)
                let _dueStr = sqlite3_column_text(_stmt, 1).flatMap { String(cString: $0) }
                let _score = computeDueScore(nextDueAt: _dueStr)
                _scoresBySet[_setId, default: 0.0] += _score
            }
            sqlite3_finalize(_stmt)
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
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return []
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }
        
        // set busy timeout to handle locking gracefully
        sqlite3_busy_timeout(_db, 5000) // 5 second timeout
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        let _sql =
        """
        SELECT p.flashcard_id
        FROM flashcard_progress p
        JOIN flashcards f ON f.id = p.flashcard_id
        WHERE p.user_id=? AND f.set_id=?
          AND (p.next_due_at IS NULL OR p.next_due_at <= strftime('%Y-%m-%dT%H:%M:%fZ','now'));
        """
        var _stmt: OpaquePointer?
        var _result: [Int] = []
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _fid = Int(sqlite3_column_int64(_stmt, 0))
                _result.append(_fid)
            }
            sqlite3_finalize(_stmt)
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
