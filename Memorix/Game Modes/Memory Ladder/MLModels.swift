// humanised

import Foundation
import SwiftUI

struct LadderLevel: Identifiable
{
    let id: Int
    let name: String
    let difficulty: Double
    let timeLimit: TimeInterval
    let batchSize: Int
    
    static let levels: [LadderLevel] =
        [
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

struct LadderCard
{
    let flashcard: Flashcard
    let flashcardId: Int?
    let startTime: Date
    var responseTime: TimeInterval?
    var isCorrect: Bool?
    var sm2Quality: Int?
    var difficulty: Double
    
    init(flashcard: Flashcard, difficulty: Double, flashcardId: Int? = nil)
    {
        self.flashcard = flashcard
        self.flashcardId = flashcardId
        self.startTime = Date.distantPast // not used for timing anymore
        self.difficulty = difficulty
    }
}

// result of a round evaluation
enum RoundResult
{
    case promote    // move up one level
    case hold       // stay at current level
    case demote     // move down one level
}

extension RoundResult
{
    // convert the enum to a database-compatible string value
    var databaseValue: String
    {
        switch self
        {
        case .promote:
            return "promote"
        case .hold:
            return "hold"
        case .demote:
            return "demote"
        }
    }
}

// summary of round performance and metrics
struct RoundSummary
{
    let accuracy: Double              // overall accuracy (0.0-1.0)
    let averageResponseTime: Double   // average response time in seconds
    let stdResponseTime: Double       // standard deviation of response times
    let compositeScore: Double        // composite score S
    let result: RoundResult           // final promotion decision
    let cardsAnswered: Int            // total cards answered
    let cardsCorrect: Int             // total cards correct
    let timeBudget: Double            // time budget for the level
    
    init(accuracy: Double, averageResponseTime: Double, stdResponseTime: Double,
         compositeScore: Double, result: RoundResult, cardsAnswered: Int,
         cardsCorrect: Int, timeBudget: Double)
    {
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

extension RoundSummary
{
    // determine the round result based on composite score and thresholds
    // follows Tell, Don't Ask principle - object handles its own logic
    func determineResult(promotionThreshold: Double = 0.7, demotionThreshold: Double = 0.3) -> RoundResult
    {
        if compositeScore >= promotionThreshold
        {
            return .promote
        }
        else if compositeScore <= demotionThreshold
        {
            return .demote
        }
        else
        {
            return .hold
        }
    }
    
    // calculate composite score using weighted factors
    // follows Encapsulation - behavior is contained within the object
    func compositeScore(weights: (accuracy: Double, timing: Double, consistency: Double) = (1.0, 0.5, 0.3)) -> Double
    {
        let _timingScore = max(0.0, 1.0 - (averageResponseTime / timeBudget))
        let _consistencyScore = max(0.0, 1.0 - (stdResponseTime / averageResponseTime))
        
        return (accuracy * weights.accuracy) +
               (_timingScore * weights.timing) +
               (_consistencyScore * weights.consistency)
    }
    
    // return a human-readable performance description
    func performanceDescription() -> String
    {
        switch result
        {
        case .promote:
            return "Excellent performance! You've been promoted to the next level."
        case .demote:
            return "Keep practicing! You've been moved to an easier level."
        case .hold:
            return "Good work! You'll continue at the same level."
        }
    }
    
    // calculate efficiency score (accuracy vs time used)
    func efficiencyScore() -> Double
    {
        let _timeUsed = averageResponseTime / timeBudget
        return accuracy * (1.0 - _timeUsed)
    }
}

// MARK: - LadderCard Extensions (DRY Principle)

extension LadderCard
{
    // map SM2 quality score to Evaluation for scheduler updates
    // follows DRY principle - centralised evaluation mapping
    static func evaluationFromQuality(_ quality: Int) -> Evaluation
    {
        switch quality
        {
        case 5:
            return Evaluation(score: .perfect)
        case 4:
            return Evaluation(score: .good)
        case 3:
            return Evaluation(score: .hard)
        case 2:
            return Evaluation(score: .nearMiss)
        default:
            return Evaluation(score: .blackout)
        }
    }
}

// MARK: - Database Models

// represent a complete Memory Ladder session
struct LadderSession: Codable
{
    let id: Int?                    // session_id
    let userId: Int                 // user_id
    let setId: Int                  // set_id
    let startTime: Date             // started_at
    let endTime: Date?              // ended_at
    let totalRounds: Int            // total_rounds
    let highestLevel: Int          // highest_level_reached
    let totalScore: Double          // total_score
    
    init(userId: Int, setId: Int, startTime: Date = Date())
    {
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

// represent a single round within a session
struct LadderRound: Codable
{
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
    
    init(sessionId: Int?, level: Int, startTime: Date = Date())
    {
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

// represent a single card within a round
// note: this model reflects the actual database schema for ladder_round_items table
struct LadderRoundItem: Codable
{
    let id: Int?                    // item_id
    let roundId: Int?               // round_id
    let flashcardId: Int?           // flashcard_id
    let responseTime: Double        // response_time_seconds
    let isCorrect: Bool             // is_correct
    let difficulty: Double          // difficulty
    let sm2Quality: Int             // sm2_quality_q
    let submittedAt: Date           // submitted_at
    
    // non-persisted fields (not stored in database)
    let term: String?               // term (from flashcard, not persisted)
    let definition: String?         // definition (from flashcard, not persisted)
    
    init(roundId: Int?, flashcardId: Int?, responseTime: Double, isCorrect: Bool,
         difficulty: Double, sm2Quality: Int, submittedAt: Date = Date(),
         term: String? = nil, definition: String? = nil)
    {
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

// debug snapshot for serialising rounds or sessions to JSON
struct DebugSnapshot: Codable
{
    let timestamp: Date
    let type: String                // "session" or "round"
    let data: [String: AnyCodable]  // flexible data container
    
    init(type: String, data: [String: Any])
    {
        self.timestamp = Date()
        self.type = type
        self.data = data.mapValues
        {
            AnyCodable($0)
        }
    }
}

// helper for encoding Any values in JSON
struct AnyCodable: Codable
{
    let value: Any
    
    init(_ value: Any)
    {
        self.value = value
    }
    
    init(from decoder: Decoder) throws
    {
        let _container = try decoder.singleValueContainer()
        var _string: String? = nil
        do
        {
            _string = try _container.decode(String.self)
        }
        catch
        {
            // if string decode fails, try int
        }
        if let _string = _string
        {
            value = _string
        }
        else
        {
            var _int: Int? = nil
            do
            {
                _int = try _container.decode(Int.self)
            }
            catch
            {
            }
            if let _int = _int
            {
                value = _int
            }
            else
            {
                var _double: Double? = nil
                do
                {
                    _double = try _container.decode(Double.self)
                }
                catch
                {
                    // if double decode fails, try bool
                }
                if let _double = _double
                {
                    value = _double
                }
                else
                {
                    var _bool: Bool? = nil
                    do
                    {
                        _bool = try _container.decode(Bool.self)
                    }
                    catch
                    {
                        // if bool decode fails, just continue
                    }
                    if let _bool = _bool
                    {
                        value = _bool
                    }
                    else
                    {
                        throw DecodingError.typeMismatch(AnyCodable.self, DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported type"))
                    }
                }
            }
        }
    }
    
    func encode(to encoder: Encoder) throws
    {
        var _container = encoder.singleValueContainer()
        if let _string = value as? String
        {
            try _container.encode(_string)
        }
        else if let _int = value as? Int
        {
            try _container.encode(_int)
        }
        else if let _double = value as? Double
        {
            try _container.encode(_double)
        }
        else if let _bool = value as? Bool
        {
            try _container.encode(_bool)
        }
        else
        {
            throw EncodingError.invalidValue(value, EncodingError.Context(codingPath: encoder.codingPath, debugDescription: "Unsupported type"))
        }
    }
}

