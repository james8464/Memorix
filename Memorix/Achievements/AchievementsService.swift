import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

final class AchievementsService
{
    static let shared = AchievementsService()
    private init() {}

    // checks for first login achievement and unlocks if applicable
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
        defer { sqlite3_close(_db) }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let _keys = OnboardingAchievements.shared.checkFirstLogin(db: _db, userId: userId)
        if !_keys.isEmpty
        {
            unlock(db: _db, userId: userId, keys: _keys)
        }
    }
    
    // checks for first set created achievement and unlocks if applicable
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
        defer { sqlite3_close(_db) }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let _keys = OnboardingAchievements.shared.checkFirstSetCreated(db: _db, userId: userId)
        if !_keys.isEmpty
        {
            unlock(db: _db, userId: userId, keys: _keys)
        }
    }

    // checks rules after a session ends and unlocks any newly earned achievements
    func checkAndUnlock(db: OpaquePointer?, userId: Int, setId: Int, mode: String)
    {
        guard let _db = db else { return }
        sqlite3_busy_timeout(_db, 5000)

        // Compute facts via SQL
        let _facts = gatherFacts(db: _db, userId: userId, mode: mode)

        // Collect achievement keys from all evaluators
        var _keys: [String] = []

        // First session achievements (mode-specific)
        _keys.append(contentsOf: FirstSessionAchievements.shared.checkFirstSession(
            db: _db,
            userId: userId,
            mode: mode,
            facts: _facts
        ))

        // Perfect score achievements
        _keys.append(contentsOf: PerfectScoreAchievements.shared.checkPerfectScores(
            db: _db,
            userId: userId,
            facts: _facts
        ))

        // Session count achievements
        _keys.append(contentsOf: SessionCountAchievements.shared.checkSessionCounts(
            db: _db,
            userId: userId,
            facts: _facts
        ))

        // Accuracy achievements
        _keys.append(contentsOf: AccuracyAchievements.shared.checkAccuracy(
            db: _db,
            userId: userId,
            facts: _facts
        ))

        // Score achievements
        _keys.append(contentsOf: ScoreAchievements.shared.checkScores(
            db: _db,
            userId: userId,
            facts: _facts
        ))

        // Volume achievements
        _keys.append(contentsOf: VolumeAchievements.shared.checkVolume(
            db: _db,
            userId: userId,
            facts: _facts
        ))

        // Time achievements
        _keys.append(contentsOf: TimeAchievements.shared.checkTime(
            db: _db,
            userId: userId,
            facts: _facts
        ))

        // Streak achievements
        _keys.append(contentsOf: StreakAchievements.shared.checkStreak(
            db: _db,
            userId: userId,
            facts: _facts
        ))

        // Variety achievements
        _keys.append(contentsOf: VarietyAchievements.shared.checkVariety(
            db: _db,
            userId: userId,
            facts: _facts
        ))

        unlock(db: _db, userId: userId, keys: _keys)
    }

    // collects lightweight aggregate facts for achievement checks
    private func gatherFacts(db: OpaquePointer?, userId: Int, mode: String) -> AchievementFacts
    {
        func scalarInt(_ sql: String, _ bind: (OpaquePointer?) -> Void) -> Int64
        {
            var stmt: OpaquePointer?
            defer { if let s = stmt { sqlite3_finalize(s) } }
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return 0 }
            bind(stmt)
            if sqlite3_step(stmt) == SQLITE_ROW { return sqlite3_column_int64(stmt, 0) }
            return 0
        }

        func scalarDouble(_ sql: String, _ bind: (OpaquePointer?) -> Void) -> Double
        {
            var stmt: OpaquePointer?
            defer { if let s = stmt { sqlite3_finalize(s) } }
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return 0.0 }
            bind(stmt)
            if sqlite3_step(stmt) == SQLITE_ROW { return sqlite3_column_double(stmt, 0) }
            return 0.0
        }

        // counts per mode
        let frTotal = scalarInt("SELECT COUNT(1) FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL;", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) })
        let quizTotal = scalarInt("SELECT COUNT(1) FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL;", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) })
        let blocksTotal = scalarInt("SELECT COUNT(1) FROM blocks_sessions WHERE user_id=? AND ended_at IS NOT NULL;", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) })
        let mlTotal = scalarInt("SELECT COUNT(1) FROM ladder_sessions WHERE user_id=? AND ended_at IS NOT NULL;", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) })
        let tttTotal = scalarInt("SELECT COUNT(1) FROM ttt_sessions WHERE user_id=? AND ended_at IS NOT NULL;", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) })

        // perfect once checks
        let frPerfect = scalarInt("SELECT COUNT(1) FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL AND cards_reviewed>0 AND correct*1.0/cards_reviewed>=1.0 LIMIT 1;", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) }) > 0
        let quizPerfect = scalarInt("SELECT COUNT(1) FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL AND questions_total>0 AND questions_correct*1.0/questions_total>=1.0 LIMIT 1;", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) }) > 0

        // bests
        let blocksBest = scalarInt("SELECT IFNULL(MAX(score),0) FROM blocks_sessions WHERE user_id=?;", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) })
        let mlHighest = scalarInt("SELECT IFNULL(MAX(highest_level_reached),1) FROM ladder_sessions WHERE user_id=?;", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) })

        // variety (distinct modes today)
        let modesToday = scalarInt("""
            SELECT COUNT(DISTINCT m) FROM (
              SELECT 'review' AS m FROM flashcard_review_sessions WHERE user_id=? AND date(ended_at)=date('now')
              UNION ALL SELECT 'quiz' FROM quiz_sessions WHERE user_id=? AND date(ended_at)=date('now')
              UNION ALL SELECT 'blocks' FROM blocks_sessions WHERE user_id=? AND date(ended_at)=date('now')
              UNION ALL SELECT 'ladder' FROM ladder_sessions WHERE user_id=? AND date(ended_at)=date('now')
              UNION ALL SELECT 'ttt' FROM ttt_sessions WHERE user_id=? AND date(ended_at)=date('now')
            )
        """, { s in
            sqlite3_bind_int64(s, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(s, 2, sqlite3_int64(userId))
            sqlite3_bind_int64(s, 3, sqlite3_int64(userId))
            sqlite3_bind_int64(s, 4, sqlite3_int64(userId))
            sqlite3_bind_int64(s, 5, sqlite3_int64(userId))
        })

        // totals across modes
        let totalQuestions = scalarInt("""
            SELECT (
              IFNULL((SELECT SUM(questions_total) FROM quiz_sessions WHERE user_id=?),0) +
              IFNULL((SELECT SUM(cards_reviewed) FROM flashcard_review_sessions WHERE user_id=?),0) +
              IFNULL((SELECT SUM(questions_total) FROM blocks_sessions WHERE user_id=?),0)
            )
        """, { s in
            sqlite3_bind_int64(s, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(s, 2, sqlite3_int64(userId))
            sqlite3_bind_int64(s, 3, sqlite3_int64(userId))
        })

        // minutes played (sum durations where available)
        let minutesPlayed = scalarDouble("""
            SELECT (
              IFNULL((SELECT SUM(duration_sec) FROM quiz_sessions WHERE user_id=?),0) +
              IFNULL((SELECT SUM(duration_sec) FROM flashcard_review_sessions WHERE user_id=?),0)
            ) / 60.0
        """, { s in
            sqlite3_bind_int64(s, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(s, 2, sqlite3_int64(userId))
        })

        // ended recently (guard against accidental unlocks on early exits)
        let frEndedRecently = scalarInt("SELECT COUNT(1) FROM flashcard_review_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes');", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) }) > 0
        let quizEndedRecently = scalarInt("SELECT COUNT(1) FROM quiz_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes');", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) }) > 0
        let blocksEndedRecently = scalarInt("SELECT COUNT(1) FROM blocks_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes');", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) }) > 0
        let mlEndedRecently = scalarInt("SELECT COUNT(1) FROM ladder_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes');", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) }) > 0
        let tttEndedRecently = scalarInt("SELECT COUNT(1) FROM ttt_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes');", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) }) > 0

        // Get recent session accuracies for accuracy achievements
        var frRecentAccuracy: Double? = nil
        if frEndedRecently
        {
            let acc = scalarDouble("SELECT CASE WHEN cards_reviewed > 0 THEN correct*1.0/cards_reviewed ELSE 0.0 END FROM flashcard_review_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes') ORDER BY ended_at DESC LIMIT 1;", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) })
            if acc > 0.0 { frRecentAccuracy = acc }
        }

        var quizRecentAccuracy: Double? = nil
        if quizEndedRecently
        {
            let acc = scalarDouble("SELECT CASE WHEN questions_total > 0 THEN questions_correct*1.0/questions_total ELSE 0.0 END FROM quiz_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes') ORDER BY ended_at DESC LIMIT 1;", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) })
            if acc > 0.0 { quizRecentAccuracy = acc }
        }

        var blocksRecentAccuracy: Double? = nil
        if blocksEndedRecently
        {
            let acc = scalarDouble("SELECT CASE WHEN questions_total > 0 THEN questions_correct*1.0/questions_total ELSE 0.0 END FROM blocks_sessions WHERE user_id=? AND ended_at >= datetime('now','-15 minutes') ORDER BY ended_at DESC LIMIT 1;", { s in sqlite3_bind_int64(s, 1, sqlite3_int64(userId)) })
            if acc > 0.0 { blocksRecentAccuracy = acc }
        }

        // simple streak: consecutive days with any ended session up to today
        let streakDays = computeStreak(db: db, userId: userId)

        return AchievementFacts(
            frTotalSessions: Int(frTotal),
            quizTotalSessions: Int(quizTotal),
            blocksTotalSessions: Int(blocksTotal),
            mlTotalSessions: Int(mlTotal),
            tttTotalSessions: Int(tttTotal),
            frEndedRecently: frEndedRecently,
            quizEndedRecently: quizEndedRecently,
            blocksEndedRecently: blocksEndedRecently,
            mlEndedRecently: mlEndedRecently,
            tttEndedRecently: tttEndedRecently,
            frPerfectOnce: frPerfect,
            quizPerfectOnce: quizPerfect,
            blocksBestScore: Int(blocksBest),
            mlHighestLevel: Int(mlHighest),
            modesPlayedToday: Int(modesToday),
            totalQuestions: Int(totalQuestions),
            minutesPlayed: Int(minutesPlayed),
            streakDays: Int(streakDays),
            frRecentAccuracy: frRecentAccuracy,
            quizRecentAccuracy: quizRecentAccuracy,
            blocksRecentAccuracy: blocksRecentAccuracy
        )
    }

    private func computeStreak(db: OpaquePointer?, userId: Int) -> Int
    {
        var days = 0
        let fmt = DateFormatter()
        fmt.timeZone = TimeZone(secondsFromGMT: 0)
        fmt.dateFormat = "yyyy-MM-dd"

        // collect distinct days
        let sql = """
        SELECT DISTINCT date(ended_at)
        FROM (
          SELECT ended_at FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL
          UNION ALL SELECT ended_at FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL
          UNION ALL SELECT ended_at FROM blocks_sessions WHERE user_id=? AND ended_at IS NOT NULL
          UNION ALL SELECT ended_at FROM ladder_sessions WHERE user_id=? AND ended_at IS NOT NULL
          UNION ALL SELECT ended_at FROM ttt_sessions WHERE user_id=? AND ended_at IS NOT NULL
        ) ORDER BY 1 DESC
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return 0 }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        sqlite3_bind_int64(stmt, 2, sqlite3_int64(userId))
        sqlite3_bind_int64(stmt, 3, sqlite3_int64(userId))
        sqlite3_bind_int64(stmt, 4, sqlite3_int64(userId))
        sqlite3_bind_int64(stmt, 5, sqlite3_int64(userId))
        defer { sqlite3_finalize(stmt) }

        let cursor = Date()
        while sqlite3_step(stmt) == SQLITE_ROW
        {
            if let txt = sqlite3_column_text(stmt, 0)
            {
                let dayStr = String(cString: txt)
                if let d = fmt.date(from: dayStr)
                {
                    // if the day matches the current cursor day, increment and move cursor back a day
                    if Calendar.current.isDate(d, inSameDayAs: cursor) ||
                       Calendar.current.isDate(d, inSameDayAs: Calendar.current.date(byAdding: .day, value: -days, to: Date())!)
                    {
                        days += 1
                        continue
                    }
                    break
                }
            }
        }
        return days
    }

    /// Public method to unlock achievements (for use from SetPersistence with existing DB connection)
    func unlockAchievements(db: OpaquePointer?, userId: Int, keys: [String])
    {
        unlock(db: db, userId: userId, keys: keys)
    }
    
    private func unlock(db: OpaquePointer?, userId: Int, keys: [String])
    {
        guard !keys.isEmpty else { return }

        var _newlyUnlocked: [String] = []

        let sql = """
        INSERT OR IGNORE INTO user_achievements(user_id, achievement_id, unlocked_at)
        SELECT ?, a.id, strftime('%Y-%m-%dT%H:%M:%fZ','now')
        FROM achievements a
        WHERE a.key = ?;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }

        for k in keys
        {
            sqlite3_reset(stmt)
            sqlite3_clear_bindings(stmt)
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_text(stmt, 2, (k as NSString).utf8String, -1, SQLITE_TRANSIENT)
            let _result = sqlite3_step(stmt)
            
            // Check if this was actually inserted (not ignored due to already existing)
            // SQLITE_DONE means the insert succeeded
            if _result == SQLITE_DONE
            {
                _newlyUnlocked.append(k)
            }
        }
        
        // Notify about newly unlocked achievements
        if !_newlyUnlocked.isEmpty
        {
            AchievementNotificationManager.shared.notifyAchievementsUnlocked(achievementKeys: _newlyUnlocked)
        }
    }
}

