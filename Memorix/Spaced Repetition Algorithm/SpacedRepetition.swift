import Foundation

// MARK: - Core Types

/// A 5‑point scoring scale describing how well an item was recalled.
public enum Score: Int, Comparable, Equatable {
    case perfect = 5      // recalled easily
    case good = 4         // recalled as expected
    case hard = 3         // recalled, but difficult
    case nearMiss = 2     // not recalled, felt familiar
    case blackout = 1     // not recalled at all

    public func wasRecalled() -> Bool {
        switch self {
        case .perfect, .good, .hard: return true
        default: return false
        }
    }

    public static func < (lhs: Score, rhs: Score) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// Captures the outcome of a review and optional lateness (in days).
public struct Evaluation {
    public let score: Score
    public let lateness: Double

    public init(score: Score, lateness: Double = 0) {
        self.score = score
        self.lateness = lateness
    }

    /// Convenience numeric access for algorithms that use a numeric quality.
    public var scoreValue: Double { Double(score.rawValue) }
}

/// Ease factor presets used by spaced repetition algorithms.
public struct EaseFactors {
    public static let veryDifficult: Double = 1.3
    public static let veryEasy: Double = 2.5
    /// Default ease factor applied to new items.
    public static let `default`: Double = veryEasy
}

/// Describes the scheduling state for a single learning item.
public struct Review {
    /// Interval in days until next review (can be fractional for sub‑day intervals)
    public let intervalDays: Double
    /// Number of successful recalls in a row
    public let numberOfCorrectReviewsInARow: Int
    /// Ease factor describing difficulty (typically 1.3–2.5)
    public let easeFactor: Double

    public init(intervalDays: Double, numberOfCorrectReviewsInARow: Int, easeFactor: Double) {
        self.intervalDays = intervalDays
        self.numberOfCorrectReviewsInARow = numberOfCorrectReviewsInARow
        self.easeFactor = easeFactor
    }

    public init() {
        self.init(intervalDays: 0.0, numberOfCorrectReviewsInARow: 0, easeFactor: EaseFactors.default)
    }

    /// True if item is in the initial learning phase (< 3 consecutive correct recalls)
    public var isInLearningPhase: Bool { numberOfCorrectReviewsInARow <= 2 }
    /// True if item is in long‑term reviewing phase
    public var isInReviewingPhase: Bool { !isInLearningPhase }
}

// MARK: - Algorithm Protocol

/// A protocol for spaced repetition scheduling algorithms.
public protocol SpacedRepetitionAlgorithm {
    func nextReview(lastReview: Review, currentEvaluation: Evaluation) -> Review
    func nextEaseFactor(lastReview: Review, currentEvaluation: Evaluation) -> Double
    func nextInterval(lastReview: Review, currentEvaluation: Evaluation, easeFactor: Double) -> Double
    func nextNumberOfCorrectReviewsInARow(lastReview: Review, currentEvaluation: Evaluation) -> Int
}

public extension SpacedRepetitionAlgorithm {
    func nextReview(lastReview: Review = Review(), currentEvaluation: Evaluation) -> Review {
        let ef = nextEaseFactor(lastReview: lastReview, currentEvaluation: currentEvaluation)
        let interval = nextInterval(lastReview: lastReview, currentEvaluation: currentEvaluation, easeFactor: ef)
        let streak = nextNumberOfCorrectReviewsInARow(lastReview: lastReview, currentEvaluation: currentEvaluation)
        return Review(intervalDays: interval, numberOfCorrectReviewsInARow: streak, easeFactor: ef)
    }

    func nextNumberOfCorrectReviewsInARow(lastReview: Review = Review(), currentEvaluation: Evaluation) -> Int {
        currentEvaluation.score.wasRecalled() ? (lastReview.numberOfCorrectReviewsInARow + 1) : 0
    }
}

// MARK: - SM‑2 Implementation

/// A straightforward SM‑2 implementation adapted for this project.
public final class SM2: SpacedRepetitionAlgorithm {
    public init() {}

    public func nextEaseFactor(lastReview: Review = Review(), currentEvaluation: Evaluation) -> Double {
        // EF' = EF + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02))
        let q = currentEvaluation.scoreValue
        let delta = 0.1 - (5.0 - q) * (0.08 + (5.0 - q) * 0.02)
        let updated = lastReview.easeFactor + delta
        let clamped = max(EaseFactors.veryDifficult, updated)
        #if DEBUG
        let oldEF = String(format: "%.3f", lastReview.easeFactor)
        let newEF = String(format: "%.3f", clamped)
        print("[SM2] Ease factor updated: \(oldEF) → \(newEF) (q=\(Int(q)))")
        #endif
        return clamped
    }

    public func nextInterval(lastReview: Review = Review(), currentEvaluation: Evaluation, easeFactor: Double) -> Double {
        guard currentEvaluation.score.wasRecalled() else { return 1 }
        switch lastReview.numberOfCorrectReviewsInARow {
        case 0: return 1
        case 1: return 6
        default:
            let base = max(1.0, lastReview.intervalDays)
            let next = ceil(base * easeFactor)
            #if DEBUG
            print("[SM2] Interval updated: base=\(base) × EF=\(String(format: "%.3f", easeFactor)) → \(Int(next)) day(s)")
            #endif
            return next
        }
    }
}
