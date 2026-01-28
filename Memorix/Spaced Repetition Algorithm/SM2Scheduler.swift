import Foundation
import SQLite

public final class SM2Scheduler
{
    public init()
    {
    }
    
    // opens the database and turns on foreign keys
    private func openDB() -> Connection?
    {
        _ = try? DatabaseManager.ensureDatabaseExists()
        let _db = try? Connection(DatabaseManager.databaseURL.path)
        _db?.busyTimeout = 5.0
        _ = try? _db?.run("PRAGMA foreign_keys = ON;")
        return _db
    }
    
    // basic helpers for reading row values
    private func int64(_ v: Binding?) -> Int64
    {
        if let _v = v as? Int64
        {
            return _v
        }
        if let _v = v as? Int
        {
            return Int64(_v)
        }
        return 0
    }
    
    private func int(_ v: Binding?) -> Int
    {
        if let _v = v as? Int
        {
            return _v
        }
        if let _v = v as? Int64
        {
            return Int(_v)
        }
        return 0
    }
    
    private func double(_ v: Binding?) -> Double
    {
        if let _v = v as? Double
        {
            return _v
        }
        if let _v = v as? Int64
        {
            return Double(_v)
        }
        if let _v = v as? Int
        {
            return Double(_v)
        }
        return 0.0
    }
    
    private func string(_ v: Binding?) -> String?
    {
        return v as? String
    }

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
    
    internal func updateProgressSync(
        for flashcardId: Int,
        userId: Int,
        evaluation: Evaluation,
        skipSetProgressUpdate: Bool = false
    )
    {
        guard let _db = openDB()
        else
        {
            return
        }
        updateProgressWithConnection(
            db: _db,
            for: flashcardId,
            userId: userId,
            evaluation: evaluation,
            skipSetProgressUpdate: skipSetProgressUpdate
        )
    }
    
