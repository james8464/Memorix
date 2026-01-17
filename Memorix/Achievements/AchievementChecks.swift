/*
 * Converted to SQLite.swift
 *
 * Main changes:
 * - Replaced `import SQLite3` with `import SQLite`
 * - Removed `SQLITE_TRANSIENT` constant (not needed with SQLite.swift)
 * - Replaced `OpaquePointer?` database handles with `Connection?` from SQLite.swift
 * - Replaced `sqlite3_prepare_v2`/`sqlite3_step`/`sqlite3_finalize` with `db.prepare()` and row iteration
 * - Replaced `sqlite3_column_*` with row index access
 * - Replaced `sqlite3_bind_*` with parameter binding in `db.prepare()`
 * - All SQL execution now uses raw SQL strings via `db.prepare()` to keep code readable and "A-Level friendly"
 */

// humanised

import Foundation
import SQLite

// helper function to check if achievement is already unlocked
private func isAlreadyUnlocked(db: Connection?, userId: Int, key: String) -> Bool
{
    guard let _db = db else { return false }
    
    // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
    // get achievement ID first
    var _achievementId: Int64 = 0
    let _getAchievementSQL = "SELECT id FROM achievements WHERE key=? LIMIT 1;"
    let _getAchievementStmt = try? _db.prepare(_getAchievementSQL, key)
    if let _row = _getAchievementStmt?.makeIterator().next()
    {
        // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
        if let _id = _row[0] as? Int64
        {
            _achievementId = _id
        }
    }
    
    if _achievementId == 0
    {
        return false
    }
    
    // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
    // check if user has this achievement
    let _checkUserSQL = "SELECT COUNT(1) FROM user_achievements WHERE user_id=? AND achievement_id=?;"
    var _alreadyUnlocked = false
    
    let _checkUserStmt = try? _db.prepare(_checkUserSQL, userId, _achievementId)
    if let _row = _checkUserStmt?.makeIterator().next()
    {
        // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
        if let _count = _row[0] as? Int64
        {
            _alreadyUnlocked = _count > 0
        }
    }
    
    return _alreadyUnlocked
}

// MARK: - Onboarding Achievements

func checkFirstLogin(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "onboarding.first_login")
    {
        return nil
    }
    
    // check if user has any sessions (if they do, they've logged in before)
    let _hasSessions = facts.frTotalSessions > 0 ||
                       facts.quizTotalSessions > 0 ||
                       facts.blocksTotalSessions > 0 ||
                       facts.mlTotalSessions > 0 ||
                       facts.tttTotalSessions > 0
    
    if !_hasSessions
    {
        return "onboarding.first_login"
    }
    
    return nil
}

func checkFirstSetCreated(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "set.first_created")
    {
        return nil
    }
    
    // this is checked separately when a set is created, not here
    // but we include it for completeness
    return nil
}

// simpler version for checking first set created (called when a set is created)
func checkFirstSetCreatedDirect(db: Connection?, userId: Int) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "set.first_created")
    {
        return nil
    }
    
    // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
    // check if this is the user's first set
    let _sql = "SELECT COUNT(1) FROM flashcard_sets WHERE user_id = ?;"
    var _isFirst = false
    
    guard let _db = db else { return nil }
    let _stmt = try? _db.prepare(_sql, userId)
    if let _row = _stmt?.makeIterator().next()
    {
        // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
        if let _count = _row[0] as? Int64
        {
            _isFirst = _count == 1
        }
    }
    
    if _isFirst
    {
        return "set.first_created"
    }
    
    return nil
}

// simpler version for checking first login (called on login)
func checkFirstLoginDirect(db: Connection?, userId: Int) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "onboarding.first_login")
    {
        return nil
    }
    
    // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
    // check if user has any sessions
    let _sql = """
        SELECT 
            CASE 
                WHEN EXISTS (
                    SELECT 1 FROM flashcard_review_sessions WHERE user_id = ?
                    UNION ALL
                    SELECT 1 FROM quiz_sessions WHERE user_id = ?
                    UNION ALL
                    SELECT 1 FROM blocks_sessions WHERE user_id = ?
                    UNION ALL
                    SELECT 1 FROM ladder_sessions WHERE user_id = ?
                    UNION ALL
                    SELECT 1 FROM ttt_sessions WHERE user_id = ?
                ) THEN 0
                ELSE 1
            END AS is_first_login;
    """
    
    var _isFirst = false
    
    guard let _db = db else { return nil }
    let _stmt = try? _db.prepare(_sql, userId, userId, userId, userId, userId)
    if let _row = _stmt?.makeIterator().next()
    {
        // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
        if let _result = _row[0] as? Int64
        {
            _isFirst = _result == 1
        }
    }
    
    if _isFirst
    {
        return "onboarding.first_login"
    }
    
    return nil
}

