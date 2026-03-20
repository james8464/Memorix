import Foundation
import SQLite

func checkPerformanceAchievements(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
{
    var _keys: [String] = []

    addAchievementKey(&_keys, database: database, userId: userId, key: "review.first_session", shouldUnlock: facts.frTotalSessions >= 1 && facts.frEndedRecently)
    addAchievementKey(&_keys, database: database, userId: userId, key: "quiz.first_session", shouldUnlock: facts.quizTotalSessions >= 1 && facts.quizEndedRecently)
    addAchievementKey(&_keys, database: database, userId: userId, key: "blocks.first_session", shouldUnlock: facts.blocksTotalSessions >= 1 && facts.blocksEndedRecently)
    addAchievementKey(&_keys, database: database, userId: userId, key: "ml.first_session", shouldUnlock: facts.mlTotalSessions >= 1 && facts.mlEndedRecently)
    addAchievementKey(&_keys, database: database, userId: userId, key: "ttt.first_session", shouldUnlock: facts.tttTotalSessions >= 1 && facts.tttEndedRecently)

    addAchievementKey(&_keys, database: database, userId: userId, key: "review.perfect_100_once", shouldUnlock: facts.frPerfectOnce)
    addAchievementKey(&_keys, database: database, userId: userId, key: "quiz.perfect_100_once", shouldUnlock: facts.quizPerfectOnce)

    addAchievementKey(&_keys, database: database, userId: userId, key: "blocks.score_500", shouldUnlock: facts.blocksBestScore >= 500)
    addAchievementKey(&_keys, database: database, userId: userId, key: "ml.level_5", shouldUnlock: facts.mlHighestLevel >= 5)

    if let _accuracy = facts.frRecentAccuracy
    {
        addAchievementKey(&_keys, database: database, userId: userId, key: "review.accuracy_70", shouldUnlock: _accuracy >= 0.70)
        addAchievementKey(&_keys, database: database, userId: userId, key: "review.accuracy_80", shouldUnlock: _accuracy >= 0.80)
        addAchievementKey(&_keys, database: database, userId: userId, key: "review.accuracy_90", shouldUnlock: _accuracy >= 0.90)
    }

    if let _accuracy = facts.quizRecentAccuracy
    {
        addAchievementKey(&_keys, database: database, userId: userId, key: "quiz.accuracy_70", shouldUnlock: _accuracy >= 0.70)
        addAchievementKey(&_keys, database: database, userId: userId, key: "quiz.accuracy_80", shouldUnlock: _accuracy >= 0.80)
        addAchievementKey(&_keys, database: database, userId: userId, key: "quiz.accuracy_90", shouldUnlock: _accuracy >= 0.90)
    }

    if let _accuracy = facts.blocksRecentAccuracy
    {
        addAchievementKey(&_keys, database: database, userId: userId, key: "blocks.accuracy_70", shouldUnlock: _accuracy >= 0.70)
        addAchievementKey(&_keys, database: database, userId: userId, key: "blocks.accuracy_80", shouldUnlock: _accuracy >= 0.80)
        addAchievementKey(&_keys, database: database, userId: userId, key: "blocks.accuracy_90", shouldUnlock: _accuracy >= 0.90)
    }

    return _keys
}
