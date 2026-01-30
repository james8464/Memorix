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
    let averageAccuracy: Double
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
