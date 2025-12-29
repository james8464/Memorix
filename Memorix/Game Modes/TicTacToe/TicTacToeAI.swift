// humanised

import Foundation

// minimax with alpha-beta pruning and adaptive difficulty
class TTTAIEngine
{
    private var _transpositionCache: [String: TranspositionEntry] = [:]
    
    private(set) var lastPrunedCount: Int = 0
    private(set) var lastCacheHits: Int = 0
    private var _nodesEvaluated: Int = 0
    
    private var _maxDepth: Int = 0
    
    func getBestMove(
        board: [[TicTacToeCellState]],
        depth: Int,
        tau: Double,
        player: TicTacToePlayer = .o
    ) -> TicTacToePosition
    {
        lastPrunedCount = 0
        lastCacheHits = 0
        _nodesEvaluated = 0
        
        self._maxDepth = depth
        
        let _emptyPositions = getEmptyPositions(board: board)
        
        guard !_emptyPositions.isEmpty
        else
        {
            return TicTacToePosition(0, 0)
        }
        
        // PRIORITY 1: take immediate winning moves
        for _position in _emptyPositions
        {
            var _testBoard = board
            _testBoard[_position.row][_position.column] = .occupied(player)
            if hasWon(board: _testBoard, player: player)
            {
                return _position
            }
        }
        
        // PRIORITY 2: block opponent's winning moves
        let _opponent = (player == .x) ? TicTacToePlayer.o : TicTacToePlayer.x
        for _position in _emptyPositions
        {
            var _testBoard = board
            _testBoard[_position.row][_position.column] = .occupied(_opponent)
            if hasWon(board: _testBoard, player: _opponent)
            {
                return _position
            }
        }
        
        // PRIORITY 3: use minimax for strategic moves
        
        // evaluate all possible moves
        var _movesWithScores: [(position: TicTacToePosition, score: Double)] = []
        
        for _position in _emptyPositions
        {
            var _testBoard = board
            _testBoard[_position.row][_position.column] = .occupied(player)
            
            let _score = minimax(
                board: _testBoard,
                depth: depth - 1,
                alpha: -Double.infinity,
                beta: Double.infinity,
                maximizing: false,
                player: player
            ).score
            
            _movesWithScores.append((position: _position, score: _score))
        }
        
        // sort moves by score (best first)
        _movesWithScores.sort { $0.score > $1.score }
        
        // filter out terrible moves (losing positions) unless no choice
        let _viableMoves = _movesWithScores.filter { $0.score > -5.0 }
        let _finalMoves = _viableMoves.isEmpty ? _movesWithScores : _viableMoves
        
        // select move using temperature-based softmax
        let _selectedPosition = selectMoveWithTemperature(moves: _finalMoves, tau: tau)
        
        return _selectedPosition
    }
    
    // clear the transposition cache (call at start of each game)
    func clearCache()
    {
        _transpositionCache.removeAll()
    }
    
    // MARK: - Minimax Algorithm
    
