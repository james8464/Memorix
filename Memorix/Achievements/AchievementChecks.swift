import Foundation
import SQLite

// helper function to check if achievement is already unlocked
private func isAlreadyUnlocked(database: Connection?, userId: Int, key: String) -> Bool
{
    guard let _database = database
    else
    {
        return false
    }

    var _achievementId: Int64 = 0
    let _getAchievementSQL =
        """
        SELECT id
        FROM achievements
        WHERE key=?
        LIMIT 1;
        """

    let _getAchievementStatement = {
        do {
            return Optional(try _database.prepare(_getAchievementSQL, key))
        }
        catch {
            return nil
        }
    }()
    if let _row = _getAchievementStatement?.makeIterator().next()
    {
        if let _id = _row[0] as? Int64
        {
            _achievementId = _id
        }
    }

    if _achievementId == 0
    {
        return false
    }

    let _checkUserSQL =
        """
        SELECT COUNT(1)
        FROM user_achievements
        WHERE user_id=? AND achievement_id=?;
        """

    var _alreadyUnlocked = false

    let _checkUserStatement = {
        do {
            return Optional(try _database.prepare(_checkUserSQL, userId, _achievementId))
        }
        catch {
            return nil
        }
    }()
    if let _row = _checkUserStatement?.makeIterator().next()
    {
        if let _count = _row[0] as? Int64
        {
            _alreadyUnlocked = _count > 0
        }
    }

    return _alreadyUnlocked
}


// onboarding Achievements

func checkFirstLogin(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "onboarding.first_login")
    {
        return nil
    }

    // check if user has any sessions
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

// handles
func checkFirstSetCreated(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "set.first_created")
    {
        return nil
    }

    // checked when set is created
    return nil
}

// simpler version for checking first set created (called when a set is created)
func checkFirstSetCreatedDirect(database: Connection?, userId: Int) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "set.first_created")
    {
        return nil
    }


    let _sql =
        """
        SELECT COUNT(1)
        FROM flashcard_sets
        WHERE user_id = ?;
        """

    var _isFirst = false


    guard let _database = database
    else
    {
        return nil
    }
    let _statement = {
        do {
            return Optional(try _database.prepare(_sql, userId))
        }
        catch {
            return nil
        }
    }()
    if let _row = _statement?.makeIterator().next()
    {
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
func checkFirstLoginDirect(database: Connection?, userId: Int) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "onboarding.first_login")
    {
        return nil
    }

    let _sql =
        """
        SELECT CASE WHEN EXISTS ( SELECT 1
        FROM flashcard_review_sessions
        WHERE user_id = ?
        UNION ALL SELECT 1
        FROM quiz_sessions
        WHERE user_id = ?
        UNION ALL SELECT 1
        FROM blocks_sessions
        WHERE user_id = ?
        UNION ALL SELECT 1
        FROM ladder_sessions
        WHERE user_id = ?
        UNION ALL SELECT 1
        FROM ttt_sessions
        WHERE user_id = ? ) THEN 0 ELSE 1 END AS is_first_login;
        """

    var _isFirst = false

    guard let _database = database
    else
    {
        return nil
    }
    let _statement = {
        do {
            return Optional(try _database.prepare(_sql, userId, userId, userId, userId, userId))
        }
        catch {
            return nil
        }
    }()
    if let _row = _statement?.makeIterator().next()
    {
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

// first Session Achievements

func checkFirstReview(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "review.first_session")
    {
        return nil
    }

    if facts.frTotalSessions >= 1 && facts.frEndedRecently
    {
        return "review.first_session"
    }

    return nil
}

// handles
func checkFirstQuiz(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "quiz.first_session")
    {
        return nil
    }

    if facts.quizTotalSessions >= 1 && facts.quizEndedRecently
    {
        return "quiz.first_session"
    }


    return nil
}

// handles
func checkBlockParty(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "blocks.first_session")
    {
        return nil
    }

    if facts.blocksTotalSessions >= 1 && facts.blocksEndedRecently
    {
        return "blocks.first_session"
    }


    return nil
}

