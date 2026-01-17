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

final class VarietyAchievements: AchievementEvaluator
{
    static let shared = VarietyAchievements()
    private init() {}
    
    public func checkVariety(db: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        
        if facts.modesPlayedToday >= 3
        {
            _keys.append("variety.play_3_modes_day")
        }
        
        return _keys
    }
    
    func evaluate(db: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkVariety(db: db, userId: userId, facts: facts)
    }
}
