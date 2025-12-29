// humanised

import Foundation
import SQLite3

final class SessionCountAchievements: AchievementEvaluator
{
    static let shared = SessionCountAchievements()
    private init() {}
    
    public func checkSessionCounts(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        var _keys: [String] = []
        
        if facts.frTotalSessions >= 10
        {
            _keys.append("review.10_sessions")
        }
        if facts.frTotalSessions >= 25
        {
            _keys.append("review.25_sessions")
        }
        if facts.frTotalSessions >= 50
        {
            _keys.append("review.50_sessions")
        }
        if facts.frTotalSessions >= 100
        {
            _keys.append("review.100_sessions")
        }
        
        // quiz sessions
        if facts.quizTotalSessions >= 10
        {
            _keys.append("quiz.10_sessions")
        }
        if facts.quizTotalSessions >= 25
        {
            _keys.append("quiz.25_sessions")
        }
        if facts.quizTotalSessions >= 50
        {
            _keys.append("quiz.50_sessions")
        }
        if facts.quizTotalSessions >= 100
        {
            _keys.append("quiz.100_sessions")
        }
        
        // blocks sessions
        if facts.blocksTotalSessions >= 10
        {
            _keys.append("blocks.10_sessions")
        }
        if facts.blocksTotalSessions >= 25
        {
            _keys.append("blocks.25_sessions")
        }
        if facts.blocksTotalSessions >= 50
        {
            _keys.append("blocks.50_sessions")
        }
        if facts.blocksTotalSessions >= 100
        {
            _keys.append("blocks.100_sessions")
        }
        
        // memory ladder sessions
        if facts.mlTotalSessions >= 10
        {
            _keys.append("ml.10_sessions")
        }
        if facts.mlTotalSessions >= 25
        {
            _keys.append("ml.25_sessions")
        }
        if facts.mlTotalSessions >= 50
        {
            _keys.append("ml.50_sessions")
        }
        if facts.mlTotalSessions >= 100
        {
            _keys.append("ml.100_sessions")
        }
        
        // tictactoe sessions
        if facts.tttTotalSessions >= 10
        {
            _keys.append("ttt.10_sessions")
        }
        if facts.tttTotalSessions >= 25
        {
            _keys.append("ttt.25_sessions")
        }
        if facts.tttTotalSessions >= 50
        {
            _keys.append("ttt.50_sessions")
        }
        if facts.tttTotalSessions >= 100
        {
            _keys.append("ttt.100_sessions")
        }
        
        return _keys
    }
    
    func evaluate(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
    {
        return checkSessionCounts(db: db, userId: userId, facts: facts)
    }
}