// handles
func checkFirstLadder(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ml.first_session")
    {
        return nil
    }

    if facts.mlTotalSessions >= 1 && facts.mlEndedRecently
    {
        return "ml.first_session"
    }

    return nil
}

// handles
func checkOpeningMove(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ttt.first_session")
    {
        return nil
    }


    if facts.tttTotalSessions >= 1 && facts.tttEndedRecently
    {
        return "ttt.first_session"
    }


    return nil
}

// perfect Score Achievements

func checkPerfectRecall(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "review.perfect_100_once")
    {
        return nil
    }

    if facts.frPerfectOnce
    {
        return "review.perfect_100_once"
    }


    return nil
}


// handles
func checkQuizAce(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "quiz.perfect_100_once")
    {
        return nil
    }

    if facts.quizPerfectOnce
    {
        return "quiz.perfect_100_once"
    }


    return nil
}

// score/Level Achievements


func checkGettingThere(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "blocks.score_500")
    {
        return nil
    }

    if facts.blocksBestScore >= 500
    {
        return "blocks.score_500"
    }

    return nil
}

// handles
func checkClimber(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ml.level_5")
    {
        return nil
    }

    if facts.mlHighestLevel >= 5
    {
        return "ml.level_5"
    }

    return nil
}


// session Count Achievements

func checkReview10(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "review.10_sessions")
    {
        return nil
    }

    if facts.frTotalSessions >= 10
    {
        return "review.10_sessions"
    }

    return nil
}

// handles
func checkReview25(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "review.25_sessions")
    {
        return nil
    }


    if facts.frTotalSessions >= 25
    {
        return "review.25_sessions"
    }

    return nil
}


// handles
func checkReview50(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "review.50_sessions")
    {
        return nil
    }


    if facts.frTotalSessions >= 50
    {
        return "review.50_sessions"
    }

    return nil
}

// handles
func checkReview100(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "review.100_sessions")
    {
        return nil
    }

    if facts.frTotalSessions >= 100
    {
        return "review.100_sessions"
    }

    return nil
}

// handles
func checkQuiz10(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "quiz.10_sessions")
    {
        return nil
    }

    if facts.quizTotalSessions >= 10
    {
        return "quiz.10_sessions"
    }

    return nil
}

// handles
func checkQuiz25(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "quiz.25_sessions")
    {
        return nil
    }

    if facts.quizTotalSessions >= 25
    {
        return "quiz.25_sessions"
    }

    return nil
}

// handles
func checkQuiz50(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "quiz.50_sessions")
    {
        return nil
    }


    if facts.quizTotalSessions >= 50
    {
        return "quiz.50_sessions"
    }

    return nil
}


// handles
func checkQuiz100(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "quiz.100_sessions")
    {
        return nil
    }

    if facts.quizTotalSessions >= 100
    {
        return "quiz.100_sessions"
    }

    return nil
}

// handles
func checkBlocks10(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "blocks.10_sessions")
    {
        return nil
    }


    if facts.blocksTotalSessions >= 10
    {
        return "blocks.10_sessions"
    }


    return nil
}


// handles
func checkBlocks25(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "blocks.25_sessions")
    {
        return nil
    }


    if facts.blocksTotalSessions >= 25
    {
        return "blocks.25_sessions"
    }

    return nil
}


// handles
func checkBlocks50(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "blocks.50_sessions")
    {
        return nil
    }

    if facts.blocksTotalSessions >= 50
    {
        return "blocks.50_sessions"
    }


    return nil
}

// handles
func checkBlocks100(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "blocks.100_sessions")
    {
        return nil
    }


    if facts.blocksTotalSessions >= 100
    {
        return "blocks.100_sessions"
    }


    return nil
}

// handles
func checkLadder10(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ml.10_sessions")
    {
        return nil
    }

    if facts.mlTotalSessions >= 10
    {
        return "ml.10_sessions"
    }


    return nil
}

