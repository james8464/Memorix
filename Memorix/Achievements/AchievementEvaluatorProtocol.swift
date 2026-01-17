/*
 * Converted to SQLite.swift
 *
 * Main changes:
 * - Replaced `import SQLite3` with `import SQLite`
 * - Replaced `OpaquePointer?` database handles with `Connection?` from SQLite.swift
 * - Protocol signature updated to use `Connection?` instead of `OpaquePointer?`
 */

// humanised

import Foundation
import SQLite

protocol AchievementEvaluator
{
    func evaluate(db: Connection?, userId: Int, facts: AchievementFacts) -> [String]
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
