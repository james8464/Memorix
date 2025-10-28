import SwiftUI
import Foundation

// MARK: - Move Evaluation Protocol

/// Protocol for evaluating the quality of a block placement move
protocol MoveEvaluator {
    func evaluate(move: PlacementMove, board: BoardState) -> Double
    var name: String { get }
}

// MARK: - Base Evaluator Class

/// Abstract base class for move evaluators
class BaseEvaluator: MoveEvaluator {
    var name: String {
        return "Base"
    }
    
    func evaluate(move: PlacementMove, board: BoardState) -> Double {
        fatalError("Subclasses must implement evaluate method")
    }
    
    /// Helper method to check if a move is valid
    func isValidMove(_ move: PlacementMove, board: BoardState) -> Bool {
        return board.canPlace(move)
    }
}

// MARK: - Line Clearing Evaluator

/// Evaluates moves based on their potential to clear lines
class LineClearingEvaluator: BaseEvaluator {
    override var name: String {
        return "LineClearing"
    }
    
    override func evaluate(move: PlacementMove, board: BoardState) -> Double {
        guard isValidMove(move, board: board) else { return 0 }
        
        let simulatedBoard = board.simulatePlace(move)
        let linesCleared = simulatedBoard.getLineClearCount()
        
        // Higher score for more lines cleared
        return Double(linesCleared) * 100.0
    }
}

// MARK: - Space Efficiency Evaluator

/// Evaluates moves based on how efficiently they use space
class SpaceEfficiencyEvaluator: BaseEvaluator {
    override var name: String {
        return "SpaceEfficiency"
    }
    
    override func evaluate(move: PlacementMove, board: BoardState) -> Double {
        guard isValidMove(move, board: board) else { return 0 }
        
        let simulatedBoard = board.simulatePlace(move)
        let spaceScore = simulatedBoard.getSpaceEfficiencyScore()
        
        return spaceScore
    }
}

// MARK: - Future Moves Evaluator

/// Evaluates moves based on how many future placement options they preserve
class FutureMovesEvaluator: BaseEvaluator {
    private let availableBlocks: [BlockShape?]
    
    init(availableBlocks: [BlockShape?]) {
        self.availableBlocks = availableBlocks
    }
    
    override var name: String {
        return "FutureMoves"
    }
    
    override func evaluate(move: PlacementMove, board: BoardState) -> Double {
        guard isValidMove(move, board: board) else { return 0 }
        
        let simulatedBoard = board.simulatePlace(move)
        
        // Create remaining blocks (excluding the one being placed)
        var remainingBlocks = availableBlocks
        if move.blockIndex < remainingBlocks.count {
            remainingBlocks[move.blockIndex] = nil
        }
        
        let validPlacements = simulatedBoard.countValidPlacements(for: remainingBlocks)
        
        // Higher score for more future placement options
        return Double(validPlacements) * 10.0
    }
}

// MARK: - Hint Engine

/// Main class that coordinates hint evaluation using multiple evaluators
class HintEngine {
    private let evaluators: [MoveEvaluator]
    private let lineClearingWeight: Double = 0.5
    private let spaceEfficiencyWeight: Double = 0.3
    private let futureMovesWeight: Double = 0.2
    
    init() {
        self.evaluators = [
            LineClearingEvaluator(),
            SpaceEfficiencyEvaluator()
        ]
    }
    
    /// Find the best placement suggestion for available blocks
    func findBestPlacement(board: BoardState, availableBlocks: [BlockShape?]) -> HintSuggestion? {
        var bestMove: PlacementMove?
        var bestScore: Double = -1
        var bestReasoning: String = ""
        
        // Add future moves evaluator with current available blocks
        let futureMovesEvaluator = FutureMovesEvaluator(availableBlocks: availableBlocks)
        let allEvaluators = evaluators + [futureMovesEvaluator]
        
        // Try each available block
        for (blockIndex, block) in availableBlocks.enumerated() {
            guard let block = block else { continue }
            
            // Try each possible position on the board
            for row in 0..<10 {
                for col in 0..<10 {
                    // Try each cell of the block as the anchor point
                    for cell in block.cells {
                        let move = PlacementMove(
                            block: block,
                            blockIndex: blockIndex,
                            targetRow: row,
                            targetCol: col,
                            anchorRow: cell.row,
                            anchorCol: cell.col
                        )
                        
                        if board.canPlace(move) {
                            let score = evaluateMove(move, board: board, evaluators: allEvaluators)
                            
                            if score > bestScore {
                                bestScore = score
                                bestMove = move
                                bestReasoning = generateReasoning(move, score, evaluators: allEvaluators, board: board)
                            }
                        }
                    }
                }
            }
        }
        
        guard let move = bestMove else { return nil }
        
        return HintSuggestion(
            move: move,
            score: bestScore,
            reasoning: bestReasoning
        )
    }
    
    /// Evaluate a move using all evaluators with weighted scoring
    private func evaluateMove(_ move: PlacementMove, board: BoardState, evaluators: [MoveEvaluator]) -> Double {
        var totalScore: Double = 0
        var weightSum: Double = 0
        
        for evaluator in evaluators {
            let rawScore = evaluator.evaluate(move: move, board: board)
            var weight: Double = 1.0
            
            // Apply specific weights based on evaluator type
            if evaluator is LineClearingEvaluator {
                weight = lineClearingWeight
            } else if evaluator is SpaceEfficiencyEvaluator {
                weight = spaceEfficiencyWeight
            } else if evaluator is FutureMovesEvaluator {
                weight = futureMovesWeight
            }
            
            totalScore += rawScore * weight
            weightSum += weight
        }
        
        return weightSum > 0 ? totalScore / weightSum : 0
    }
    
    /// Generate human-readable reasoning for the hint
    private func generateReasoning(_ move: PlacementMove, _ score: Double, evaluators: [MoveEvaluator], board: BoardState) -> String {
        var reasons: [String] = []
        
        for evaluator in evaluators {
            let rawScore = evaluator.evaluate(move: move, board: board)
            
            switch evaluator {
            case is LineClearingEvaluator:
                if rawScore > 0 {
                    let linesCleared = Int(rawScore / 100)
                    reasons.append("Clears \(linesCleared) line\(linesCleared == 1 ? "" : "s")")
                }
            case is SpaceEfficiencyEvaluator:
                if rawScore > 5 {
                    reasons.append("Good space efficiency")
                }
            case is FutureMovesEvaluator:
                if rawScore > 20 {
                    reasons.append("Preserves future options")
                }
            default:
                break
            }
        }
        
        if reasons.isEmpty {
            return "Best available placement"
        }
        
        return reasons.joined(separator: ", ")
    }
}
