import Foundation
import SwiftUI

// MARK: - TicTacToe Analytics Data Models

/// Represents aggregated analytics data for a user's TicTacToe sessions
struct TTTAnalyticsData {
    let totalSessions: Int
    let totalGames: Int
    let wins: Int
    let losses: Int
    let draws: Int
    let averageAccuracy: Double
    let averageQuestionTime: Double
    let averageMoves: Double
    let averageAIDepth: Double
    let averageRemediation: Double
    let recentSessions: [TTTSessionSummary]
}

/// Summary of a single TicTacToe session for analytics
struct TTTSessionSummary {
    let sessionId: Int64
    let totalGames: Int
    let sessionDate: Date
    let duration: TimeInterval?
    let aiDepth: Int?
    let aiTau: Double?
}

// MARK: - Memory Ladder Analytics Data Models

/// Represents aggregated analytics data for a user's Memory Ladder sessions
struct MLAnalyticsData {
    let totalSessions: Int
    let totalRounds: Int
    let highestLevelReached: Int
    let averageLevel: Double
    let totalScore: Double
    let averageScore: Double
    let recentSessions: [MLSessionSummary]
}

/// Summary of a single Memory Ladder session for analytics
struct MLSessionSummary {
    let sessionId: Int64
    let totalRounds: Int
    let highestLevel: Int
    let totalScore: Double
    let sessionDate: Date
    let duration: TimeInterval?
}
