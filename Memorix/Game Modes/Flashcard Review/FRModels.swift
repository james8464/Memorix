// humanised

import Foundation

// MARK: - Session Models

struct FRSessionSummary {
    let sessionId: Int64
    let cardsReviewed: Int
    let correct: Int
    let sessionDate: Date
    let duration: TimeInterval?
}

struct FRAnalyticsData {
    let totalSessions: Int
    let totalReviewed: Int
    let totalCorrect: Int
    let averageAccuracy: Double
}

struct FRSessionDetail {
    let sessionId: Int64
    let startedAt: Date
    let endedAt: Date?
    let duration: TimeInterval?
    let cardsReviewed: Int
    let correct: Int
    let incorrect: Int
    let avgDifficulty: Double
    let scheduledTomorrow: Int
}
