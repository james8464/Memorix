// humanised

import SwiftUI
import Foundation

protocol MoveEvaluator
{
    func evaluate(move: PlacementMove, board: BoardState) -> Double
    var name: String { get }
}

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
    
    func isValidMove(_ move: PlacementMove, board: BoardState) -> Bool
    {
        return board.canPlace(move)
    }
}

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
        
        let _simulatedBoard = board.simulatePlace(move)
        let _linesCleared = _simulatedBoard.getLineClearCount()
        
        // higher score for more lines cleared
        let _linesClearedDouble = Double(_linesCleared)
        let _score = _linesClearedDouble * 100.0
        return _score
    }
}

// MARK: - Space Efficiency Evaluator

// evaluates moves based on how efficiently they use space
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
        
        let _simulatedBoard = board.simulatePlace(move)
        let _spaceScore = _simulatedBoard.getSpaceEfficiencyScore()
        
        return _spaceScore
    }
}

// MARK: - Future Moves Evaluator

// evaluates moves based on how many future placement options they preserve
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
        
        let _simulatedBoard = board.simulatePlace(move)
        
        // create remaining blocks (excluding the one being placed)
        var _remainingBlocks = availableBlocks
        if move.blockIndex < _remainingBlocks.count
        {
            _remainingBlocks[move.blockIndex] = nil
        }
        
        let _validPlacements = _simulatedBoard.countValidPlacements(for: _remainingBlocks)
        
        // higher score for more future placement options
        let _validPlacementsDouble = Double(_validPlacements)
        let _score = _validPlacementsDouble * 10.0
        return _score
    }
}

// MARK: - Hint Engine

// main class that coordinates hint evaluation using multiple evaluators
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
    
    // find the best placement suggestion for available blocks
    func findBestPlacement(board: BoardState, availableBlocks: [BlockShape?]) -> HintSuggestion?
    {
        var _bestMove: PlacementMove?
        var _bestScore: Double = -1
        
        // add future moves evaluator with current available blocks
        let _futureMovesEvaluator = FutureMovesEvaluator(availableBlocks: availableBlocks)
        var _allEvaluators: [MoveEvaluator] = []
        for _evaluator in evaluators
        {
            _allEvaluators.append(_evaluator)
        }
        _allEvaluators.append(_futureMovesEvaluator)
        
        // try each available block
        for (_blockIndex, _block) in availableBlocks.enumerated()
        {
            if let _validBlock = _block
            {
                // try each possible position on the board
                for _row in 0..<10
                {
                    for _col in 0..<10
                    {
                        // try each cell of the block as the anchor point
                        for _cell in _validBlock.cells
                        {
                            let _move = PlacementMove(
                                block: _validBlock,
                                blockIndex: _blockIndex,
                                targetRow: _row,
                                targetCol: _col,
                                anchorRow: _cell.row,
                                anchorCol: _cell.col
                            )
                            
                            if board.canPlace(_move)
                            {
                                let _score = evaluateMove(_move, board: board, evaluators: _allEvaluators)
                                
                                if _score > _bestScore
                                {
                                    _bestScore = _score
                                    _bestMove = _move
                                }
                            }
                        }
                    }
                }
            }
        }
        
        if let _move = _bestMove
        {
            return HintSuggestion(
                move: _move,
                score: _bestScore
            )
        }
        else
        {
            return nil
        }
    }
    
    // evaluate a move using all evaluators with weighted scoring
    private func evaluateMove(_ move: PlacementMove, board: BoardState, evaluators: [MoveEvaluator]) -> Double
    {
        var _totalScore: Double = 0
        var _weightSum: Double = 0
        
        for _evaluator in evaluators
        {
            let _rawScore = _evaluator.evaluate(move: move, board: board)
            var _weight: Double = 1.0
            
            // apply specific weights based on evaluator type
            if _evaluator is LineClearingEvaluator
            {
                _weight = lineClearingWeight
            }
            else if _evaluator is SpaceEfficiencyEvaluator
            {
                _weight = spaceEfficiencyWeight
            }
            else if _evaluator is FutureMovesEvaluator
            {
                _weight = futureMovesWeight
            }
            
            let _weightedScore = _rawScore * _weight
            _totalScore += _weightedScore
            _weightSum += _weight
        }
        
        if _weightSum > 0
        {
            return _totalScore / _weightSum
        }
        else
        {
            return 0
        }
    }
    
}
