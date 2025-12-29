// humanised

import Foundation
import SQLite3

final class VolumeAchievements: AchievementEvaluator
{
    static let shared = VolumeAchievements()
    private init() {}
    
    public func checkVolume(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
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
    
    func evaluate(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkVolume(db: db, userId: userId, facts: facts)
    }
}

