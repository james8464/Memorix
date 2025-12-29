// humanised

import Foundation
import SwiftUI

struct TTTAnalyticsData
{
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

struct TTTSessionSummary
{
    let sessionId: Int64
    let totalGames: Int
    let sessionDate: Date
    let duration: TimeInterval?
    let aiDepth: Int?
    let aiTau: Double?
}

struct TTTSessionDetail
{
    let sessionId: Int64
    let totalGames: Int
    let startDate: Date
    let endDate: Date?
    let duration: TimeInterval?
    let aiDepth: Int?
    let aiTau: Double?
    let games: [TTTGameSummary]
}

struct TTTGameSummary
{
    let gameId: Int64
    let result: String // "win", "loss", "draw"
    let aiDepth: Int
    let aiTau: Double
    let humanAccuracy: Double
    let avgQuestionTime: Double
    let movesTotal: Int
    let remediationCount: Int
    let startDate: Date
    let endDate: Date?
    let duration: TimeInterval?
}

// MARK: - Memory Ladder Analytics Data Models

// represents aggregated analytics data for a user's Memory Ladder sessions
struct MLAnalyticsData
{
    let totalSessions: Int
    let totalRounds: Int
    let highestLevelReached: Int
    let averageLevel: Double
    let totalScore: Double
    let averageScore: Double
    let recentSessions: [MLSessionSummary]
}

// summary of a single Memory Ladder session for analytics
struct MLSessionSummary
{
    let sessionId: Int64
    let totalRounds: Int
    let highestLevel: Int
    let totalScore: Double
    let sessionDate: Date
    let duration: TimeInterval?
}

// detailed information for a single Memory Ladder session
struct MLSessionDetail
{
    let sessionId: Int64
    let totalRounds: Int
    let highestLevel: Int
    let totalScore: Double
    let startDate: Date
    let endDate: Date?
    let duration: TimeInterval?
    let rounds: [MLRoundSummary]
}

// summary of a single Memory Ladder round within a session
struct MLRoundSummary
{
    let roundId: Int64
    let level: Int
    let score: Double
    let startDate: Date
    let endDate: Date?
    let duration: TimeInterval?
    let cardsAnswered: Int
    let correctAnswers: Int
    let accuracy: Double
}