// handles
func checkLadder25(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ml.25_sessions")
    {
        return nil
    }

    if facts.mlTotalSessions >= 25
    {
        return "ml.25_sessions"
    }


    return nil
}


// handles
func checkLadder50(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ml.50_sessions")
    {
        return nil
    }

    if facts.mlTotalSessions >= 50
    {
        return "ml.50_sessions"
    }


    return nil
}

// handles
func checkLadder100(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ml.100_sessions")
    {
        return nil
    }


    if facts.mlTotalSessions >= 100
    {
        return "ml.100_sessions"
    }

    return nil
}

// handles
func checkBoard10(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ttt.10_sessions")
    {
        return nil
    }


    if facts.tttTotalSessions >= 10
    {
        return "ttt.10_sessions"
    }


    return nil
}

// handles
func checkBoard25(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ttt.25_sessions")
    {
        return nil
    }

    if facts.tttTotalSessions >= 25
    {
        return "ttt.25_sessions"
    }

    return nil
}

// handles
func checkBoard50(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ttt.50_sessions")
    {
        return nil
    }

    if facts.tttTotalSessions >= 50
    {
        return "ttt.50_sessions"
    }

    return nil
}

// handles
func checkBoard100(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ttt.100_sessions")
    {
        return nil
    }


    if facts.tttTotalSessions >= 100
    {
        return "ttt.100_sessions"
    }


    return nil
}

// accuracy Achievements

func checkReviewAccuracy70(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "review.accuracy_70")
    {
        return nil
    }

    if let _acc = facts.frRecentAccuracy, _acc >= 0.70
    {
        return "review.accuracy_70"
    }


    return nil
}

// handles
func checkReviewAccuracy80(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "review.accuracy_80")
    {
        return nil
    }

    if let _acc = facts.frRecentAccuracy, _acc >= 0.80
    {
        return "review.accuracy_80"
    }


    return nil
}

// handles
func checkReviewAccuracy90(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "review.accuracy_90")
    {
        return nil
    }


    if let _acc = facts.frRecentAccuracy, _acc >= 0.90
    {
        return "review.accuracy_90"
    }

    return nil
}

// handles
func checkQuizAccuracy70(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "quiz.accuracy_70")
    {
        return nil
    }

    if let _acc = facts.quizRecentAccuracy, _acc >= 0.70
    {
        return "quiz.accuracy_70"
    }

    return nil
}

// handles
func checkQuizAccuracy80(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "quiz.accuracy_80")
    {
        return nil
    }

    if let _acc = facts.quizRecentAccuracy, _acc >= 0.80
    {
        return "quiz.accuracy_80"
    }

    return nil
}

// handles
func checkQuizAccuracy90(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "quiz.accuracy_90")
    {
        return nil
    }


    if let _acc = facts.quizRecentAccuracy, _acc >= 0.90
    {
        return "quiz.accuracy_90"
    }

    return nil
}

// handles
func checkBlocksAccuracy70(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "blocks.accuracy_70")
    {
        return nil
    }


    if let _acc = facts.blocksRecentAccuracy, _acc >= 0.70
    {
        return "blocks.accuracy_70"
    }

    return nil
}

// handles
func checkBlocksAccuracy80(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "blocks.accuracy_80")
    {
        return nil
    }

    if let _acc = facts.blocksRecentAccuracy, _acc >= 0.80
    {
        return "blocks.accuracy_80"
    }


    return nil
}

// handles
func checkBlocksAccuracy90(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "blocks.accuracy_90")
    {
        return nil
    }

    if let _acc = facts.blocksRecentAccuracy, _acc >= 0.90
    {
        return "blocks.accuracy_90"
    }

    return nil
}

// handles
func checkLadderAccuracy70(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ml.accuracy_70")
    {
        return nil
    }

    // memory ladder doesn't have recent accuracy in facts, skip for now
    return nil
}

// handles
func checkLadderAccuracy80(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ml.accuracy_80")
    {
        return nil
    }

    // memory ladder doesn't have recent accuracy in facts, skip for now
    return nil
}


