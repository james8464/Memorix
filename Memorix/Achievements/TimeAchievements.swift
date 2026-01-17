/*
 * Converted to SQLite.swift
 *
 * Main changes:
 * - Replaced `import SQLite3` with `import SQLite`
 * - Replaced `OpaquePointer?` database handles with `Connection?` from SQLite.swift
 * - Function signatures updated to use `Connection?` instead of `OpaquePointer?`
 */

// humanised

import Foundation
import SQLite

final class TimeAchievements: AchievementEvaluator
{
    static let shared = TimeAchievements()
    private init() {}
    
    public func checkTime(db: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        
        if facts.minutesPlayed >= 30
        {
            _keys.append("time.play_30_min_total")
        }
        if facts.minutesPlayed >= 120
        {
            _keys.append("time.play_120_min_total")
        }
        if facts.minutesPlayed >= 300
        {
            _keys.append("time.300_min")
        }
        if facts.minutesPlayed >= 600
        {
            _keys.append("time.600_min")
        }
        if facts.minutesPlayed >= 1200
        {
            _keys.append("time.1200_min")
        }
        
        return _keys
    }
    
    func evaluate(db: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkTime(db: db, userId: userId, facts: facts)
    }
}
