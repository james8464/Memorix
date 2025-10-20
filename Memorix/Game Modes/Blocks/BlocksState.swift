import Foundation
import SwiftUI
import SwiftUI

// MARK: - Game State

// Game state manager
class GameStateManager: ObservableObject 
{
    static let shared = GameStateManager()
    
    private init() {}
    
    @Published private var score: Int = 0
    private var linesCleared: Int = 0
    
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
        score += points
    }
    
    // Add points for placing a piece (1 point per square)
    func placePiece(_ block: BlockShape) 
    {
        let points = block.cells.count
        addScore(points)
    }
    
    // Add points for clearing lines (10 points per line)
    func clearLines(_ count: Int) 
    {
        linesCleared += count
        let points = count * 10
        addScore(points)
    }
    
    func reset() 
    {
        score = 0
        linesCleared = 0
    }
}

// A struct to hold blocks game summary information
struct BlocksSummary
{
    let totalBlocksPlaced: Int
    let totalLinesCleared: Int
    let finalScore: Int
    let sessionsCountBlocks: Int
    let avgTimeTakenBlocks: Double
}