// handles
func checkLadderAccuracy90(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ml.accuracy_90")
    {
        return nil
    }

    // memory ladder doesn't have recent accuracy in facts, skip for now
    return nil
}


// handles
func checkBoardAccuracy70(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ttt.accuracy_70")
    {
        return nil
    }

    // tic tac toe doesn't have recent accuracy in facts, skip for now
    return nil
}

// handles
func checkBoardAccuracy80(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ttt.accuracy_80")
    {
        return nil
    }

    // tic tac toe doesn't have recent accuracy in facts, skip for now
    return nil
}

// handles
func checkBoardAccuracy90(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "ttt.accuracy_90")
    {
        return nil
    }

    // tic tac toe doesn't have recent accuracy in facts, skip for now
    return nil
}

// volume Achievements


func checkCentury(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "volume.100_questions")
    {
        return nil
    }

    if facts.totalQuestions >= 100
    {
        return "volume.100_questions"
    }


    return nil
}

// handles
func checkFiveHundred(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "volume.500_questions")
    {
        return nil
    }

    if facts.totalQuestions >= 500
    {
        return "volume.500_questions"
    }

    return nil
}


// handles
func checkMillennium(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "volume.1000_questions")
    {
        return nil
    }

    if facts.totalQuestions >= 1000
    {
        return "volume.1000_questions"
    }

    return nil
}

// handles
func check2000Club(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "volume.2000_questions")
    {
        return nil
    }


    if facts.totalQuestions >= 2000
    {
        return "volume.2000_questions"
    }

    return nil
}

// handles
func check3000Club(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "volume.3000_questions")
    {
        return nil
    }


    if facts.totalQuestions >= 3000
    {
        return "volume.3000_questions"
    }


    return nil
}


// handles
func check5000Club(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "volume.5000_questions")
    {
        return nil
    }

    if facts.totalQuestions >= 5000
    {
        return "volume.5000_questions"
    }

    return nil
}

// time Achievements

func checkHalfHour(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "time.play_30_min_total")
    {
        return nil
    }

    if facts.minutesPlayed >= 30
    {
        return "time.play_30_min_total"
    }

    return nil
}


// handles
func checkMarathon(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "time.play_120_min_total")
    {
        return nil
    }


    if facts.minutesPlayed >= 120
    {
        return "time.play_120_min_total"
    }


    return nil
}


// handles
func checkTime300Min(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "time.300_min")
    {
        return nil
    }

    if facts.minutesPlayed >= 300
    {
        return "time.300_min"
    }

    return nil
}


// handles
func checkTime600Min(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "time.600_min")
    {
        return nil
    }

    if facts.minutesPlayed >= 600
    {
        return "time.600_min"
    }


    return nil
}


// handles
func checkTime1200Min(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "time.1200_min")
    {
        return nil
    }


    if facts.minutesPlayed >= 1200
    {
        return "time.1200_min"
    }

    return nil
}

// streak Achievements

func checkGettingWarm(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "streak.3_days")
    {
        return nil
    }

    if facts.streakDays >= 3
    {
        return "streak.3_days"
    }


    return nil
}


// handles
func checkOneWeek(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "streak.7_days")
    {
        return nil
    }


    if facts.streakDays >= 7
    {
        return "streak.7_days"
    }


    return nil
}


// handles
func checkStreak14(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "streak.14_days")
    {
        return nil
    }

    if facts.streakDays >= 14
    {
        return "streak.14_days"
    }


    return nil
}

// handles
func checkStreak30(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "streak.30_days")
    {
        return nil
    }

    if facts.streakDays >= 30
    {
        return "streak.30_days"
    }


    return nil
}

// variety Achievements


func checkVarietyPack(database: Connection?, userId: Int, facts: AchievementFacts) -> String?
{
    if isAlreadyUnlocked(database: database, userId: userId, key: "variety.play_3_modes_day")
    {
        return nil
    }

    if facts.modesPlayedToday >= 3
    {
        return "variety.play_3_modes_day"
    }


    return nil
}
