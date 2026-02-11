import SwiftUI

// scores a move for hint ranking
protocol EvaluateMove
{
    // returns score for one move on current board
    func evaluate(move: PlacementMove, board: BoardState) -> Double
    var name: String { get }
}

// shared evaluator helpers
class BaseEvaluator: EvaluateMove
{
    // short label for logging and weighting
    var name: String
    {
        return "Base"
    }

    // base method overridden by scoring strategies
    func evaluate(move: PlacementMove, board: BoardState) -> Double
    {
        fatalError("Subclasses must implement evaluate method")
    }

    // checks move is playable on current board
    func isValidMove(_ move: PlacementMove, board: BoardState) -> Bool
    {
        return board.canPlace(move)
    }
}


// prefers moves that clear lines
class LineClearingEvaluator: BaseEvaluator
{
    // label used in debug output
    override var name: String
    {
        return "LineClearing"
    }

    // scores move by expected line clears
    override func evaluate(move: PlacementMove, board: BoardState) -> Double
    {
        // rejects moves that cannot be placed
        if !isValidMove(move, board: board)
        {
            return 0
        }

        // simulates the board after the move
        let _simulatedBoard = board.simulatePlace(move)
        let _linesCleared = _simulatedBoard.getLineClearCount()

        // strong reward for line clears
        let _score = Double(_linesCleared) * 100.0
        return _score
    }
}

// scores a move using space efficiency
class SpaceEfficiencyEvaluator: BaseEvaluator
{
    // label used in debug output
    override var name: String
    {
        return "SpaceEfficiency"
    }

    // scores move by resulting board space quality
    override func evaluate(move: PlacementMove, board: BoardState) -> Double
    {
        // rejects moves that cannot be placed
        if !isValidMove(move, board: board)
        {
            return 0
        }

        // simulates board then scores remaining space
        let _simulatedBoard = board.simulatePlace(move)
        let _spaceScore = _simulatedBoard.getSpaceEfficiencyScore()

        return _spaceScore
    }
}

// scores a move based on future placement options
class FutureMovesEvaluator: BaseEvaluator
{
    private let availableBlocks: [BlockShape?]

    // constructor
    init(availableBlocks: [BlockShape?])
    {
        // keeps original list so it can be copied per test
        self.availableBlocks = availableBlocks
    }

    override var name: String
    {
        // label used in debug output
        return "FutureMoves"
    }

    // scores move by remaining placement options
    override func evaluate(move: PlacementMove, board: BoardState) -> Double
    {
        // rejects moves that cannot be placed
        if !isValidMove(move, board: board)
        {
            return 0
        }

        // simulates the board
        let _simulatedBoard = board.simulatePlace(move)

        // removes the placed block from the list
        var _remainingBlocks = availableBlocks
        if move.blockIndex < _remainingBlocks.count
        {
            _remainingBlocks[move.blockIndex] = nil
        }

        // counts possible next moves after this placement
        let _validPlacements = _simulatedBoard.countValidPlacements(for: _remainingBlocks)

        // higher score means more future options
        let _score = Double(_validPlacements) * 10.0
        return _score
    }
}

// chooses best move using weighted evaluator scores
class HintEngine
{
    private let evaluators: [EvaluateMove]
    private let lineClearingWeight: Double = 0.5
    private let spaceEfficiencyWeight: Double = 0.3
    private let futureMovesWeight: Double = 0.2


    // constructor
    init()
    {
        // base evaluators always used
        evaluators = [LineClearingEvaluator(), SpaceEfficiencyEvaluator()]
    }

    // finds the highest scoring legal placement
    func findBestPlacement(board: BoardState, availableBlocks: [BlockShape?]) -> HintSuggestion? //OBJECTIVE GM-3.7
    {
        // brute force search for best placement

        // tracks the current best candidate
        var _bestMove: PlacementMove?
        var _bestScore: Double = -1

        // adds the future evaluator for this set of blocks
        let _futureMovesEvaluator = FutureMovesEvaluator(availableBlocks: availableBlocks)
        var _allEvaluators = evaluators
        _allEvaluators.append(_futureMovesEvaluator)

        // tries every placement for every block
        for (_blockIndex, _optionalBlock) in availableBlocks.enumerated()
        {
            guard let _block = _optionalBlock
            else
            {
                continue
            }

            // tests each board position for this block
            for _row in 0..<10
            {
                for _col in 0..<10
                {
                    // tries each cell as the anchor
                    for _cell in _block.cells
                    {
                        let _move = PlacementMove(block: _block, blockIndex: _blockIndex, targetRow: _row, targetCol: _col, anchorRow: _cell.row, anchorCol: _cell.col)

                        // skips placements that do not fit the board
                        if !board.canPlace(_move)
                        {
                            continue
                        }


                        // evaluates the move using all scoring rules
                        let _score = evaluateMove(_move, board: board, evaluators: _allEvaluators)

                        // keeps move with the highest score
                        if _score > _bestScore
                        {
                            _bestScore = _score
                            _bestMove = _move
                        }
                    }
                }
            }
        }

        // returns best move and its score
        if let _move = _bestMove
        {
            return HintSuggestion(move: _move, score: _bestScore)
        }
        return nil
    }

    // combines evaluator scores into one final score
    private func evaluateMove(_ move: PlacementMove, board: BoardState, evaluators: [EvaluateMove]) -> Double
    {
        // totals weighted scores of all evaluators
        var _totalScore: Double = 0
        var _weightSum: Double = 0

        for _evaluator in evaluators
        {
            // raw score before weighting
            let _rawScore = _evaluator.evaluate(move: move, board: board)
            var _weight: Double = 1.0

            // sets the weight based on evaluator type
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

        // avoids divide by zero
        if _weightSum == 0
        {
            return 0
        }
        return _totalScore / _weightSum
    }

}
