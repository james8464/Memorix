// humanised

import Foundation
import SwiftUI

class GameStateManager: ObservableObject 
{
    static let shared = GameStateManager()
    
    private init()
    {
    }
    
    @Published private var score: Int = 0
    private var linesCleared: Int = 0
    @Published private var hintsRemaining: Int = 3
    @Published private var currentHint: HintSuggestion? = nil
    
    func getScore() -> Int
    {
        return score
    }
    
    func getLinesCleared() -> Int
    {
        return linesCleared
    }
    
    func addScore(_ points: Int)
    {
        score = score + points
    }
    
    func placePiece(_ block: BlockShape)
    {
        let _cellCount = block.cells.count
        addScore(_cellCount)
    }
    
    func clearLines(_ count: Int)
    {
        linesCleared = linesCleared + count
        let _pointsPerLine = 10
        let _totalPoints = count * _pointsPerLine
        addScore(_totalPoints)
    }
    
    func reset()
    {
        score = 0
        linesCleared = 0
        hintsRemaining = 3
        currentHint = nil
    }
    
    // MARK: - Hint Management
    
    func getHintsRemaining() -> Int
    {
        return hintsRemaining
    }
    
    func useHint()
    {
        if hintsRemaining > 0
        {
            hintsRemaining = hintsRemaining - 1
        }
    }
    
    func setCurrentHint(_ hint: HintSuggestion?)
    {
        currentHint = hint
    }
    
    func getCurrentHint() -> HintSuggestion?
    {
        return currentHint
    }
    
    func clearHint()
    {
        currentHint = nil
    }
}

// a struct to hold blocks game summary information
struct BlocksSummary
{
    let totalBlocksPlaced: Int
    let totalLinesCleared: Int
    let finalScore: Int
    let sessionsCountBlocks: Int
    let avgTimeTakenBlocks: Double
}


