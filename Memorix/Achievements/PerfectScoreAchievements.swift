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

final class PerfectScoreAchievements: AchievementEvaluator
{
    static let shared = PerfectScoreAchievements()
    private init() {}
    
    public func checkPerfectScores(db: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        
        if facts.frPerfectOnce
        {
            _keys.append("review.perfect_100_once")
        }
        
        if facts.quizPerfectOnce
        {
            _keys.append("quiz.perfect_100_once")
        }
        
        return _keys
    }
    
    func evaluate(db: Connection?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkPerfectScores(db: db, userId: userId, facts: facts)
    }
}
