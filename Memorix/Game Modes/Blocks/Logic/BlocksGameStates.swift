import Foundation
import SwiftUI

// shared blocks run state
final class GameStateManager: ObservableObject //OBJECTIVE GM-3.1
{
    // single shared instance
    static let shared = GameStateManager()

    // constructor
    private init()
    {
    }

    // score and clears for current run
    @Published private var score: Int = 0
    private var linesCleared: Int = 0

    // hint tracking for current run
    @Published private var hintsRemaining: Int = 3
    @Published private var currentHint: HintSuggestion? = nil

    // current score value
    func getScore() -> Int
    {
        return score
    }

    // current cleared line count
    func getLinesCleared() -> Int
    {
        return linesCleared
    }

    // adds points onto the running total
    func addScore(_ points: Int)
    {
        score = score + points
    }


    // scores based on block size
    func placePiece(_ block: BlockShape)
    {
        let _cellCount = block.cells.count
        addScore(_cellCount)
    }

    // adds bonus for cleared lines
    func clearLines(_ count: Int)
    {
        linesCleared = linesCleared + count
        let _pointsPerLine = 10
        let _totalPoints = count * _pointsPerLine
        addScore(_totalPoints)
    }


    // resets everything back to defaults
    func reset()
    {
        score = 0
        linesCleared = 0
        hintsRemaining = 3
        currentHint = nil
    }

    // exposes remaining hints
    func getHintsRemaining() -> Int
    {
        return hintsRemaining
    }

    // consumes one hint if possible
    func useHint()
    {
        if hintsRemaining > 0
        {
            hintsRemaining = hintsRemaining - 1
        }
    }

    // stores current hint suggestion
    func setCurrentHint(_ hint: HintSuggestion?)
    {
        currentHint = hint
    }

    // reads current hint suggestion
    func getCurrentHint() -> HintSuggestion?
    {
        return currentHint
    }

    // removes current hint
    func clearHint()
    {
        currentHint = nil
    }
}

// blocks game summary values
struct BlocksSummary
{
    let totalBlocksPlaced: Int
    let totalLinesCleared: Int
    let finalScore: Int
    let sessionsCountBlocks: Int
    let avgTimeTakenBlocks: Double
}
