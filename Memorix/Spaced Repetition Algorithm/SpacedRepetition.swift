import Foundation

//  how well a card was recalled
public enum Score: Int, Comparable, Equatable //OBJECTIVE SS-1.3
{
    case perfect = 5
    case good = 4
    case hard = 3
    case nearMiss = 2
    case blackout = 1


    // checks if the score counts as a recall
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


    // compares scores by their raw values
    public static func < (lhs: Score, rhs: Score) -> Bool
    {
        return lhs.rawValue < rhs.rawValue
    }
}

// combines performance with (optional) lateness
public struct Evaluation
{
    public let score: Score
    public let lateness: Double

    // sets the score and lateness for this evaluation
    public init(score: Score, lateness: Double = 0)
    {
        self.score = score
        self.lateness = lateness
    }

    // exposes the score as a double
    public var scoreValue: Double
    {
        return Double(score.rawValue)
    }
}

// default ease factor values
public struct EaseFactors
{
    public static let veryDifficult: Double = 1.3
    public static let veryEasy: Double = 2.5
    public static let `default`: Double = veryEasy
}


// stores the current review state for a card
public struct Review
{
    public let intervalDays: Double
    public let correctStreak: Int
    public let easeFactor: Double

    // builds a review state from explicit values
    public init(intervalDays: Double, correctStreak: Int, easeFactor: Double)
    {
        self.intervalDays = intervalDays
        self.correctStreak = correctStreak
        self.easeFactor = easeFactor
    }


    // creates a default review state
    public init()
    {
        // constructor
        self.init(intervalDays: 0.0, correctStreak: 0, easeFactor: EaseFactors.default)
    }

    // checks if the card is still learning
    public var isLearning: Bool
    {
        return correctStreak <= 2
    }

    // checks if the card is in review mode
    public var isReviewing: Bool
    {
        return !isLearning
    }
}

// defines the interface for scheduling
public protocol SpacedRepetitionAlgorithm
{
    // returns the next review state
    func nextReview(lastReview: Review, currentEvaluation: Evaluation) -> Review

    // calculates the next ease factor
    func nextEaseFactor(lastReview: Review, currentEvaluation: Evaluation) -> Double

    // calculates the next review interval
    func nextInterval(lastReview: Review, currentEvaluation: Evaluation, easeFactor: Double) -> Double

    // calculates the next correct streak
    func nextStreak(lastReview: Review, currentEvaluation: Evaluation) -> Int
}


// sm2 algorithm implementation
public final class SM2: SpacedRepetitionAlgorithm
{
    // constructor
    public init() {}

    // combines ease factor interval and streak into a review
    public func nextReview(lastReview: Review = Review(), currentEvaluation: Evaluation) -> Review
    {
        let _ef = nextEaseFactor(lastReview: lastReview, currentEvaluation: currentEvaluation)
        let _interval = nextInterval(lastReview: lastReview, currentEvaluation: currentEvaluation, easeFactor: _ef)
        let _streak = nextStreak(lastReview: lastReview, currentEvaluation: currentEvaluation)
        return Review(intervalDays: _interval, correctStreak: _streak, easeFactor: _ef)
    }


    // increments/resets the correct streak
    public func nextStreak(lastReview: Review = Review(), currentEvaluation: Evaluation) -> Int //OBJECTIVE SS-1.2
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

    // updates the ease factor based on the quality score
    public func nextEaseFactor(lastReview: Review = Review(), currentEvaluation: Evaluation) -> Double //OBJECTIVE SS-1.1, SS-1.4
    {
        // convert the score into a usable value
        let _q = currentEvaluation.scoreValue
        // build the sm2 adjustment step by step
        let _fiveMinusQ = 5.0 - _q
        let _innerPart = 0.08 + (_fiveMinusQ * 0.02)
        let _delta = 0.1 - (_fiveMinusQ * _innerPart)
        // apply the delta to the current ease factor
        let _updated = lastReview.easeFactor + _delta
        // clamp to the minimum ease factor
        let _clamped = max(EaseFactors.veryDifficult, _updated)
        return _clamped
    }

    //  the next interval in days
    public func nextInterval(lastReview: Review = Review(), currentEvaluation: Evaluation, easeFactor: Double) -> Double
    {
        // reset interval if the card was not recalled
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
            // grow the interval by ease factor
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

        // apply a penalty based on lateness
        let _maxPenalty = _interval * 0.5
        let _penalty = min(_maxPenalty, _lateness)
        let _adjusted = max(1.0, _interval - _penalty)
        return ceil(_adjusted)
    }
}