    public func updateProgressWithConnection(
        db: Connection,
        for flashcardId: Int,
        userId: Int,
        evaluation: Evaluation,
        skipSetProgressUpdate: Bool = false,
        skipDifficultyUpdate: Bool = false
    )
    {

        // fetch existing progress or create new
        let _selectSQL = """
            SELECT id, interval_days, ease_factor, streak, total_attempts, correct_attempts, avg_difficulty, next_due_at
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
        var _lastNextDueAt: String? = nil
        
        if let _row = (try? db.prepare(_selectSQL, userId, flashcardId))?.makeIterator().next()
        {
            _rowId = int64(_row[0])
            _lastInterval = int(_row[1])
            _lastEF = double(_row[2])
            _lastStreak = int(_row[3])
            _totalAttemptsBefore = int64(_row[4])
            _correctAttemptsBefore = int64(_row[5])
            _oldAvgDifficulty = double(_row[6])
            _lastNextDueAt = string(_row[7])
        }

        // create new progress record if missing
        if _rowId == 0
        {
            let _nextProgId = DatabaseManager.nextAvailableId(db: db, table: "flashcard_progress") ?? 1
            let _insertSQL = """
                INSERT INTO flashcard_progress (id, user_id, flashcard_id, interval_days, ease_factor, streak, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty)
                VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'), 0, 0, 0.0)
                """
            _ = try? db.run(_insertSQL, _nextProgId, userId, flashcardId, 0, 2.5, 0)
            
            // re-fetch the new record
            if let _row = (try? db.prepare(_selectSQL, userId, flashcardId))?.makeIterator().next()
            {
                _rowId = int64(_row[0])
                _lastInterval = int(_row[1])
                _lastEF = double(_row[2])
                _lastStreak = int(_row[3])
                _totalAttemptsBefore = int64(_row[4])
                _correctAttemptsBefore = int64(_row[5])
                _oldAvgDifficulty = double(_row[6])
                _lastNextDueAt = string(_row[7])
            }
            else
            {
                return
            }
        }

        // compute lateness from the last due date
        let _latenessDays = computeLatenessDays(nextDueAt: _lastNextDueAt)

        // keep score while adding lateness for scheduling
        let _evalForSchedule = Evaluation(score: evaluation.score, lateness: _latenessDays)

        // build last review and compute next
        let _last = Review(
            intervalDays: Double(_lastInterval),
            correctStreak: _lastStreak,
            easeFactor: _lastEF
        )
        let _next = self.nextReview(lastReview: _last, evaluation: _evalForSchedule)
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

        // update flashcard progress
        let _updateSQL = """
            UPDATE flashcard_progress
            SET interval_days=?, ease_factor=?, streak=?, last_reviewed_at=?, next_due_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?
            WHERE id=?
            """
        _ = try? db.run(_updateSQL, _nextIntervalDaysInt, _next.easeFactor, _next.correctStreak, self.isoNow(), _nextDue, _newTotalAttempts, _newCorrectAttempts, _newAvgDifficulty, _rowId)

        guard !skipSetProgressUpdate
        else
        {
            return
        }

        // update set_progress aggregates
        let _setIdSQL = """
            SELECT set_id
            FROM flashcards
            WHERE id=?
            LIMIT 1
            """
        guard let _setIdRow = (try? db.prepare(_setIdSQL, flashcardId))?.makeIterator().next()
        else
        {
            return
        }
        let _setIdForFlashcard = int64(_setIdRow[0])
        guard _setIdForFlashcard != 0
        else
        {
            return
        }
        
        // use SQL aggregates instead of loops
        let _now = self.isoNow()
        
        // total attempts and correct attempts
        let _totalsSQL = """
            SELECT SUM(fp.total_attempts), SUM(fp.correct_attempts)
            FROM flashcard_progress fp
            JOIN flashcards f ON f.id = fp.flashcard_id
            WHERE fp.user_id=? AND f.set_id=?;
            """
        var _setTotalAttempts: Int64 = 0
        var _setCorrectAttempts: Int64 = 0
        if let _row = (try? db.prepare(_totalsSQL, userId, _setIdForFlashcard))?.makeIterator().next()
        {
            _setTotalAttempts = int64(_row[0])
            _setCorrectAttempts = int64(_row[1])
        }
        
        // average difficulty
        let _avgDiffSQL = """
            SELECT AVG(fp.avg_difficulty)
            FROM flashcard_progress fp
            JOIN flashcards f ON f.id = fp.flashcard_id
            WHERE fp.user_id=? AND f.set_id=? AND fp.avg_difficulty > 0;
            """
        var _setAvgDifficulty: Double = 0.0
        if let _row = (try? db.prepare(_avgDiffSQL, userId, _setIdForFlashcard))?.makeIterator().next()
        {
            _setAvgDifficulty = double(_row[0])
        }
        
        // due today: cards with progress that are due
        let _dueWithProgressSQL = """
            SELECT COUNT(*)
            FROM flashcard_progress fp
            JOIN flashcards f ON f.id = fp.flashcard_id
            WHERE fp.user_id=? AND f.set_id=? AND (fp.next_due_at IS NULL OR fp.next_due_at <= ?);
            """
        var _dueToday: Int64 = 0
        if let _row = (try? db.prepare(_dueWithProgressSQL, userId, _setIdForFlashcard, _now))?.makeIterator().next()
        {
            _dueToday = int64(_row[0])
        }
        
        // due today: cards with NO progress record (count as due)
        let _dueNoProgressSQL = """
            SELECT COUNT(*)
            FROM flashcards f
            LEFT JOIN flashcard_progress fp ON fp.flashcard_id = f.id AND fp.user_id = ?
            WHERE f.set_id = ? AND fp.id IS NULL;
            """
        if let _row = (try? db.prepare(_dueNoProgressSQL, userId, _setIdForFlashcard))?.makeIterator().next()
        {
            _dueToday += int64(_row[0])
        }
        
        // upsert set_progress
        let _checkExistsSQL = """
            SELECT id
            FROM set_progress
            WHERE user_id=? AND set_id=?
            LIMIT 1
            """
        let _exists = (try? db.prepare(_checkExistsSQL, userId, _setIdForFlashcard))?.makeIterator().next() != nil
        
        if _exists
        {
            let _updateSQL = """
                UPDATE set_progress
                SET last_reviewed_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?, cards_due_today=?
                WHERE user_id=? AND set_id=?
                """
            _ = try? db.run(_updateSQL, self.isoNow(), _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday, userId, _setIdForFlashcard)
        }
        else
        {
            let _insertSQL = """
                INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
                VALUES (?,?,?,?,?,?,?)
                """
            _ = try? db.run(_insertSQL, userId, _setIdForFlashcard, self.isoNow(), _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday)
        }
    }

    public func rankSetsForUser(userId: Int) -> [(setId: Int, score: Double)]
    {
        guard let _db = openDB()
        else
        {
            return []
        }
        
        // get set_id and next_due_at in one query
        let _sql = """
            SELECT f.set_id, fp.next_due_at
            FROM flashcard_progress fp
            JOIN flashcards f ON f.id = fp.flashcard_id
            WHERE fp.user_id=?;
            """
        var _scoresBySet: [Int64: Double] = [:]
        if let _stmt = try? _db.prepare(_sql, userId)
        {
            for _row in _stmt
            {
                let _setId = int64(_row[0])
                let _dueAt = string(_row[1])
                let _score = computeDueScore(nextDueAt: _dueAt)
                _scoresBySet[_setId, default: 0.0] += _score
            }
        }
        
        var _ranked: [(setId: Int, score: Double)] = []
        for (_setIdKey, _scoreValue) in _scoresBySet
        {
            _ranked.append((setId: Int(_setIdKey), score: _scoreValue))
        }
        
        _ranked.sort
        {
            $0.score != $1.score ? $0.score > $1.score : $0.setId < $1.setId
        }
        

        return _ranked
    }

    public func dueFlashcards(for userId: Int, setId: Int) -> [Int]
    {
        guard let _db = openDB()
        else
        {
            return []
        }
        
        let _now = self.isoNow()
        let _sql = """
            SELECT f.id
            FROM flashcards f
            LEFT JOIN flashcard_progress fp ON fp.flashcard_id = f.id AND fp.user_id = ?
            WHERE f.set_id = ? AND (fp.id IS NULL OR fp.next_due_at IS NULL OR fp.next_due_at <= ?);
            """
        var _result: [Int] = []
        if let _stmt = try? _db.prepare(_sql, userId, setId, _now)
        {
            for _row in _stmt
            {
                _result.append(int(_row[0]))
            }
        }
        return _result
    }
}

// helper functions
private extension SM2Scheduler
{
    // compute a due score based on when the card is due relative to now
    func computeDueScore(nextDueAt: String?) -> Double
    {
        guard let _s = nextDueAt, let _due = parseISO(_s)
        else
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

    // compute days overdue to adjust scheduling
    func computeLatenessDays(nextDueAt: String?) -> Double
    {
        guard let _s = nextDueAt, let _due = parseISO(_s)
        else
        {
            return 0.0
        }
        let _now = Date()
        let _secondsOverdue = _now.timeIntervalSince(_due)
        if _secondsOverdue <= 0
        {
            return 0.0
        }
        let _days = _secondsOverdue / 86400.0
        return _days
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

    func isoNow() -> String
    {
        isoString(for: Date())
    }

    func isoString(for date: Date) -> String
    {
        let _fmt = DateFormatter()
        _fmt.locale = Locale(identifier: "en_US_POSIX")
        _fmt.timeZone = TimeZone(secondsFromGMT: 0)
        _fmt.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        return _fmt.string(from: date)
    }
}
