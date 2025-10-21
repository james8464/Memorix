//
//  MemoryLadderModels.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import Foundation
import SwiftUI

// MARK: - Memory Ladder Game Models

/// Represents a level on the memory ladder
struct LadderLevel: Identifiable {
    let id: Int
    let name: String
    let difficulty: Double
    let timeLimit: TimeInterval
    let batchSize: Int
    
    static let levels: [LadderLevel] = [
        LadderLevel(id: 1, name: "Beginner", difficulty: 0.3, timeLimit: 20.0, batchSize: 5),
        LadderLevel(id: 2, name: "Novice", difficulty: 0.4, timeLimit: 17.0, batchSize: 6),
        LadderLevel(id: 3, name: "Apprentice", difficulty: 0.5, timeLimit: 14.0, batchSize: 7),
        LadderLevel(id: 4, name: "Intermediate", difficulty: 0.6, timeLimit: 11.0, batchSize: 8),
        LadderLevel(id: 5, name: "Advanced", difficulty: 0.7, timeLimit: 8.0, batchSize: 9),
        LadderLevel(id: 6, name: "Expert", difficulty: 0.8, timeLimit: 6.5, batchSize: 10),
        LadderLevel(id: 7, name: "Master", difficulty: 0.9, timeLimit: 5.5, batchSize: 12),
        LadderLevel(id: 8, name: "Grandmaster", difficulty: 1.0, timeLimit: 5.0, batchSize: 15)
    ]
}

/// Represents a card in the current batch with timing and scoring info
struct LadderCard {
    let flashcard: Flashcard
    let flashcardId: Int?  // Database ID for the flashcard
    let startTime: Date
    var responseTime: TimeInterval?
    var isCorrect: Bool?
    var sm2Quality: Int?  // SM-2 quality score (0-5)
    var difficulty: Double
    
    init(flashcard: Flashcard, difficulty: Double, flashcardId: Int? = nil) {
        self.flashcard = flashcard
        self.flashcardId = flashcardId
        self.startTime = Date.distantPast // Not used for timing anymore
        self.difficulty = difficulty
    }
}

/// Result of a round evaluation
enum RoundResult {
    case promote    // Move up one level
    case hold       // Stay at current level
    case demote     // Move down one level
}

extension RoundResult {
    /// Converts the enum to a database-compatible string value
    var databaseValue: String {
        switch self {
        case .promote: return "promote"
        case .hold: return "hold"
        case .demote: return "demote"
        }
    }
}

/// Summary of round performance and metrics
struct RoundSummary {
    let accuracy: Double              // Overall accuracy (0.0-1.0)
    let averageResponseTime: Double   // Average response time in seconds
    let stdResponseTime: Double       // Standard deviation of response times
    let compositeScore: Double        // Composite score S
    let result: RoundResult           // Final promotion decision
    let cardsAnswered: Int            // Total cards answered
    let cardsCorrect: Int             // Total cards correct
    let timeBudget: Double            // Time budget for the level
    
    init(accuracy: Double, averageResponseTime: Double, stdResponseTime: Double, 
         compositeScore: Double, result: RoundResult, cardsAnswered: Int, 
         cardsCorrect: Int, timeBudget: Double) {
        self.accuracy = accuracy
        self.averageResponseTime = averageResponseTime
        self.stdResponseTime = stdResponseTime
        self.compositeScore = compositeScore
        self.result = result
        self.cardsAnswered = cardsAnswered
        self.cardsCorrect = cardsCorrect
        self.timeBudget = timeBudget
    }
}

// MARK: - RoundSummary Extensions (Encapsulation - Tell, Don't Ask)

extension RoundSummary {
    /// Determines the round result based on composite score and thresholds
    /// Follows Tell, Don't Ask principle - object handles its own logic
    func determineResult(promotionThreshold: Double = 0.7, demotionThreshold: Double = 0.3) -> RoundResult {
        if compositeScore >= promotionThreshold {
            return .promote
        } else if compositeScore <= demotionThreshold {
            return .demote
        } else {
            return .hold
        }
    }
    
    /// Calculates composite score using weighted factors
    /// Follows Encapsulation - behavior is contained within the object
    func compositeScore(weights: (accuracy: Double, timing: Double, consistency: Double) = (1.0, 0.5, 0.3)) -> Double {
        let timingScore = max(0.0, 1.0 - (averageResponseTime / timeBudget))
        let consistencyScore = max(0.0, 1.0 - (stdResponseTime / averageResponseTime))
        
        return (accuracy * weights.accuracy) + 
               (timingScore * weights.timing) + 
               (consistencyScore * weights.consistency)
    }
    
    /// Returns a human-readable performance description
    func performanceDescription() -> String {
        switch result {
        case .promote:
            return "Excellent performance! You've been promoted to the next level."
        case .demote:
            return "Keep practicing! You've been moved to an easier level."
        case .hold:
            return "Good work! You'll continue at the same level."
        }
    }
    
    /// Calculates efficiency score (accuracy vs time used)
    func efficiencyScore() -> Double {
        let timeUsed = averageResponseTime / timeBudget
        return accuracy * (1.0 - timeUsed)
    }
}

// MARK: - LadderCard Extensions (DRY Principle)

extension LadderCard {
    /// Maps SM2 quality score to Evaluation for scheduler updates
    /// Follows DRY principle - centralized evaluation mapping
    static func evaluationFromQuality(_ quality: Int) -> Evaluation {
        switch quality {
        case 5: return Evaluation(score: .perfect)
        case 4: return Evaluation(score: .good)
        case 3: return Evaluation(score: .hard)
        case 2: return Evaluation(score: .nearMiss)
        default: return Evaluation(score: .blackout)
        }
    }
}

