import Foundation
import SQLite3

// Evaluates first session achievements for each game mode
final class FirstSessionAchievements: AchievementEvaluator
{
    static let shared = FirstSessionAchievements()
    private init() {}
    
    // Public method to check first session achievements
    public func checkFirstSession(db: OpaquePointer?, userId: Int, mode: String, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        
        switch mode
        {
        case "flashcard":
            if facts.frTotalSessions >= 1 && facts.frEndedRecently
            {
                _keys.append("review.first_session")
            }
        case "quiz":
            if facts.quizTotalSessions >= 1 && facts.quizEndedRecently
            {
                _keys.append("quiz.first_session")
            }
        case "blocks":
            if facts.blocksTotalSessions >= 1 && facts.blocksEndedRecently
            {
                _keys.append("blocks.first_session")
            }
        case "memoryLadder":
            if facts.mlTotalSessions >= 1 && facts.mlEndedRecently
            {
                _keys.append("ml.first_session")
            }
        case "ticTacToe":
            if facts.tttTotalSessions >= 1 && facts.tttEndedRecently
            {
                _keys.append("ttt.first_session")
            }
        default:
            break
        }
        
        return _keys
    }
    
    func evaluate(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        // Not used directly - use checkFirstSession with mode parameter
        return []
    }
}

