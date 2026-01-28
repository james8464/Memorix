
import Foundation

public enum Score: Int, Comparable, Equatable
{
    case perfect = 5
    case good = 4
    case hard = 3
    case nearMiss = 2
    case blackout = 1

    public func wasRecalled() -> Bool
    {
        switch self
        {
        case .perfect, .good, .hard:
            return true

        default:
            return false
        }
    }

    public static func < (lhs: Score, rhs: Score) -> Bool
    {
        return lhs.rawValue < rhs.rawValue
    }
}

public struct Evaluation
{
    public let score: Score
    public let lateness: Double

    public init(score: Score, lateness: Double = 0)
    {
        self.score = score
        self.lateness = lateness
    }

    public var scoreValue: Double
    {
        return Double(score.rawValue)
    }
}

public struct EaseFactors
{
    public static let veryDifficult: Double = 1.3
    public static let veryEasy: Double = 2.5
    public static let `default`: Double = veryEasy
}

public struct Review
{
    public let intervalDays: Double
    public let correctStreak: Int
    public let easeFactor: Double

    public init(
        intervalDays: Double,
        correctStreak: Int,
        easeFactor: Double
    )
    {
        self.intervalDays = intervalDays
        self.correctStreak = correctStreak
        self.easeFactor = easeFactor
    }

    public init()
    {
        self.init(
            intervalDays: 0.0,
            correctStreak: 0,
            easeFactor: EaseFactors.default
        )
    }

    public var isLearning: Bool
    {
        return correctStreak <= 2
    }

    public var isReviewing: Bool
    {
        return !isLearning
    }
}

public protocol SpacedRepetitionAlgorithm
{
    func nextReview(
        lastReview: Review,
        currentEvaluation: Evaluation
    ) -> Review

    func nextEaseFactor(
        lastReview: Review,
        currentEvaluation: Evaluation
    ) -> Double

    func nextInterval(
        lastReview: Review,
        currentEvaluation: Evaluation,
        easeFactor: Double
    ) -> Double

    func nextStreak(
        lastReview: Review,
        currentEvaluation: Evaluation
    ) -> Int
}

public extension SpacedRepetitionAlgorithm
{
    func nextReview(
        lastReview: Review = Review(),
        currentEvaluation: Evaluation
    ) -> Review
    {
        let _ef = nextEaseFactor(
            lastReview: lastReview,
            currentEvaluation: currentEvaluation
        )
        let _interval = nextInterval(
            lastReview: lastReview,
            currentEvaluation: currentEvaluation,
            easeFactor: _ef
        )
        let _streak = nextStreak(
            lastReview: lastReview,
            currentEvaluation: currentEvaluation
        )
        return Review(
            intervalDays: _interval,
            correctStreak: _streak,
            easeFactor: _ef
        )
    }

    func nextStreak(
        lastReview: Review = Review(),
        currentEvaluation: Evaluation
    ) -> Int
    {
        if currentEvaluation.score.wasRecalled()
        {
            return lastReview.correctStreak + 1
        }
        else
        {
            return 0
        }
    }
}

public final class SM2: SpacedRepetitionAlgorithm
{
    public init() {}

    public func nextEaseFactor(
        lastReview: Review = Review(),
        currentEvaluation: Evaluation
    ) -> Double
    {
        let _q = currentEvaluation.scoreValue
        let _fiveMinusQ = 5.0 - _q
        let _innerPart = 0.08 + (_fiveMinusQ * 0.02)
        let _delta = 0.1 - (_fiveMinusQ * _innerPart)
        let _updated = lastReview.easeFactor + _delta
        let _clamped = max(EaseFactors.veryDifficult, _updated)
        return _clamped
    }

    public func nextInterval(
        lastReview: Review = Review(),
        currentEvaluation: Evaluation,
        easeFactor: Double
    ) -> Double
    {
        if !currentEvaluation.score.wasRecalled()
        {
            return 1
        }

        // use a base interval from the current streak
        var _interval: Double = 1.0

        switch lastReview.correctStreak
        {
        case 0:
            _interval = 1

        case 1:
            _interval = 6

        default:
            let _base = max(1.0, lastReview.intervalDays)
            let _multiplied = _base * easeFactor
            _interval = ceil(_multiplied)
        }

        // reduce the interval when the review was late
        let _lateness = max(0.0, currentEvaluation.lateness)
        if _lateness <= 0
        {
            return _interval
        }

        let _maxPenalty = _interval * 0.5
        let _penalty = min(_maxPenalty, _lateness)
        let _adjusted = max(1.0, _interval - _penalty)
        return ceil(_adjusted)
    }
}
