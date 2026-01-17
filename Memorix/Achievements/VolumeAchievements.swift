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

final class VolumeAchievements: AchievementEvaluator
{
    static let shared = VolumeAchievements()
    private init() {}
    
    public func checkVolume(db: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        
        if facts.totalQuestions >= 100
        {
            _keys.append("volume.100_questions")
        }
        if facts.totalQuestions >= 500
        {
            _keys.append("volume.500_questions")
        }
        if facts.totalQuestions >= 1000
        {
            _keys.append("volume.1000_questions")
        }
        if facts.totalQuestions >= 2000
        {
            _keys.append("volume.2000_questions")
        }
        if facts.totalQuestions >= 3000
        {
            _keys.append("volume.3000_questions")
        }
        if facts.totalQuestions >= 5000
        {
            _keys.append("volume.5000_questions")
        }
        
        return _keys
    }
    
    func evaluate(db: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkVolume(db: db, userId: userId, facts: facts)
    }
}