    // core minimax algorithm with alpha-beta pruning
    // returns: (score, position) where score is from maximizing player's perspective
    private func minimax(
        board: [[TicTacToeCellState]],
        depth: Int,
        alpha: Double,
        beta: Double,
        maximizing: Bool,
        player: TicTacToePlayer
    ) -> (score: Double, position: TicTacToePosition?)
    {
        
        _nodesEvaluated += 1
        
        // check transposition cache
        let _boardHash = hashBoard(board: board)
        if let _cached = _transpositionCache[_boardHash], _cached.depth >= depth
        {
            lastCacheHits += 1
            return (score: _cached.score, position: nil)
        }
        
        // check terminal states
        if let _terminalScore = evaluateTerminal(board: board, player: player, depth: depth)
        {
            return (score: _terminalScore, position: nil)
        }
        
        // depth limit reached - use static evaluation (heuristic for non-terminal positions)
        if depth == 0
        {
            let _heuristicScore = staticEvaluation(board: board, player: player)
            return (score: _heuristicScore, position: nil)
        }
        
        let _emptyPositions = getEmptyPositions(board: board)
        
        if _emptyPositions.isEmpty
        {
            // draw
            return (score: 0.0, position: nil)
        }
        
        var _alpha = alpha
        var _beta = beta
        
        if maximizing
        {
            // maximizing player (AI)
            var _maxScore = -Double.infinity
            var _bestPosition: TicTacToePosition? = nil
            
            for _position in _emptyPositions
            {
                var _testBoard = board
                _testBoard[_position.row][_position.column] = .occupied(player)
                
                let _score = minimax(
                    board: _testBoard,
                    depth: depth - 1,
                    alpha: _alpha,
                    beta: _beta,
                    maximizing: false,
                    player: player
                ).score
                
                if _score > _maxScore
                {
                    _maxScore = _score
                    _bestPosition = _position
                }
                
                _alpha = max(_alpha, _score)
                
                // beta cutoff (alpha-beta pruning)
                if _beta <= _alpha
                {
                    lastPrunedCount += 1
                    break
                }
            }
            
            // cache the result
            _transpositionCache[_boardHash] = TranspositionEntry(score: _maxScore, depth: depth)
            
            return (score: _maxScore, position: _bestPosition)
        }
        else
        {
            // minimizing player (human)
            var _minScore = Double.infinity
            var _bestPosition: TicTacToePosition? = nil
            
            let _opponent = (player == .x) ? TicTacToePlayer.o : TicTacToePlayer.x
            
            for _position in _emptyPositions
            {
                var _testBoard = board
                _testBoard[_position.row][_position.column] = .occupied(_opponent)
                
                let _score = minimax(
                    board: _testBoard,
                    depth: depth - 1,
                    alpha: _alpha,
                    beta: _beta,
                    maximizing: true,
                    player: player
                ).score
                
                if _score < _minScore
                {
                    _minScore = _score
                    _bestPosition = _position
                }
                
                _beta = min(_beta, _score)
                
                // alpha cutoff (alpha-beta pruning)
                if _beta <= _alpha
                {
                    lastPrunedCount += 1
                    break
                }
            }
            
            // cache the result
            _transpositionCache[_boardHash] = TranspositionEntry(score: _minScore, depth: depth)
            
            return (score: _minScore, position: _bestPosition)
        }
    }
    
    // MARK: - Temperature-Based Move Selection
    
    // select a move using softmax with temperature parameter
    // lower tau → more deterministic (picks best move)
    // higher tau → more random (explores more)
    private func selectMoveWithTemperature(
        moves: [(position: TicTacToePosition, score: Double)],
        tau: Double
    ) -> TicTacToePosition
    {
        
        guard moves.count > 1, tau > 0.0
        else
        {
            // deterministic: return best move
            return moves.first?.position ?? TicTacToePosition(0, 0)
        }
        
        // compute softmax probabilities: P(move) ∝ exp(score / tau)
        let _expScores = moves.map { exp($0.score / tau) }
        let _sumExp = _expScores.reduce(0.0, +)
        let _probabilities = _expScores.map { $0 / _sumExp }
        
        // sample from probability distribution
        let _random = Double.random(in: 0.0..<1.0)
        var _cumulative = 0.0
        
        for (_index, _probability) in _probabilities.enumerated()
        {
            _cumulative += _probability
            if _random < _cumulative
            {
                return moves[_index].position
            }
        }
        
        // fallback: return best move
        return moves.first?.position ?? TicTacToePosition(0, 0)
    }
    
    // MARK: - Board Evaluation
    
    // evaluate terminal board states with depth-adjusted scoring
    // returns nil if not terminal, otherwise score from AI's perspective
    // depth adjustment: prefers winning quickly (higher score) and delays losses (less negative score)
    private func evaluateTerminal(board: [[TicTacToeCellState]], player: TicTacToePlayer, depth: Int) -> Double?
    {
        let _opponent = (player == .x) ? TicTacToePlayer.o : TicTacToePlayer.x
        
        // check for AI win
        // faster wins get higher scores: 10 - (maxDepth - depth)
        // e.g., depth=4 when maxDepth=4 → 10 - 0 = 10 (immediate win)
        //       depth=2 when maxDepth=4 → 10 - 2 = 8 (win in 2 moves)
        if hasWon(board: board, player: player)
        {
            return 10.0 - Double(_maxDepth - depth)
        }
        
        // check for opponent win
        // delayed losses get less negative scores: -10 + (maxDepth - depth)
        // e.g., depth=2 when maxDepth=4 → -10 + 2 = -8 (loss delayed 2 moves)
        //       depth=4 when maxDepth=4 → -10 + 0 = -10 (immediate loss)
        if hasWon(board: board, player: _opponent)
        {
            return -10.0 + Double(_maxDepth - depth)
        }
        
        // check for draw
        if isBoardFull(board: board)
        {
            return 0.0
        }
        
        // not terminal
        return nil
    }
    
