import Foundation
import SwiftUI

// MARK: - Game State

// Game state manager
class GameStateManager: ObservableObject 
{
    static let shared = GameStateManager()
    
    private init() {}
    
    @Published private var score: Int = 0
    private var linesCleared: Int = 0
    
    func getScore() -> Int { 
        score 
    }
    
    func getLinesCleared() -> Int { 
        linesCleared 
    }
    
    func addScore(_ points: Int) {
        score += points
    }
    
    // Add points for placing a piece (1 point per square)
    func placePiece(_ block: BlockShape) {
        addScore(block.cells.count)
    }
    
    // Add points for clearing lines (10 points per line)
    func clearLines(_ count: Int) {
        linesCleared += count
        addScore(count * 10)
    }
    
    func reset() {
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


