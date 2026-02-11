import Foundation
import SQLite

// summary Computation Logic

// select score for card
func selectScoreForCard(score: Score, at index: Int, selections: inout [Score?], cardCount: Int) //OBJECTIVE GM-1.3
{
    if selections.count != cardCount
    {
        selections = Array(repeating: nil, count: cardCount)
    }
    selections[index] = score
}


// session Summary Logic

// calculate session summary
func calculateSessionSummary(scores: [Score]) -> (totalReviewed: Int, percentCorrect: Double, averageDifficulty: Double, scheduledTomorrow: Int) //OBJECTIVE GM-1.5
{
    let _totalReviewed = scores.count
    var _correctCount = 0
    for _score in scores
    {
        if _score == .good || _score == .perfect || _score == .hard
        {
            _correctCount += 1
        }
    }
    let _percentCorrect: Double
    if _totalReviewed > 0
    {
        _percentCorrect = Double(_correctCount) / Double(_totalReviewed)
    }
    else
    {
        _percentCorrect = 0.0
    }

    // calculate average difficulty
    let _averageDiff: Double
    if _totalReviewed > 0
    {
        var _diffSum = 0.0
        for _score in scores
        {
            switch _score
            {
            case .perfect:
                _diffSum += 5.0
            case .good:
                _diffSum += 4.0
            case .hard:
                _diffSum += 3.0
            case .blackout:
                _diffSum += 1.0
            case .nearMiss:
                _diffSum += 2.0
            }
        }
        _averageDiff = _diffSum / Double(_totalReviewed)
    }
    else
    {
        _averageDiff = 0.0
    }


    // count scheduled for tomorrow
    let _tomorrowCount = _totalReviewed

    return (totalReviewed: _totalReviewed, percentCorrect: _percentCorrect, averageDifficulty: _averageDiff, scheduledTomorrow: _tomorrowCount)
}
