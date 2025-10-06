import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// uses project-local spaced repetition types defined in SpacedRepetition.swift
public final class SM2Scheduler
{
    public init() {}

    // compute the next review state from the last review and an evaluation
    public func nextReview(lastReview: Review, evaluation: Evaluation) -> Review
    {
        let _sm2 = SM2()
        return _sm2.nextReview(
            lastReview: lastReview,
            currentEvaluation: evaluation
        )
    }

    // update db progress for a (user, flashcard) by applying SM-2 to the last stored state
    public func updateProgress(
        for flashcardId: Int,
        userId: Int,
        evaluation: Evaluation
    )
    {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return }
        defer { if let _db { sqlite3_close(_db) } }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        // fetch last state
        var _stmt: OpaquePointer?
        let _selectSQL =
        "SELECT id, interval_days, ease_factor, streak, total_attempts, correct_attempts, avg_difficulty " +
        "FROM user_flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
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
            }
            sqlite3_finalize(_stmt)
        }

        if _rowId == 0
        {
            // create a new row if missing
            let _nextProgId = DatabaseManager.nextAvailableId(
                db: _db,
                table: "user_flashcard_progress"
            ) ?? 1
            let _insertSQL =
            "INSERT INTO user_flashcard_progress (id, user_id, flashcard_id, interval_days, ease_factor, streak, last_reviewed_at) " +
            "VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'));"
            if sqlite3_prepare_v2(_db, _insertSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _nextProgId)
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 3, sqlite3_int64(flashcardId))
                sqlite3_bind_int64(_stmt, 4, 0)
                sqlite3_bind_double(_stmt, 5, 2.5)
                sqlite3_bind_int64(_stmt, 6, 0)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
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
                }
                sqlite3_finalize(_stmt)
            }
        }
        guard _rowId != 0 else { return }

        // build last review and compute next
        let _last = Review(
            intervalDays: Double(_lastInterval),
            numberOfCorrectReviewsInARow: _lastStreak,
            easeFactor: _lastEF
        )
        let _next = nextReview(lastReview: _last, evaluation: evaluation)
        let _nextIntervalDaysInt = max(1, Int(ceil(_next.intervalDays)))
        let _nextDue = isoString(
            for: Calendar.current.date(byAdding: .day, value: _nextIntervalDaysInt, to: Date()) ?? Date()
        )
        
        let _totalBefore = Int(_totalAttemptsBefore)
        let _newTotalAttempts = _totalBefore + 1
        let _recalled = evaluation.score.wasRecalled()
        let _newCorrectAttempts = Int(_correctAttemptsBefore) + (_recalled ? 1 : 0)
        let _newAvgDifficulty: Double =
        {
            let _oldWeighted = _oldAvgDifficulty * Double(_totalBefore)
            let _added = Double(evaluation.score.rawValue)
            return (_oldWeighted + _added) / Double(_newTotalAttempts)
        }()

        // update row
        let _updateSQL =
        "UPDATE user_flashcard_progress SET interval_days=?, ease_factor=?, streak=?, last_reviewed_at=?, next_due_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=? WHERE id=?;"
        if sqlite3_prepare_v2(_db, _updateSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_nextIntervalDaysInt))
            sqlite3_bind_double(_stmt, 2, _next.easeFactor)
            sqlite3_bind_int64(_stmt, 3, sqlite3_int64(_next.numberOfCorrectReviewsInARow))
            sqlite3_bind_text(_stmt, 4, (isoNow() as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 5, (_nextDue as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(_stmt, 6, sqlite3_int64(_newTotalAttempts))
            sqlite3_bind_int64(_stmt, 7, sqlite3_int64(_newCorrectAttempts))
            sqlite3_bind_double(_stmt, 8, _newAvgDifficulty)
            sqlite3_bind_int64(_stmt, 9, _rowId)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }

        // update aggregated per-set progress (user_set_progress)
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
        if _setIdForFlashcard != 0
        {
            // aggregate totals across all cards in this set for the user
            var _setTotalAttempts: Int64 = 0
            var _setCorrectAttempts: Int64 = 0
            var _setAvgDifficulty: Double = 0.0
            var _cardCountWithAvg: Int64 = 0
            let _aggSQL =
            """
            SELECT 
                IFNULL(SUM(total_attempts),0),
                IFNULL(SUM(correct_attempts),0),
                IFNULL(AVG(NULLIF(avg_difficulty,0.0)),0.0),
                COUNT(CASE WHEN avg_difficulty IS NOT NULL THEN 1 END)
            FROM user_flashcard_progress p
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
                    _cardCountWithAvg = sqlite3_column_int64(_stmt, 3)
                }
                sqlite3_finalize(_stmt)
            }

            // compute due counts (today and total)
            var _dueToday: Int64 = 0
            var _dueTotal: Int64 = 0
            let _dueSQL =
            """
            SELECT 
                SUM(CASE WHEN p.next_due_at IS NULL OR date(p.next_due_at) <= date('now') THEN 1 ELSE 0 END) AS total_due,
                SUM(CASE WHEN p.next_due_at IS NULL OR date(p.next_due_at) = date('now') THEN 1 ELSE 0 END) AS due_today
            FROM user_flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id=? AND f.set_id=?;
            """
            if sqlite3_prepare_v2(_db, _dueSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 2, _setIdForFlashcard)
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _dueTotal = sqlite3_column_int64(_stmt, 0)
                    _dueToday = sqlite3_column_int64(_stmt, 1)
                }
                sqlite3_finalize(_stmt)
            }

            // upsert into user_set_progress
            let _upsertSQL =
            """
            INSERT INTO user_set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today, cards_due_total)
            VALUES (?,?,?,?,?,?,?,?)
            ON CONFLICT(user_id, set_id) DO UPDATE SET
                last_reviewed_at=excluded.last_reviewed_at,
                total_attempts=excluded.total_attempts,
                correct_attempts=excluded.correct_attempts,
                avg_difficulty=excluded.avg_difficulty,
                cards_due_today=excluded.cards_due_today,
                cards_due_total=excluded.cards_due_total;
            """
            if sqlite3_prepare_v2(_db, _upsertSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(_stmt, 2, _setIdForFlashcard)
                sqlite3_bind_text(_stmt, 3, (isoNow() as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_int64(_stmt, 4, _setTotalAttempts)
                sqlite3_bind_int64(_stmt, 5, _setCorrectAttempts)
                sqlite3_bind_double(_stmt, 6, _setAvgDifficulty)
                sqlite3_bind_int64(_stmt, 7, _dueToday)
                sqlite3_bind_int64(_stmt, 8, _dueTotal)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
            #if DEBUG
            let _setAvgStr = String(format: "%.2f", _setAvgDifficulty)
            print(
                "[SM2Scheduler] Updated set progress — set_id=\(_setIdForFlashcard), user_id=\(userId), total_attempts=\(_setTotalAttempts), correct_attempts=\(_setCorrectAttempts), avg_difficulty=\(_setAvgStr), cards_due_today=\(_dueToday), cards_due_total=\(_dueTotal)"
            )
            #endif
        }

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
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return [] }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return [] }
        defer { if let _db { sqlite3_close(_db) } }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        let _sql =
        """
        SELECT f.set_id, p.next_due_at
        FROM user_flashcard_progress p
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
        var _ranked: [(setId: Int, score: Double)] = _scoresBySet.map
        { (Int($0.key), $0.value) }
        _ranked.sort
        { _a, _b in
            if _a.score == _b.score { return _a.setId < _b.setId }
            return _a.score > _b.score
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
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return [] }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return [] }
        defer { if let _db { sqlite3_close(_db) } }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        let _sql =
        """
        SELECT p.flashcard_id
        FROM user_flashcard_progress p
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
        if _due <= _now { return 1.0 }
        let _seconds = _due.timeIntervalSince(_now)
        let _days = max(0.0, ceil(_seconds / 86_400.0))
        return 1.0 / (_days + 1.0)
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