// MARK: - First Session Achievements

func checkFirstReview(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "review.first_session")
    {
        return nil
    }
    
    if facts.frTotalSessions >= 1 && facts.frEndedRecently
    {
        return "review.first_session"
    }
    
    return nil
}

func checkFirstQuiz(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "quiz.first_session")
    {
        return nil
    }
    
    if facts.quizTotalSessions >= 1 && facts.quizEndedRecently
    {
        return "quiz.first_session"
    }
    
    return nil
}

func checkBlockParty(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "blocks.first_session")
    {
        return nil
    }
    
    if facts.blocksTotalSessions >= 1 && facts.blocksEndedRecently
    {
        return "blocks.first_session"
    }
    
    return nil
}

func checkFirstLadder(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ml.first_session")
    {
        return nil
    }
    
    if facts.mlTotalSessions >= 1 && facts.mlEndedRecently
    {
        return "ml.first_session"
    }
    
    return nil
}

func checkOpeningMove(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ttt.first_session")
    {
        return nil
    }
    
    if facts.tttTotalSessions >= 1 && facts.tttEndedRecently
    {
        return "ttt.first_session"
    }
    
    return nil
}

// MARK: - Perfect Score Achievements

func checkPerfectRecall(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "review.perfect_100_once")
    {
        return nil
    }
    
    if facts.frPerfectOnce
    {
        return "review.perfect_100_once"
    }
    
    return nil
}

func checkQuizAce(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "quiz.perfect_100_once")
    {
        return nil
    }
    
    if facts.quizPerfectOnce
    {
        return "quiz.perfect_100_once"
    }
    
    return nil
}

// MARK: - Score/Level Achievements

func checkGettingThere(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "blocks.score_500")
    {
        return nil
    }
    
    if facts.blocksBestScore >= 500
    {
        return "blocks.score_500"
    }
    
    return nil
}

func checkClimber(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ml.level_5")
    {
        return nil
    }
    
    if facts.mlHighestLevel >= 5
    {
        return "ml.level_5"
    }
    
    return nil
}

// MARK: - Session Count Achievements

func checkReview10(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "review.10_sessions")
    {
        return nil
    }
    
    if facts.frTotalSessions >= 10
    {
        return "review.10_sessions"
    }
    
    return nil
}

func checkReview25(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "review.25_sessions")
    {
        return nil
    }
    
    if facts.frTotalSessions >= 25
    {
        return "review.25_sessions"
    }
    
    return nil
}

func checkReview50(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "review.50_sessions")
    {
        return nil
    }
    
    if facts.frTotalSessions >= 50
    {
        return "review.50_sessions"
    }
    
    return nil
}

func checkReview100(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "review.100_sessions")
    {
        return nil
    }
    
    if facts.frTotalSessions >= 100
    {
        return "review.100_sessions"
    }
    
    return nil
}

func checkQuiz10(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "quiz.10_sessions")
    {
        return nil
    }
    
    if facts.quizTotalSessions >= 10
    {
        return "quiz.10_sessions"
    }
    
    return nil
}

func checkQuiz25(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "quiz.25_sessions")
    {
        return nil
    }
    
    if facts.quizTotalSessions >= 25
    {
        return "quiz.25_sessions"
    }
    
    return nil
}

func checkQuiz50(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "quiz.50_sessions")
    {
        return nil
    }
    
    if facts.quizTotalSessions >= 50
    {
        return "quiz.50_sessions"
    }
    
    return nil
}

func checkQuiz100(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "quiz.100_sessions")
    {
        return nil
    }
    
    if facts.quizTotalSessions >= 100
    {
        return "quiz.100_sessions"
    }
    
    return nil
}

func checkBlocks10(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "blocks.10_sessions")
    {
        return nil
    }
    
    if facts.blocksTotalSessions >= 10
    {
        return "blocks.10_sessions"
    }
    
    return nil
}

