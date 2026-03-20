import Foundation
import SQLite

func checkVolumeAchievements(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
{
    var _keys: [String] = []

    addAchievementKey(&_keys, database: database, userId: userId, key: "review.10_sessions", shouldUnlock: facts.frTotalSessions >= 10)
    addAchievementKey(&_keys, database: database, userId: userId, key: "review.25_sessions", shouldUnlock: facts.frTotalSessions >= 25)
    addAchievementKey(&_keys, database: database, userId: userId, key: "review.50_sessions", shouldUnlock: facts.frTotalSessions >= 50)
    addAchievementKey(&_keys, database: database, userId: userId, key: "review.100_sessions", shouldUnlock: facts.frTotalSessions >= 100)

    addAchievementKey(&_keys, database: database, userId: userId, key: "quiz.10_sessions", shouldUnlock: facts.quizTotalSessions >= 10)
    addAchievementKey(&_keys, database: database, userId: userId, key: "quiz.25_sessions", shouldUnlock: facts.quizTotalSessions >= 25)
    addAchievementKey(&_keys, database: database, userId: userId, key: "quiz.50_sessions", shouldUnlock: facts.quizTotalSessions >= 50)
    addAchievementKey(&_keys, database: database, userId: userId, key: "quiz.100_sessions", shouldUnlock: facts.quizTotalSessions >= 100)

    addAchievementKey(&_keys, database: database, userId: userId, key: "blocks.10_sessions", shouldUnlock: facts.blocksTotalSessions >= 10)
    addAchievementKey(&_keys, database: database, userId: userId, key: "blocks.25_sessions", shouldUnlock: facts.blocksTotalSessions >= 25)
    addAchievementKey(&_keys, database: database, userId: userId, key: "blocks.50_sessions", shouldUnlock: facts.blocksTotalSessions >= 50)
    addAchievementKey(&_keys, database: database, userId: userId, key: "blocks.100_sessions", shouldUnlock: facts.blocksTotalSessions >= 100)

    addAchievementKey(&_keys, database: database, userId: userId, key: "ml.10_sessions", shouldUnlock: facts.mlTotalSessions >= 10)
    addAchievementKey(&_keys, database: database, userId: userId, key: "ml.25_sessions", shouldUnlock: facts.mlTotalSessions >= 25)
    addAchievementKey(&_keys, database: database, userId: userId, key: "ml.50_sessions", shouldUnlock: facts.mlTotalSessions >= 50)
    addAchievementKey(&_keys, database: database, userId: userId, key: "ml.100_sessions", shouldUnlock: facts.mlTotalSessions >= 100)

    addAchievementKey(&_keys, database: database, userId: userId, key: "ttt.10_sessions", shouldUnlock: facts.tttTotalSessions >= 10)
    addAchievementKey(&_keys, database: database, userId: userId, key: "ttt.25_sessions", shouldUnlock: facts.tttTotalSessions >= 25)
    addAchievementKey(&_keys, database: database, userId: userId, key: "ttt.50_sessions", shouldUnlock: facts.tttTotalSessions >= 50)
    addAchievementKey(&_keys, database: database, userId: userId, key: "ttt.100_sessions", shouldUnlock: facts.tttTotalSessions >= 100)

    addAchievementKey(&_keys, database: database, userId: userId, key: "volume.100_questions", shouldUnlock: facts.totalQuestions >= 100)
    addAchievementKey(&_keys, database: database, userId: userId, key: "volume.500_questions", shouldUnlock: facts.totalQuestions >= 500)
    addAchievementKey(&_keys, database: database, userId: userId, key: "volume.1000_questions", shouldUnlock: facts.totalQuestions >= 1000)
    addAchievementKey(&_keys, database: database, userId: userId, key: "volume.2000_questions", shouldUnlock: facts.totalQuestions >= 2000)
    addAchievementKey(&_keys, database: database, userId: userId, key: "volume.3000_questions", shouldUnlock: facts.totalQuestions >= 3000)
    addAchievementKey(&_keys, database: database, userId: userId, key: "volume.5000_questions", shouldUnlock: facts.totalQuestions >= 5000)

    addAchievementKey(&_keys, database: database, userId: userId, key: "time.play_30_min_total", shouldUnlock: facts.minutesPlayed >= 30)
    addAchievementKey(&_keys, database: database, userId: userId, key: "time.play_120_min_total", shouldUnlock: facts.minutesPlayed >= 120)
    addAchievementKey(&_keys, database: database, userId: userId, key: "time.300_min", shouldUnlock: facts.minutesPlayed >= 300)
    addAchievementKey(&_keys, database: database, userId: userId, key: "time.600_min", shouldUnlock: facts.minutesPlayed >= 600)
    addAchievementKey(&_keys, database: database, userId: userId, key: "time.1200_min", shouldUnlock: facts.minutesPlayed >= 1200)

    return _keys
}
