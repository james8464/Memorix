import Foundation
import SQLite

func checkConsistencyAchievements(database: Connection?, userId: Int, facts: AchievementFacts) -> [String]
{
    var _keys: [String] = []

    addAchievementKey(&_keys, database: database, userId: userId, key: "streak.3_days", shouldUnlock: facts.streakDays >= 3)
    addAchievementKey(&_keys, database: database, userId: userId, key: "streak.7_days", shouldUnlock: facts.streakDays >= 7)
    addAchievementKey(&_keys, database: database, userId: userId, key: "streak.14_days", shouldUnlock: facts.streakDays >= 14)
    addAchievementKey(&_keys, database: database, userId: userId, key: "streak.30_days", shouldUnlock: facts.streakDays >= 30)

    addAchievementKey(&_keys, database: database, userId: userId, key: "variety.play_3_modes_day", shouldUnlock: facts.modesPlayedToday >= 3)

    return _keys
}
