import Foundation
import SQLite3

// Evaluates accuracy tier achievements (70%, 80%, 90%)
final class AccuracyAchievements: AchievementEvaluator
{
    static let shared = AccuracyAchievements()
    private init() {}
    
    // Public method to check accuracy achievements
    public func checkAccuracy(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        
        // Check recent session accuracies
        if let frAcc = facts.frRecentAccuracy
        {
            if frAcc >= 0.70 { _keys.append("review.accuracy_70") }
            if frAcc >= 0.80 { _keys.append("review.accuracy_80") }
            if frAcc >= 0.90 { _keys.append("review.accuracy_90") }
        }
        
        if let quizAcc = facts.quizRecentAccuracy
        {
            if quizAcc >= 0.70 { _keys.append("quiz.accuracy_70") }
            if quizAcc >= 0.80 { _keys.append("quiz.accuracy_80") }
            if quizAcc >= 0.90 { _keys.append("quiz.accuracy_90") }
        }
        
        if let blocksAcc = facts.blocksRecentAccuracy
        {
            if blocksAcc >= 0.70 { _keys.append("blocks.accuracy_70") }
            if blocksAcc >= 0.80 { _keys.append("blocks.accuracy_80") }
            if blocksAcc >= 0.90 { _keys.append("blocks.accuracy_90") }
        }
        
        return _keys
    }
    
    func evaluate(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkAccuracy(db: db, userId: userId, facts: facts)
    }
}