    // static evaluation for non-terminal positions (used only at depth cutoff)
    // returns a heuristic score based on potential winning lines
    // +1 for each line where AI has 2 pieces and 1 empty
    // -1 for each line where opponent has 2 pieces and 1 empty
    private func staticEvaluation(board: [[TicTacToeCellState]], player: TicTacToePlayer) -> Double
    {
        let _opponent = (player == .x) ? TicTacToePlayer.o : TicTacToePlayer.x
        let _size = board.count
        var _score = 0.0
        
        // evaluate rows
        for _row in 0..<_size
        {
            let _line = (0..<_size).map { _col in board[_row][_col] }
            _score += evaluateLine(_line, player: player, opponent: _opponent)
        }
        
        // evaluate columns
        for _col in 0..<_size
        {
            let _line = (0..<_size).map { _row in board[_row][_col] }
            _score += evaluateLine(_line, player: player, opponent: _opponent)
        }
        
        // evaluate main diagonal
        let _mainDiag = (0..<_size).map { _i in board[_i][_i] }
        _score += evaluateLine(_mainDiag, player: player, opponent: _opponent)
        
        // evaluate anti-diagonal
        let _antiDiag = (0..<_size).map { _i in board[_i][_size - 1 - _i] }
        _score += evaluateLine(_antiDiag, player: player, opponent: _opponent)
        
        return _score
    }
    
    // evaluate a single line (row/column/diagonal) for static evaluation
    // returns +1 if AI has 2 and 1 empty, -1 if opponent has 2 and 1 empty, 0 otherwise
    private func evaluateLine(_ line: [TicTacToeCellState], player: TicTacToePlayer, opponent: TicTacToePlayer) -> Double
    {
        var _playerCount = 0
        var _opponentCount = 0
        var _emptyCount = 0
        
        for _cell in line
        {
            switch _cell
            {
            case .empty:
                _emptyCount += 1
                
            case .occupied(let _p):
                if _p == player
                {
                    _playerCount += 1
                }
                else
                {
                    _opponentCount += 1
                }
            }
        }
        
        // AI has 2 pieces and 1 empty: potential win
        if _playerCount == 2 && _emptyCount == 1 && _opponentCount == 0
        {
            return 1.0
        }
        
        // opponent has 2 pieces and 1 empty: must block
        if _opponentCount == 2 && _emptyCount == 1 && _playerCount == 0
        {
            return -1.0
        }
        
        return 0.0
    }
    
    // check if a player has won
    private func hasWon(board: [[TicTacToeCellState]], player: TicTacToePlayer) -> Bool
    {
        let _size = board.count
        
        // check rows
        for _row in 0..<_size
        {
            if (0..<_size).allSatisfy({ _col in
                if case .occupied(let _p) = board[_row][_col]
                {
                    return _p == player
                }
                return false
            })
            {
                return true
            }
        }
        
        // check columns
        for _col in 0..<_size
        {
            if (0..<_size).allSatisfy({ _row in
                if case .occupied(let _p) = board[_row][_col]
                {
                    return _p == player
                }
                return false
            })
            {
                return true
            }
        }
        
        // check main diagonal
        if (0..<_size).allSatisfy({ _i in
            if case .occupied(let _p) = board[_i][_i]
            {
                return _p == player
            }
            return false
        })
        {
            return true
        }
        
        // check anti-diagonal
        if (0..<_size).allSatisfy({ _i in
            if case .occupied(let _p) = board[_i][_size - 1 - _i]
            {
                return _p == player
            }
            return false
        })
        {
            return true
        }
        
        return false
    }
    
    // check if board is full
    private func isBoardFull(board: [[TicTacToeCellState]]) -> Bool
    {
        for _row in board
        {
            for _cell in _row
            {
                if _cell == .empty
                {
                    return false
                }
            }
        }
        return true
    }
    
    // get all empty positions on the board
    private func getEmptyPositions(board: [[TicTacToeCellState]]) -> [TicTacToePosition]
    {
        var _positions: [TicTacToePosition] = []
        
        for _row in 0..<board.count
        {
            for _col in 0..<board[_row].count
            {
                if board[_row][_col] == .empty
                {
                    _positions.append(TicTacToePosition(_row, _col))
                }
            }
        }
        
        return _positions
    }
    
    // MARK: - Board Hashing
    
    // create a hash string for the board state for transposition table
    private func hashBoard(board: [[TicTacToeCellState]]) -> String
    {
        var _hash = ""
        for _row in board
        {
            for _cell in _row
            {
                switch _cell
                {
                case .empty:
                    _hash += "_"
                    
                case .occupied(.x):
                    _hash += "X"
                    
                case .occupied(.o):
                    _hash += "O"
                }
            }
        }
        return _hash
    }
}

