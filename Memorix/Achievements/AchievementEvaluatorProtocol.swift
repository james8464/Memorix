// humanised

import Foundation
import SQLite3

protocol AchievementEvaluator
{
    func evaluate(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
}

struct AchievementFacts
{
    let frTotalSessions: Int
    let quizTotalSessions: Int
    let blocksTotalSessions: Int
    let mlTotalSessions: Int
    let tttTotalSessions: Int
    
    let frEndedRecently: Bool
    let quizEndedRecently: Bool
    let blocksEndedRecently: Bool
    let mlEndedRecently: Bool
    let tttEndedRecently: Bool
    
    let frPerfectOnce: Bool
    let quizPerfectOnce: Bool
    
    let blocksBestScore: Int
    let mlHighestLevel: Int
    
    let modesPlayedToday: Int
    let totalQuestions: Int
    let minutesPlayed: Int
    let streakDays: Int
    
    let frRecentAccuracy: Double?
    let quizRecentAccuracy: Double?
    let blocksRecentAccuracy: Double?
}