// MARK: - Database Models

/// Represents a complete Memory Ladder session
struct LadderSession: Codable {
    let id: Int?                    // session_id
    let userId: Int                 // user_id
    let setId: Int                  // set_id
    let startTime: Date             // started_at
    let endTime: Date?              // ended_at
    let totalRounds: Int            // total_rounds
    let highestLevel: Int          // highest_level_reached
    let totalScore: Double          // total_score
    
    init(userId: Int, setId: Int, startTime: Date = Date()) {
        self.id = nil
        self.userId = userId
        self.setId = setId
        self.startTime = startTime
        self.endTime = nil
        self.totalRounds = 0
        self.highestLevel = 1
        self.totalScore = 0.0
    }
}

/// Represents a single round within a session
struct LadderRound: Codable {
    let id: Int?                    // round_id
    let sessionId: Int?             // session_id
    let level: Int                  // level
    let startTime: Date             // started_at
    let endTime: Date?              // ended_at
    let accuracy: Double            // accuracy (0.0-1.0)
    let averageResponseTime: Double // avg_response_time_seconds
    let cardsAnswered: Int          // cards_answered
    let cardsCorrect: Int           // cards_correct
    let result: String              // result (promote/hold/demote)
    
    init(sessionId: Int?, level: Int, startTime: Date = Date()) {
        self.id = nil
        self.sessionId = sessionId
        self.level = level
        self.startTime = startTime
        self.endTime = nil
        self.accuracy = 0.0
        self.averageResponseTime = 0.0
        self.cardsAnswered = 0
        self.cardsCorrect = 0
        self.result = "hold"
    }
}

/// Represents a single card within a round
/// Note: This model reflects the actual database schema for ladder_round_items table
struct LadderRoundItem: Codable {
    let id: Int?                    // item_id
    let roundId: Int?               // round_id
    let flashcardId: Int?           // flashcard_id
    let responseTime: Double        // response_time_seconds
    let isCorrect: Bool             // is_correct
    let difficulty: Double          // difficulty
    let sm2Quality: Int             // sm2_quality_q
    let submittedAt: Date           // submitted_at
    
    // Non-persisted fields (not stored in database)
    let term: String?               // term (from flashcard, not persisted)
    let definition: String?         // definition (from flashcard, not persisted)
    
    init(roundId: Int?, flashcardId: Int?, responseTime: Double, isCorrect: Bool, 
         difficulty: Double, sm2Quality: Int, submittedAt: Date = Date(),
         term: String? = nil, definition: String? = nil) {
        self.id = nil
        self.roundId = roundId
        self.flashcardId = flashcardId
        self.responseTime = responseTime
        self.isCorrect = isCorrect
        self.difficulty = difficulty
        self.sm2Quality = sm2Quality
        self.submittedAt = submittedAt
        self.term = term
        self.definition = definition
    }
}

/// Debug snapshot for serializing rounds or sessions to JSON
struct DebugSnapshot: Codable {
    let timestamp: Date
    let type: String                // "session" or "round"
    let data: [String: AnyCodable]  // Flexible data container
    
    init(type: String, data: [String: Any]) {
        self.timestamp = Date()
        self.type = type
        self.data = data.mapValues { AnyCodable($0) }
    }
}

/// Helper for encoding Any values in JSON
struct AnyCodable: Codable {
    let value: Any
    
    init(_ value: Any) {
        self.value = value
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let string = try? container.decode(String.self) {
            value = string
        } else if let int = try? container.decode(Int.self) {
            value = int
        } else if let double = try? container.decode(Double.self) {
            value = double
        } else if let bool = try? container.decode(Bool.self) {
            value = bool
        } else {
            throw DecodingError.typeMismatch(AnyCodable.self, DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported type"))
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        if let string = value as? String {
            try container.encode(string)
        } else if let int = value as? Int {
            try container.encode(int)
        } else if let double = value as? Double {
            try container.encode(double)
        } else if let bool = value as? Bool {
            try container.encode(bool)
        } else {
            throw EncodingError.invalidValue(value, EncodingError.Context(codingPath: encoder.codingPath, debugDescription: "Unsupported type"))
        }
    }
}

#if DEBUG_MEMORY_LADDER
/// Developer overlay data for algorithm verification
struct DeveloperOverlayData: Codable {
    let roundNumber: Int
    let level: Int
    let userTheta: Double
    let targetProbability: Double
    let scoringWeights: ScoringWeights
    let promotionWeights: PromotionWeights
    let selectedCards: [CardDebugInfo]
    let roundMetrics: RoundMetrics?
    let timestamp: String
    
    struct ScoringWeights: Codable {
        let urgency: Double
        let gap: Double
        let stability: Double
        let novelty: Double
    }
    
    struct PromotionWeights: Codable {
        let accuracy: Double
        let timing: Double
        let consistency: Double
    }
    
    struct CardDebugInfo: Codable {
        let term: String
        let definition: String
        let predictedP: Double
        let urgency: Double
        let gap: Double
        let stability: Double
        let novelty: Double
        let totalScore: Double
        let orderInRound: Int
        let difficulty: Double
    }
    
    struct RoundMetrics: Codable {
        let accuracy: Double
        let averageResponseTime: Double
        let stdResponseTime: Double
        let compositeScore: Double
        let result: String
        let cardsAnswered: Int
        let cardsCorrect: Int
        let timeBudget: Double
        let promotionThreshold: Double
        let demotionThreshold: Double
    }
}
#endif
