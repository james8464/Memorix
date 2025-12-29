// humanised

import Foundation
import SQLite3

final class AccuracyAchievements: AchievementEvaluator
{
    static let shared = AccuracyAchievements()
    private init() {}
    
    public func checkAccuracy(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        
        if let _frAcc = facts.frRecentAccuracy
        {
            if _frAcc >= 0.70
            {
                _keys.append("review.accuracy_70")
            }
            if _frAcc >= 0.80
            {
                _keys.append("review.accuracy_80")
            }
            if _frAcc >= 0.90
            {
                _keys.append("review.accuracy_90")
            }
        }
        
        if let _quizAcc = facts.quizRecentAccuracy
        {
            if _quizAcc >= 0.70
            {
                _keys.append("quiz.accuracy_70")
            }
            if _quizAcc >= 0.80
            {
                _keys.append("quiz.accuracy_80")
            }
            if _quizAcc >= 0.90
            {
                _keys.append("quiz.accuracy_90")
            }
        }
        
        if let _blocksAcc = facts.blocksRecentAccuracy
        {
            if _blocksAcc >= 0.70
            {
                _keys.append("blocks.accuracy_70")
            }
            if _blocksAcc >= 0.80
            {
                _keys.append("blocks.accuracy_80")
            }
            if _blocksAcc >= 0.90
            {
                _keys.append("blocks.accuracy_90")
            }
        }
        
        return _keys
    }
    
    func evaluate(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkAccuracy(db: db, userId: userId, facts: facts)
    }
}