func checkBlocks25(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "blocks.25_sessions")
    {
        return nil
    }
    
    if facts.blocksTotalSessions >= 25
    {
        return "blocks.25_sessions"
    }
    
    return nil
}

func checkBlocks50(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "blocks.50_sessions")
    {
        return nil
    }
    
    if facts.blocksTotalSessions >= 50
    {
        return "blocks.50_sessions"
    }
    
    return nil
}

func checkBlocks100(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "blocks.100_sessions")
    {
        return nil
    }
    
    if facts.blocksTotalSessions >= 100
    {
        return "blocks.100_sessions"
    }
    
    return nil
}

func checkLadder10(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ml.10_sessions")
    {
        return nil
    }
    
    if facts.mlTotalSessions >= 10
    {
        return "ml.10_sessions"
    }
    
    return nil
}

func checkLadder25(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ml.25_sessions")
    {
        return nil
    }
    
    if facts.mlTotalSessions >= 25
    {
        return "ml.25_sessions"
    }
    
    return nil
}

func checkLadder50(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ml.50_sessions")
    {
        return nil
    }
    
    if facts.mlTotalSessions >= 50
    {
        return "ml.50_sessions"
    }
    
    return nil
}

func checkLadder100(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ml.100_sessions")
    {
        return nil
    }
    
    if facts.mlTotalSessions >= 100
    {
        return "ml.100_sessions"
    }
    
    return nil
}

func checkBoard10(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ttt.10_sessions")
    {
        return nil
    }
    
    if facts.tttTotalSessions >= 10
    {
        return "ttt.10_sessions"
    }
    
    return nil
}

func checkBoard25(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ttt.25_sessions")
    {
        return nil
    }
    
    if facts.tttTotalSessions >= 25
    {
        return "ttt.25_sessions"
    }
    
    return nil
}

func checkBoard50(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ttt.50_sessions")
    {
        return nil
    }
    
    if facts.tttTotalSessions >= 50
    {
        return "ttt.50_sessions"
    }
    
    return nil
}

func checkBoard100(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ttt.100_sessions")
    {
        return nil
    }
    
    if facts.tttTotalSessions >= 100
    {
        return "ttt.100_sessions"
    }
    
    return nil
}

// MARK: - Accuracy Achievements

func checkReviewAccuracy70(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "review.accuracy_70")
    {
        return nil
    }
    
    if let _acc = facts.frRecentAccuracy, _acc >= 0.70
    {
        return "review.accuracy_70"
    }
    
    return nil
}

func checkReviewAccuracy80(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "review.accuracy_80")
    {
        return nil
    }
    
    if let _acc = facts.frRecentAccuracy, _acc >= 0.80
    {
        return "review.accuracy_80"
    }
    
    return nil
}

func checkReviewAccuracy90(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "review.accuracy_90")
    {
        return nil
    }
    
    if let _acc = facts.frRecentAccuracy, _acc >= 0.90
    {
        return "review.accuracy_90"
    }
    
    return nil
}

func checkQuizAccuracy70(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "quiz.accuracy_70")
    {
        return nil
    }
    
    if let _acc = facts.quizRecentAccuracy, _acc >= 0.70
    {
        return "quiz.accuracy_70"
    }
    
    return nil
}

func checkQuizAccuracy80(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "quiz.accuracy_80")
    {
        return nil
    }
    
    if let _acc = facts.quizRecentAccuracy, _acc >= 0.80
    {
        return "quiz.accuracy_80"
    }
    
    return nil
}

func checkQuizAccuracy90(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "quiz.accuracy_90")
    {
        return nil
    }
    
    if let _acc = facts.quizRecentAccuracy, _acc >= 0.90
    {
        return "quiz.accuracy_90"
    }
    
    return nil
}

func checkBlocksAccuracy70(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "blocks.accuracy_70")
    {
        return nil
    }
    
    if let _acc = facts.blocksRecentAccuracy, _acc >= 0.70
    {
        return "blocks.accuracy_70"
    }
    
    return nil
}

func checkBlocksAccuracy80(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "blocks.accuracy_80")
    {
        return nil
    }
    
    if let _acc = facts.blocksRecentAccuracy, _acc >= 0.80
    {
        return "blocks.accuracy_80"
    }
    
    return nil
}

func checkBlocksAccuracy90(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "blocks.accuracy_90")
    {
        return nil
    }
    
    if let _acc = facts.blocksRecentAccuracy, _acc >= 0.90
    {
        return "blocks.accuracy_90"
    }
    
    return nil
}

