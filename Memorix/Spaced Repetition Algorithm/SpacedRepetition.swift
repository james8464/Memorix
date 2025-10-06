import Foundation

// core types used for spaced repetition scheduling
public enum Score: Int, Comparable, Equatable
{
    case perfect = 5      // recalled easily
    case good = 4         // recalled as expected
    case hard = 3         // recalled, but difficult
    case nearMiss = 2     // not recalled, felt familiar
    case blackout = 1     // not recalled at all

    // returns true if the item was recalled to any acceptable degree
    public func wasRecalled() -> Bool
    {
        switch self
        {
        case .perfect, .good, .hard: return true
        default: return false
        }
    }

    // defines ordering based on raw value for convenience
    public static func < (lhs: Score, rhs: Score) -> Bool
    {
        lhs.rawValue < rhs.rawValue
    }
}

// captures the outcome of a review and optional lateness in days
public struct Evaluation
{
    public let score: Score
    public let lateness: Double

    public init(score: Score, lateness: Double = 0)
    {
        self.score = score
        self.lateness = lateness
    }

    // convenience numeric access for algorithms that use a numeric quality
    public var scoreValue: Double { Double(score.rawValue) }
}

// ease factor presets used by spaced repetition algorithms
public struct EaseFactors
{
    public static let veryDifficult: Double = 1.3
    public static let veryEasy: Double = 2.5
    // default ease factor applied to new items
    public static let `default`: Double = veryEasy
}

// describes the scheduling state for a single learning item
public struct Review
{
    // interval in days until next review (can be fractional for sub‑day intervals)
    public let intervalDays: Double
    // number of successful recalls in a row
    public let numberOfCorrectReviewsInARow: Int
    // ease factor describing difficulty (typically 1.3–2.5)
    public let easeFactor: Double

    public init(
        intervalDays: Double,
        numberOfCorrectReviewsInARow: Int,
        easeFactor: Double
    )
    {
        self.intervalDays = intervalDays
        self.numberOfCorrectReviewsInARow = numberOfCorrectReviewsInARow
        self.easeFactor = easeFactor
    }

    public init()
    {
        self.init(
            intervalDays: 0.0,
            numberOfCorrectReviewsInARow: 0,
            easeFactor: EaseFactors.default
        )
    }

    // true if item is in the initial learning phase (< 3 consecutive correct recalls)
    public var isInLearningPhase: Bool
    {
        numberOfCorrectReviewsInARow <= 2
    }

    // true if item is in long‑term reviewing phase
    public var isInReviewingPhase: Bool
    {
        !isInLearningPhase
    }
}

// a protocol for spaced repetition scheduling algorithms
public protocol SpacedRepetitionAlgorithm
{
    // computes the next review state
    func nextReview(
        lastReview: Review,
        currentEvaluation: Evaluation
    ) -> Review

    // computes the next ease factor value
    func nextEaseFactor(
        lastReview: Review,
        currentEvaluation: Evaluation
    ) -> Double

    // computes the next interval in days
    func nextInterval(
        lastReview: Review,
        currentEvaluation: Evaluation,
        easeFactor: Double
    ) -> Double

    // computes the next correct review streak value
    func nextNumberOfCorrectReviewsInARow(
        lastReview: Review,
        currentEvaluation: Evaluation
    ) -> Int
}

public extension SpacedRepetitionAlgorithm
{
    // computes the next review state from the last review and current evaluation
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
        let _streak = nextNumberOfCorrectReviewsInARow(
            lastReview: lastReview,
            currentEvaluation: currentEvaluation
        )
        return Review(
            intervalDays: _interval,
            numberOfCorrectReviewsInARow: _streak,
            easeFactor: _ef
        )
    }

    // computes the next number of correct reviews in a row
    func nextNumberOfCorrectReviewsInARow(
        lastReview: Review = Review(),
        currentEvaluation: Evaluation
    ) -> Int
    {
        currentEvaluation.score.wasRecalled()
            ? (lastReview.numberOfCorrectReviewsInARow + 1)
            : 0
    }
}

// a straightforward SM‑2 implementation adapted for this project
public final class SM2: SpacedRepetitionAlgorithm
{
    public init() {}

    // computes the next ease factor using the SM‑2 update rule
    public func nextEaseFactor(
        lastReview: Review = Review(),
        currentEvaluation: Evaluation
    ) -> Double
    {
        // EF' = EF + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02))
        let _q = currentEvaluation.scoreValue
        let _delta = 0.1 - (5.0 - _q) * (0.08 + (5.0 - _q) * 0.02)
        let _updated = lastReview.easeFactor + _delta
        let _clamped = max(EaseFactors.veryDifficult, _updated)
        #if DEBUG
        let _oldEF = String(format: "%.3f", lastReview.easeFactor)
        let _newEF = String(format: "%.3f", _clamped)
        print("[SM2] Ease factor updated: \(_oldEF) → \(_newEF) (q=\(Int(_q)))")
        #endif
        return _clamped
    }

    // computes the next interval in days according to SM‑2
    public func nextInterval(
        lastReview: Review = Review(),
        currentEvaluation: Evaluation,
        easeFactor: Double
    ) -> Double
    {
        guard currentEvaluation.score.wasRecalled() else { return 1 }
        switch lastReview.numberOfCorrectReviewsInARow
        {
        case 0: return 1
        case 1: return 6
        default:
            let _base = max(1.0, lastReview.intervalDays)
            let _next = ceil(_base * easeFactor)
            #if DEBUG
            print(
                "[SM2] Interval updated: base=\(_base) × EF=\(String(format: "%.3f", easeFactor)) → \(Int(_next)) day(s)"
            )
            #endif
            return _next
        }
    }
}
