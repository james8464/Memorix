import Foundation


struct LadderLevel: Identifiable
{
    let id: Int
    let name: String
    let difficulty: Double
    let timeLimit: TimeInterval
    let batchSize: Int

    static let levels: [LadderLevel] = [LadderLevel(id: 1, name: "Beginner", difficulty: 0.3, timeLimit: 20.0, batchSize: 5), LadderLevel(id: 2, name: "Novice", difficulty: 0.4, timeLimit: 17.0, batchSize: 6), LadderLevel(id: 3, name: "Apprentice", difficulty: 0.5, timeLimit: 14.0, batchSize: 7), LadderLevel(id: 4, name: "Intermediate", difficulty: 0.6, timeLimit: 11.0, batchSize: 8), LadderLevel(id: 5, name: "Advanced", difficulty: 0.7, timeLimit: 8.0, batchSize: 9), LadderLevel(id: 6, name: "Expert", difficulty: 0.8, timeLimit: 6.5, batchSize: 10), LadderLevel(id: 7, name: "Master", difficulty: 0.9, timeLimit: 5.5, batchSize: 12), LadderLevel(id: 8, name: "Grandmaster", difficulty: 1.0, timeLimit: 5.0, batchSize: 15)]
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

    // sets up instance
    init(flashcard: Flashcard, difficulty: Double, flashcardId: Int? = nil)
    {
        self.flashcard = flashcard
        self.flashcardId = flashcardId
        startTime = Date.distantPast
        self.difficulty = difficulty
    }
}

// result for the round
enum RoundResult
{
    case promote
    case hold
    case demote
}

extension RoundResult
{
    // value stored in the database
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


// round summary stats
struct RoundSummary
{
    let accuracy: Double
    let averageResponseTime: Double
    let stdResponseTime: Double
    let compositeScore: Double
    let result: RoundResult
    let cardsAnswered: Int
    let cardsCorrect: Int
    let timeBudget: Double

    // sets up instance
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

extension RoundSummary
{
    // works out promote/hold/demote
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


    // makes a single score from the stats
    func compositeScore(weights: (accuracy: Double, timing: Double, consistency: Double) = (1.0, 0.5, 0.3)) -> Double
    {
        let _timingScore = max(0.0, 1.0 - (averageResponseTime / timeBudget))
        let _consistencyScore = max(0.0, 1.0 - (stdResponseTime / averageResponseTime))

        return (accuracy * weights.accuracy) +
               (_timingScore * weights.timing) +
               (_consistencyScore * weights.consistency)
    }


    // message shown to the user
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


    // accuracy compared to time used
    func efficiencyScore() -> Double
    {
        let _timeUsed = averageResponseTime / timeBudget
        return accuracy * (1.0 - _timeUsed)
    }
}

extension LadderCard
{
    // turns sm2 quality into an evaluation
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

// database models


// one ladder session
struct LadderSession: Codable
{
    let id: Int?
    let userId: Int
    let setId: Int
    let startTime: Date
    let endTime: Date?
    let totalRounds: Int
    let highestLevel: Int
    let totalScore: Double

    // sets up instance
    init(userId: Int, setId: Int, startTime: Date = Date())
    {
        id = nil
        self.userId = userId
        self.setId = setId
        self.startTime = startTime
        endTime = nil
        totalRounds = 0
        highestLevel = 1
        totalScore = 0.0
    }
}


// one round in a session
struct LadderRound: Codable
{
    let id: Int?
    let sessionId: Int?
    let level: Int
    let startTime: Date
    let endTime: Date?
    let accuracy: Double
    let averageResponseTime: Double
    let cardsAnswered: Int
    let cardsCorrect: Int
    let result: String

    // sets up instance
    init(sessionId: Int?, level: Int, startTime: Date = Date())
    {
        id = nil
        self.sessionId = sessionId
        self.level = level
        self.startTime = startTime
        endTime = nil
        accuracy = 0.0
        averageResponseTime = 0.0
        cardsAnswered = 0
        cardsCorrect = 0
        result = "hold"
    }
}

// one answered card in a round
struct LadderRoundItem: Codable
{
    let id: Int?
    let roundId: Int?
    let flashcardId: Int?
    let responseTime: Double
    let isCorrect: Bool
    let difficulty: Double
    let sm2Quality: Int
    let submittedAt: Date

    // not saved in the database
    let term: String?
    let definition: String?

    // sets up instance
    init(roundId: Int?, flashcardId: Int?, responseTime: Double, isCorrect: Bool,
         difficulty: Double, sm2Quality: Int, submittedAt: Date = Date(),
         term: String? = nil, definition: String? = nil)
    {
        id = nil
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

// debug snapshot saved as json
struct DebugSnapshot: Codable
{
    let timestamp: Date
    let type: String
    let data: [String: AnyCodable]

    // sets up instance
    init(type: String, data: [String: Any])
    {
        timestamp = Date()
        self.type = type
        self.data = data.mapValues
        {
            AnyCodable($0)
        }
    }
}

// helper to encode any values
struct AnyCodable: Codable
{
    let value: Any

    // sets up instance
    init(_ value: Any)
    {
        self.value = value
    }

    // sets up instance
    init(from decoder: Decoder) throws
    {
        let _container = try decoder.singleValueContainer()
        var _string: String? = nil
        do {
            _string = try _container.decode(String.self)
        }
        catch {
            // if string decode fails, try int
        }
        if let _string = _string
        {
            value = _string
        }
        else
        {
            var _int: Int? = nil
            do {
                _int = try _container.decode(Int.self)
            }
            catch {
                _ = error
            }
            if let _int = _int
            {
                value = _int
            }
            else
            {
                var _double: Double? = nil
                do {
                    _double = try _container.decode(Double.self)
                }
                catch {
                    // if double decode fails, try bool
                }
                if let _double = _double
                {
                    value = _double
                }
                else
                {
                    var _bool: Bool? = nil
                    do {
                        _bool = try _container.decode(Bool.self)
                    }
                    catch {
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

    // handles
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


// overall ladder stats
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

// session summary for stats
struct MLSessionSummary
{
    let sessionId: Int64
    let totalRounds: Int
    let highestLevel: Int
    let totalScore: Double
    let sessionDate: Date
    let duration: TimeInterval?
}


// full session detail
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

// round summary for stats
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
