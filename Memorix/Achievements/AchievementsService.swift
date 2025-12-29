// humanised

import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

final class AchievementsService
{
    static let shared = AchievementsService()
    private init() {}

    func checkFirstLogin(userId: Int)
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
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return
        }
        defer
        {
            sqlite3_close(_db)
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        if let _key = checkFirstLoginDirect(db: _db, userId: userId)
        {
            unlock(db: _db, userId: userId, keys: [_key])
        }
    }
    
    func checkFirstSetCreated(userId: Int)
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
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
        {
            return
        }
        defer
        {
            sqlite3_close(_db)
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        if let _key = checkFirstSetCreatedDirect(db: _db, userId: userId)
        {
            unlock(db: _db, userId: userId, keys: [_key])
        }
    }

    // checks rules after a session ends and unlocks any newly earned achievements
    func checkAndUnlock(db: OpaquePointer?, userId: Int, setId: Int, mode: String)
    {
        guard let _db = db else
        {
            return
        }
        sqlite3_busy_timeout(_db, 5000)

        // compute facts via SQL
        let _facts = gatherFacts(db: _db, userId: userId, mode: mode)

        // collect achievement keys from individual check functions
        var _keys: [String] = []

        // onboarding achievements - explicitly reference global functions from AchievementChecks
        // create local references to avoid ambiguity with instance methods
        let _globalCheckFirstLogin: (OpaquePointer?, Int, AchievementFacts) -> String? = Memorix.checkFirstLogin
        let _globalCheckFirstSetCreated: (OpaquePointer?, Int, AchievementFacts) -> String? = Memorix.checkFirstSetCreated
        
        if let _key = _globalCheckFirstLogin(_db, userId, _facts)
        {
            _keys.append(_key)
        }
        if let _key = _globalCheckFirstSetCreated(_db, userId, _facts)
        {
            _keys.append(_key)
        }

        // first session achievements
        if let _key = checkFirstReview(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkFirstQuiz(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBlockParty(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkFirstLadder(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkOpeningMove(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // perfect score achievements
        if let _key = checkPerfectRecall(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkQuizAce(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // score/level achievements
        if let _key = checkGettingThere(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkClimber(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // session count achievements - review
        if let _key = checkReview10(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkReview25(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkReview50(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkReview100(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // session count achievements - quiz
        if let _key = checkQuiz10(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkQuiz25(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkQuiz50(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkQuiz100(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // session count achievements - blocks
        if let _key = checkBlocks10(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBlocks25(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBlocks50(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBlocks100(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // session count achievements - ladder
        if let _key = checkLadder10(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkLadder25(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkLadder50(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkLadder100(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // session count achievements - tic tac toe
        if let _key = checkBoard10(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBoard25(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBoard50(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBoard100(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // accuracy achievements - review
        if let _key = checkReviewAccuracy70(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkReviewAccuracy80(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkReviewAccuracy90(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // accuracy achievements - quiz
        if let _key = checkQuizAccuracy70(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkQuizAccuracy80(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkQuizAccuracy90(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // accuracy achievements - blocks
        if let _key = checkBlocksAccuracy70(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBlocksAccuracy80(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBlocksAccuracy90(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // accuracy achievements - ladder (not implemented yet)
        if let _key = checkLadderAccuracy70(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkLadderAccuracy80(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkLadderAccuracy90(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // accuracy achievements - tic tac toe (not implemented yet)
        if let _key = checkBoardAccuracy70(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBoardAccuracy80(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkBoardAccuracy90(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // volume achievements
        if let _key = checkCentury(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkFiveHundred(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkMillennium(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = check2000Club(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = check3000Club(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = check5000Club(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // time achievements
        if let _key = checkHalfHour(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkMarathon(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkTime300Min(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkTime600Min(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkTime1200Min(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // streak achievements
        if let _key = checkGettingWarm(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkOneWeek(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkStreak14(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        if let _key = checkStreak30(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }

        // variety achievements
        if let _key = checkVarietyPack(db: _db, userId: userId, facts: _facts) { _keys.append(_key) }
        
        unlock(db: _db, userId: userId, keys: _keys)
    }
    

    // collects lightweight aggregate facts for achievement checks
    private func gatherFacts(db: OpaquePointer?, userId: Int, mode: String) -> AchievementFacts
    {
        func scalarInt(_ sql: String, _ bind: (OpaquePointer?) -> Void) -> Int64
        {
            var _stmt: OpaquePointer?
            defer
            {
                if let _s = _stmt
                {
                    sqlite3_finalize(_s)
                }
            }
            guard sqlite3_prepare_v2(db, sql, -1, &_stmt, nil) == SQLITE_OK else
            {
                return 0
            }
            bind(_stmt)
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                return sqlite3_column_int64(_stmt, 0)
            }
            return 0
        }

        func scalarDouble(_ sql: String, _ bind: (OpaquePointer?) -> Void) -> Double
        {
            var _stmt: OpaquePointer?
            defer
            {
                if let _s = _stmt
                {
                    sqlite3_finalize(_s)
                }
            }
            guard sqlite3_prepare_v2(db, sql, -1, &_stmt, nil) == SQLITE_OK else
            {
                return 0.0
            }
            bind(_stmt)
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                return sqlite3_column_double(_stmt, 0)
            }
            return 0.0
        }

        // counts per mode
        let _frTotal = scalarInt("SELECT COUNT(1) FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL;", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
        let _quizTotal = scalarInt("SELECT COUNT(1) FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL;", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
        let _blocksTotal = scalarInt("SELECT COUNT(1) FROM blocks_sessions WHERE user_id=? AND ended_at IS NOT NULL;", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
        let _mlTotal = scalarInt("SELECT COUNT(1) FROM ladder_sessions WHERE user_id=? AND ended_at IS NOT NULL;", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
        let _tttTotal = scalarInt("SELECT COUNT(1) FROM ttt_sessions WHERE user_id=? AND ended_at IS NOT NULL;", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })

        // perfect once checks
        let _frPerfectCount = scalarInt("SELECT COUNT(1) FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL AND cards_reviewed>0 AND correct*1.0/cards_reviewed>=1.0 LIMIT 1;", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
        let _frPerfect = _frPerfectCount > 0
        let _quizPerfectCount = scalarInt("SELECT COUNT(1) FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL AND questions_total>0 AND questions_correct*1.0/questions_total>=1.0 LIMIT 1;", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
        let _quizPerfect = _quizPerfectCount > 0

        // bests
        let _blocksBest = scalarInt("SELECT IFNULL(MAX(score),0) FROM blocks_sessions WHERE user_id=?;", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
        let _mlHighest = scalarInt("SELECT IFNULL(MAX(highest_level_reached),1) FROM ladder_sessions WHERE user_id=?;", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })

        // variety (distinct modes today)
        let _modesToday = scalarInt("""
            SELECT COUNT(DISTINCT m) FROM (
              SELECT 'review' AS m FROM flashcard_review_sessions WHERE user_id=? AND date(ended_at)=date('now')
              UNION ALL SELECT 'quiz' FROM quiz_sessions WHERE user_id=? AND date(ended_at)=date('now')
              UNION ALL SELECT 'blocks' FROM blocks_sessions WHERE user_id=? AND date(ended_at)=date('now')
              UNION ALL SELECT 'ladder' FROM ladder_sessions WHERE user_id=? AND date(ended_at)=date('now')
              UNION ALL SELECT 'ttt' FROM ttt_sessions WHERE user_id=? AND date(ended_at)=date('now')
            )
        """, { _s in
            sqlite3_bind_int64(_s, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_s, 2, sqlite3_int64(userId))
            sqlite3_bind_int64(_s, 3, sqlite3_int64(userId))
            sqlite3_bind_int64(_s, 4, sqlite3_int64(userId))
            sqlite3_bind_int64(_s, 5, sqlite3_int64(userId))
        })

        // totals across modes
        let _totalQuestions = scalarInt("""
            SELECT (
              IFNULL((SELECT SUM(questions_total) FROM quiz_sessions WHERE user_id=?),0) +
              IFNULL((SELECT SUM(cards_reviewed) FROM flashcard_review_sessions WHERE user_id=?),0) +
              IFNULL((SELECT SUM(questions_total) FROM blocks_sessions WHERE user_id=?),0)
            )
        """, { _s in
            sqlite3_bind_int64(_s, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_s, 2, sqlite3_int64(userId))
            sqlite3_bind_int64(_s, 3, sqlite3_int64(userId))
        })

        // minutes played (sum durations where available)
        let _minutesPlayed = scalarDouble("""
            SELECT (
              IFNULL((SELECT SUM(duration_sec) FROM quiz_sessions WHERE user_id=?),0) +
              IFNULL((SELECT SUM(duration_sec) FROM flashcard_review_sessions WHERE user_id=?),0)
            ) / 60.0
        """, { _s in
            sqlite3_bind_int64(_s, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_s, 2, sqlite3_int64(userId))
        })

        // ended recently (guard against accidental unlocks on early exits)
        let _frEndedRecentlyCount = scalarInt("SELECT COUNT(1) FROM flashcard_review_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes');", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
        let _frEndedRecently = _frEndedRecentlyCount > 0
        let _quizEndedRecentlyCount = scalarInt("SELECT COUNT(1) FROM quiz_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes');", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
        let _quizEndedRecently = _quizEndedRecentlyCount > 0
        let _blocksEndedRecentlyCount = scalarInt("SELECT COUNT(1) FROM blocks_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes');", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
        let _blocksEndedRecently = _blocksEndedRecentlyCount > 0
        let _mlEndedRecentlyCount = scalarInt("SELECT COUNT(1) FROM ladder_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes');", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
        let _mlEndedRecently = _mlEndedRecentlyCount > 0
        let _tttEndedRecentlyCount = scalarInt("SELECT COUNT(1) FROM ttt_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes');", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
        let _tttEndedRecently = _tttEndedRecentlyCount > 0

        // get recent session accuracies for accuracy achievements
        var _frRecentAccuracy: Double? = nil
        if _frEndedRecently
        {
            let _acc = scalarDouble("SELECT CASE WHEN cards_reviewed > 0 THEN correct*1.0/cards_reviewed ELSE 0.0 END FROM flashcard_review_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes') ORDER BY ended_at DESC LIMIT 1;", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
            if _acc > 0.0
            {
                _frRecentAccuracy = _acc
            }
        }

        var _quizRecentAccuracy: Double? = nil
        if _quizEndedRecently
        {
            let _acc = scalarDouble("SELECT CASE WHEN questions_total > 0 THEN questions_correct*1.0/questions_total ELSE 0.0 END FROM quiz_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes') ORDER BY ended_at DESC LIMIT 1;", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
            if _acc > 0.0
            {
                _quizRecentAccuracy = _acc
            }
        }

        var _blocksRecentAccuracy: Double? = nil
        if _blocksEndedRecently
        {
            let _acc = scalarDouble("SELECT CASE WHEN questions_total > 0 THEN questions_correct*1.0/questions_total ELSE 0.0 END FROM blocks_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes') ORDER BY ended_at DESC LIMIT 1;", { _s in sqlite3_bind_int64(_s, 1, sqlite3_int64(userId)) })
            if _acc > 0.0
            {
                _blocksRecentAccuracy = _acc
            }
        }

        // simple streak: consecutive days with any ended session up to today
        let _streakDays = computeStreak(db: db, userId: userId)

        return AchievementFacts(
            frTotalSessions: Int(_frTotal),
            quizTotalSessions: Int(_quizTotal),
            blocksTotalSessions: Int(_blocksTotal),
            mlTotalSessions: Int(_mlTotal),
            tttTotalSessions: Int(_tttTotal),
            frEndedRecently: _frEndedRecently,
            quizEndedRecently: _quizEndedRecently,
            blocksEndedRecently: _blocksEndedRecently,
            mlEndedRecently: _mlEndedRecently,
            tttEndedRecently: _tttEndedRecently,
            frPerfectOnce: _frPerfect,
            quizPerfectOnce: _quizPerfect,
            blocksBestScore: Int(_blocksBest),
            mlHighestLevel: Int(_mlHighest),
            modesPlayedToday: Int(_modesToday),
            totalQuestions: Int(_totalQuestions),
            minutesPlayed: Int(_minutesPlayed),
            streakDays: Int(_streakDays),
            frRecentAccuracy: _frRecentAccuracy,
            quizRecentAccuracy: _quizRecentAccuracy,
            blocksRecentAccuracy: _blocksRecentAccuracy
        )
    }

    private func computeStreak(db: OpaquePointer?, userId: Int) -> Int
    {
        var _days = 0
        let _fmt = DateFormatter()
        _fmt.timeZone = TimeZone(secondsFromGMT: 0)
        _fmt.dateFormat = "yyyy-MM-dd"

        // collect distinct days
        let _sql = """
        SELECT DISTINCT date(ended_at)
        FROM (
          SELECT ended_at FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL
          UNION ALL SELECT ended_at FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL
          UNION ALL SELECT ended_at FROM blocks_sessions WHERE user_id=? AND ended_at IS NOT NULL
          UNION ALL SELECT ended_at FROM ladder_sessions WHERE user_id=? AND ended_at IS NOT NULL
          UNION ALL SELECT ended_at FROM ttt_sessions WHERE user_id=? AND ended_at IS NOT NULL
        ) ORDER BY 1 DESC
        """
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return 0
        }
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
        sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
        sqlite3_bind_int64(_stmt, 3, sqlite3_int64(userId))
        sqlite3_bind_int64(_stmt, 4, sqlite3_int64(userId))
        sqlite3_bind_int64(_stmt, 5, sqlite3_int64(userId))
        defer
        {
            sqlite3_finalize(_stmt)
        }

        let _cursor = Date()
        while sqlite3_step(_stmt) == SQLITE_ROW
        {
            if let _txt = sqlite3_column_text(_stmt, 0)
            {
                let _dayStr = String(cString: _txt)
                if let _d = _fmt.date(from: _dayStr)
                {
                    // if the day matches the current cursor day, increment and move cursor back a day
                    let _today = Date()
                    let _expectedDay = Calendar.current.date(byAdding: .day, value: -_days, to: _today)!
                    if Calendar.current.isDate(_d, inSameDayAs: _cursor) ||
                       Calendar.current.isDate(_d, inSameDayAs: _expectedDay)
                    {
                        _days += 1
                        continue
                    }
                    break
                }
            }
        }
        return _days
    }

    // public method to unlock achievements (for use from SetPersistence with existing DB connection)
    func unlockAchievements(db: OpaquePointer?, userId: Int, keys: [String])
    {
        unlock(db: db, userId: userId, keys: keys)
    }
    
    private func unlock(db: OpaquePointer?, userId: Int, keys: [String])
    {
        guard !keys.isEmpty else
        {
            return
        }

        var _newlyUnlocked: [String] = []

        let _sql = """
        INSERT OR IGNORE INTO user_achievements(user_id, achievement_id, unlocked_at)
        SELECT ?, a.id, strftime('%Y-%m-%dT%H:%M:%fZ','now')
        FROM achievements a
        WHERE a.key = ?;
        """
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }

        for _k in keys
        {
            sqlite3_reset(_stmt)
            sqlite3_clear_bindings(_stmt)
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_text(_stmt, 2, (_k as NSString).utf8String, -1, SQLITE_TRANSIENT)
            let _result = sqlite3_step(_stmt)
            
            // check if this was actually inserted (not ignored due to already existing)
            // SQLITE_DONE means the insert succeeded
            if _result == SQLITE_DONE
            {
                _newlyUnlocked.append(_k)
            }
        }
        
        // notify about newly unlocked achievements
        if !_newlyUnlocked.isEmpty
        {
            AchievementNotificationManager.shared.notifyAchievementsUnlocked(achievementKeys: _newlyUnlocked)
        }
    }
}

