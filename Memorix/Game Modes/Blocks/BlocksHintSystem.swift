import SwiftUI


//common interface for scoring a move
protocol MoveEvaluator
{
    func evaluate(move: PlacementMove, board: BoardState) -> Double
    var name: String { get }
}

//base class for evaluators
class BaseEvaluator: MoveEvaluator
{
    var name: String
    {
        return "Base"
    }
    
    func evaluate(move: PlacementMove, board: BoardState) -> Double
    {
        fatalError("Subclasses must implement evaluate method")
    }
    
    //basic validation used by all evaluators
    func isValidMove(_ move: PlacementMove, board: BoardState) -> Bool
    {
        return board.canPlace(move)
    }
}

//prefers moves that clear lines
class LineClearingEvaluator: BaseEvaluator
{
    override var name: String
    {
        return "LineClearing"
    }
    
    override func evaluate(move: PlacementMove, board: BoardState) -> Double
    {
        if !isValidMove(move, board: board)
        {
            return 0
        }
        
        let simulatedBoard = board.simulatePlace(move)
        let linesCleared = simulatedBoard.getLineClearCount()
        
        // higher score for more lines cleared
        let linesClearedDouble = Double(linesCleared)
        let score = linesClearedDouble * 100.0
        return score
    }
}

//scores a move based on how much space it saves
class SpaceEfficiencyEvaluator: BaseEvaluator
{
    override var name: String
    {
        return "SpaceEfficiency"
    }
    
    override func evaluate(move: PlacementMove, board: BoardState) -> Double
    {
        if !isValidMove(move, board: board)
        {
            return 0
        }
        
        let simulatedBoard = board.simulatePlace(move)
        let spaceScore = simulatedBoard.getSpaceEfficiencyScore()
        
        return spaceScore
    }
}

//scores a move based on how many future moves stay possible
class FutureMovesEvaluator: BaseEvaluator
{
    private let availableBlocks: [BlockShape?]
    
    init(availableBlocks: [BlockShape?])
    {
        self.availableBlocks = availableBlocks
    }
    
    override var name: String
    {
        return "FutureMoves"
    }
    
    override func evaluate(move: PlacementMove, board: BoardState) -> Double
    {
        if !isValidMove(move, board: board)
        {
            return 0
        }
        
        let simulatedBoard = board.simulatePlace(move)
        
        // create remaining blocks (excluding the one being placed)
        var remainingBlocks = availableBlocks
        if move.blockIndex < remainingBlocks.count
        {
            remainingBlocks[move.blockIndex] = nil
        }
        
        let validPlacements = simulatedBoard.countValidPlacements(for: remainingBlocks)
        
        // higher score for more future placement options
        let validPlacementsDouble = Double(validPlacements)
        let score = validPlacementsDouble * 10.0
        return score
    }
}

//picks the best move using a few weighted scores
class HintEngine
{
    private let evaluators: [MoveEvaluator]
    private let lineClearingWeight: Double = 0.5
    private let spaceEfficiencyWeight: Double = 0.3
    private let futureMovesWeight: Double = 0.2
    
    init()
    {
        self.evaluators =
        [
            LineClearingEvaluator(),
            SpaceEfficiencyEvaluator()
        ]
    }
    
    //returns the best placement suggestion for the current board
    func findBestPlacement(board: BoardState, availableBlocks: [BlockShape?]) -> HintSuggestion?
    {
        var bestMove: PlacementMove?
        var bestScore: Double = -1
        
        let futureMovesEvaluator = FutureMovesEvaluator(availableBlocks: availableBlocks)
        var allEvaluators = evaluators
        allEvaluators.append(futureMovesEvaluator)
        
        for (blockIndex, block) in availableBlocks.enumerated()
        {
            if let validBlock = block
            {
                for row in 0..<10
                {
                    for col in 0..<10
                    {
                        for cell in validBlock.cells
                        {
                            let move = PlacementMove(
                                block: validBlock,
                                blockIndex: blockIndex,
                                targetRow: row,
                                targetCol: col,
                                anchorRow: cell.row,
                                anchorCol: cell.col
                            )
                            
                            if board.canPlace(move)
                            {
                                let score = evaluateMove(move, board: board, evaluators: allEvaluators)
                                
                                if score > bestScore
                                {
                                    bestScore = score
                                    bestMove = move
                                }
                            }
                        }
                    }
                }
            }
        }
        
        if let move = bestMove
        {
            return HintSuggestion(
                move: move,
                score: bestScore
            )
        }
        else
        {
            return nil
        }
    }
    
    //combine evaluator scores into one final score
    private func evaluateMove(_ move: PlacementMove, board: BoardState, evaluators: [MoveEvaluator]) -> Double
    {
        var totalScore: Double = 0
        var weightSum: Double = 0
        
        for evaluator in evaluators
        {
            let rawScore = evaluator.evaluate(move: move, board: board)
            var weight: Double = 1.0
            
            if evaluator is LineClearingEvaluator
            {
                weight = lineClearingWeight
            }
            else if evaluator is SpaceEfficiencyEvaluator
            {
                weight = spaceEfficiencyWeight
            }
            else if evaluator is FutureMovesEvaluator
            {
                weight = futureMovesWeight
            }
            
            let weightedScore = rawScore * weight
            totalScore += weightedScore
            weightSum += weight
        }
        
        if weightSum > 0
        {
            return totalScore / weightSum
        }
        else
        {
            return 0
        }
    }
    
}