func checkLadderAccuracy70(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ml.accuracy_70")
    {
        return nil
    }
    
    // memory ladder doesn't have recent accuracy in facts, skip for now
    return nil
}

func checkLadderAccuracy80(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ml.accuracy_80")
    {
        return nil
    }
    
    // memory ladder doesn't have recent accuracy in facts, skip for now
    return nil
}

func checkLadderAccuracy90(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ml.accuracy_90")
    {
        return nil
    }
    
    // memory ladder doesn't have recent accuracy in facts, skip for now
    return nil
}

func checkBoardAccuracy70(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ttt.accuracy_70")
    {
        return nil
    }
    
    // tic tac toe doesn't have recent accuracy in facts, skip for now
    return nil
}

func checkBoardAccuracy80(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ttt.accuracy_80")
    {
        return nil
    }
    
    // tic tac toe doesn't have recent accuracy in facts, skip for now
    return nil
}

func checkBoardAccuracy90(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "ttt.accuracy_90")
    {
        return nil
    }
    
    // tic tac toe doesn't have recent accuracy in facts, skip for now
    return nil
}

// MARK: - Volume Achievements

func checkCentury(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "volume.100_questions")
    {
        return nil
    }
    
    if facts.totalQuestions >= 100
    {
        return "volume.100_questions"
    }
    
    return nil
}

func checkFiveHundred(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "volume.500_questions")
    {
        return nil
    }
    
    if facts.totalQuestions >= 500
    {
        return "volume.500_questions"
    }
    
    return nil
}

func checkMillennium(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "volume.1000_questions")
    {
        return nil
    }
    
    if facts.totalQuestions >= 1000
    {
        return "volume.1000_questions"
    }
    
    return nil
}

func check2000Club(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "volume.2000_questions")
    {
        return nil
    }
    
    if facts.totalQuestions >= 2000
    {
        return "volume.2000_questions"
    }
    
    return nil
}

func check3000Club(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "volume.3000_questions")
    {
        return nil
    }
    
    if facts.totalQuestions >= 3000
    {
        return "volume.3000_questions"
    }
    
    return nil
}

func check5000Club(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "volume.5000_questions")
    {
        return nil
    }
    
    if facts.totalQuestions >= 5000
    {
        return "volume.5000_questions"
    }
    
    return nil
}

// MARK: - Time Achievements

func checkHalfHour(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "time.play_30_min_total")
    {
        return nil
    }
    
    if facts.minutesPlayed >= 30
    {
        return "time.play_30_min_total"
    }
    
    return nil
}

func checkMarathon(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "time.play_120_min_total")
    {
        return nil
    }
    
    if facts.minutesPlayed >= 120
    {
        return "time.play_120_min_total"
    }
    
    return nil
}

func checkTime300Min(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "time.300_min")
    {
        return nil
    }
    
    if facts.minutesPlayed >= 300
    {
        return "time.300_min"
    }
    
    return nil
}

func checkTime600Min(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "time.600_min")
    {
        return nil
    }
    
    if facts.minutesPlayed >= 600
    {
        return "time.600_min"
    }
    
    return nil
}

func checkTime1200Min(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "time.1200_min")
    {
        return nil
    }
    
    if facts.minutesPlayed >= 1200
    {
        return "time.1200_min"
    }
    
    return nil
}

// MARK: - Streak Achievements

func checkGettingWarm(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "streak.3_days")
    {
        return nil
    }
    
    if facts.streakDays >= 3
    {
        return "streak.3_days"
    }
    
    return nil
}

func checkOneWeek(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "streak.7_days")
    {
        return nil
    }
    
    if facts.streakDays >= 7
    {
        return "streak.7_days"
    }
    
    return nil
}

func checkStreak14(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "streak.14_days")
    {
        return nil
    }
    
    if facts.streakDays >= 14
    {
        return "streak.14_days"
    }
    
    return nil
}

func checkStreak30(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "streak.30_days")
    {
        return nil
    }
    
    if facts.streakDays >= 30
    {
        return "streak.30_days"
    }
    
    return nil
}

// MARK: - Variety Achievements

func checkVarietyPack(db: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(db: db, userId: userId, key: "variety.play_3_modes_day")
    {
        return nil
    }
    
    if facts.modesPlayedToday >= 3
    {
        return "variety.play_3_modes_day"
    }
    
    return nil
}
