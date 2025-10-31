import Foundation
import SQLite3

// Protocol for achievement evaluators
protocol AchievementEvaluator
{
    // Evaluates achievements and returns keys that should be unlocked
    func evaluate(db: OpaquePointer?, userId: Int, facts: AchievementFacts) -> [String]
}

// Shared facts structure for all evaluators
struct AchievementFacts
{
    // Session counts
    let frTotalSessions: Int
    let quizTotalSessions: Int
    let blocksTotalSessions: Int
    let mlTotalSessions: Int
    let tttTotalSessions: Int
    
    // Recent session flags
    let frEndedRecently: Bool
    let quizEndedRecently: Bool
    let blocksEndedRecently: Bool
    let mlEndedRecently: Bool
    let tttEndedRecently: Bool
    
    // Perfect scores
    let frPerfectOnce: Bool
    let quizPerfectOnce: Bool
    
    // Best scores/levels
    let blocksBestScore: Int
    let mlHighestLevel: Int
    
    // Aggregates
    let modesPlayedToday: Int
    let totalQuestions: Int
    let minutesPlayed: Int
    let streakDays: Int
    
    // Single session accuracy for review/quiz/blocks
    let frRecentAccuracy: Double? // 0.0-1.0 if session ended recently
    let quizRecentAccuracy: Double? // 0.0-1.0 if session ended recently
    let blocksRecentAccuracy: Double? // 0.0-1.0 if session ended recently
}

