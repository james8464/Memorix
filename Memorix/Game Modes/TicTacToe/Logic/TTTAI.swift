import Foundation

class TTTAIEngine
{
    // stores cached board scores
    private var _transpositionCache: [String: TranspositionEntry] = [:]

    // stores pruning count from the last search
    private(set) var lastPrunedCount: Int = 0


    // stores cache hits from the last search
    private(set) var lastCacheHits: Int = 0

    // tracks how many nodes were evaluated
    private var _nodesEvaluated: Int = 0

    // stores the starting depth for scoring
    private var _maxDepth: Int = 0

    // picks the best move for the ai player
    func getBestMove(board: [[TicTacToeCellState]], depth: Int, tau: Double, player: TicTacToePlayer = .o) -> TicTacToePosition //OBJECTIVE GM-5.7
    {
        // resets counters for this search
        lastPrunedCount = 0
        lastCacheHits = 0
        _nodesEvaluated = 0

        // stores the search depth for terminal scoring
        _maxDepth = depth

        // gathers all empty squares
        let _emptyPositions = getEmptyPositions(board: board)
        if _emptyPositions.isEmpty
        {
            return TicTacToePosition(0, 0)
        }

        // checks for an immediate winning move
        for _position in _emptyPositions
        {
            var _testBoard = board
            _testBoard[_position.row][_position.column] = .occupied(player)
            if hasWon(board: _testBoard, player: player)
            {
                return _position
            }
        }

        // checks for an immediate block
        let _opponent = opponent(for: player)
        for _position in _emptyPositions
        {
            var _testBoard = board
            _testBoard[_position.row][_position.column] = .occupied(_opponent)
            if hasWon(board: _testBoard, player: _opponent)
            {
                return _position
            }
        }

        // evaluates each possible move
        var _movesWithScores: [(position: TicTacToePosition, score: Double)] = []
        for _position in _emptyPositions
        {
            var _testBoard = board
            _testBoard[_position.row][_position.column] = .occupied(player)
            let _score = minimaxScore(board: _testBoard, depth: depth - 1, alpha: -Double.infinity, beta: Double.infinity, maximising: false, player: player)
            _movesWithScores.append((position: _position, score: _score))
        }

        // sorts moves by score from highest to lowest
        if _movesWithScores.count > 1
        {
            var _firstIndex = 0
            while _firstIndex < _movesWithScores.count
            {
                var _bestIndex = _firstIndex
                var _searchIndex = _firstIndex + 1
                while _searchIndex < _movesWithScores.count
                {
                    if _movesWithScores[_searchIndex].score > _movesWithScores[_bestIndex].score
                    {
                        _bestIndex = _searchIndex
                    }
                    _searchIndex += 1
                }
                if _bestIndex != _firstIndex
                {
                    let _swap = _movesWithScores[_firstIndex]
                    _movesWithScores[_firstIndex] = _movesWithScores[_bestIndex]
                    _movesWithScores[_bestIndex] = _swap
                }
                _firstIndex += 1
            }
        }

        // removes clearly losing moves when possible
        var _viableMoves: [(position: TicTacToePosition, score: Double)] = []
        for _move in _movesWithScores
        {
            if _move.score > -5.0
            {
                _viableMoves.append(_move)
            }
        }

        // falls back to all moves if none are viable
        var _finalMoves = _movesWithScores
        if !_viableMoves.isEmpty
        {
            _finalMoves = _viableMoves
        }

        // selects a move with temperature
        let _selectedPosition = selectMoveWithTemperature(moves: _finalMoves, tau: tau)
        return _selectedPosition
    }

    // clears the transposition cache
    func clearCache()
    {
        _transpositionCache.removeAll()
    }

    // returns the opponent for a player
    private func opponent(for player: TicTacToePlayer) -> TicTacToePlayer
    {
        if player == .x
        {
            return .o
        }
        return .x
    }

    // scores a position
    // uses minimax with pruning
    private func minimaxScore(board: [[TicTacToeCellState]], depth: Int, alpha: Double, beta: Double, maximising: Bool, player: TicTacToePlayer) -> Double
    {
        // increment checked num of nodes
        _nodesEvaluated += 1

        // checks cache first so it doesnt re-check already checked positions
        let _boardHash = hashBoard(board: board)
        if let _cached = _transpositionCache[_boardHash]
        {
            if _cached.depth >= depth
            {
                lastCacheHits += 1
                return _cached.score
            }
        }


        // checks terminal states
        let _terminalCheck = terminalScore(board: board, player: player, depth: depth)
        if _terminalCheck.isTerminal
        {
            return _terminalCheck.score
        }

        // uses a static evaluation at the depth limit
        if depth == 0
        {
            let _heuristicScore = staticEvaluation(board: board, player: player)
            return _heuristicScore
        }

        // checks for draw with no moves
        let _emptyPositions = getEmptyPositions(board: board)
        if _emptyPositions.isEmpty
        {
            return 0.0
        }

        //  initial alpha and beta values
        var _alpha = alpha
        var _beta = beta

        if maximising
        {
            // searches for highest score
            var _bestScore = -Double.infinity
            for _position in _emptyPositions
            {
                var _testBoard = board
                _testBoard[_position.row][_position.column] = .occupied(player)
                let _score = minimaxScore(board: _testBoard, depth: depth - 1, alpha: _alpha, beta: _beta, maximising: false, player: player)
                if _score > _bestScore
                {
                    _bestScore = _score
                }
                _alpha = max(_alpha, _score)
                if _beta <= _alpha
                {
                    lastPrunedCount += 1
                    break
                }
            }
            // stores result in cache
            _transpositionCache[_boardHash] = TranspositionEntry(score: _bestScore, depth: depth)
            return _bestScore
        }

        // searches for lowest score
        var _bestScore = Double.infinity
        let _opponent = opponent(for: player)
        for _position in _emptyPositions
        {
            var _testBoard = board
            _testBoard[_position.row][_position.column] = .occupied(_opponent)
            let _score = minimaxScore(board: _testBoard, depth: depth - 1, alpha: _alpha, beta: _beta, maximising: true, player: player)
            if _score < _bestScore
            {
                _bestScore = _score
            }
            _beta = min(_beta, _score)
            if _beta <= _alpha
            {
                lastPrunedCount += 1
                break
            }
        }
        // stores result in cache
        _transpositionCache[_boardHash] = TranspositionEntry(score: _bestScore, depth: depth)
        return _bestScore
    }

    // selects a move using softmax temperature
    private func selectMoveWithTemperature(moves: [(position: TicTacToePosition, score: Double)], tau: Double) -> TicTacToePosition
    {
        if moves.isEmpty
        {
            return TicTacToePosition(0, 0)
        }
        if moves.count == 1
        {
            return moves[0].position
        }
        if tau <= 0.0
        {
            return moves[0].position
        }

        // converts scores into exponentials
        var _expScores: [Double] = []
        var _sumExp = 0.0
        for _move in moves
        {
            let _scaledScore = _move.score / tau
            let _expValue = exp(_scaledScore)
            _expScores.append(_expValue)
            _sumExp += _expValue
        }

        // builds normalised probabilities
        var _probabilities: [Double] = []
        for _value in _expScores
        {
            let _probability = _value / _sumExp
            _probabilities.append(_probability)
        }

        // samples from the probability list
        let _randomValue = Double.random(in: 0.0..<1.0)
        var _cumulative = 0.0
        var _index = 0
        while _index < _probabilities.count
        {
            _cumulative += _probabilities[_index]
            if _randomValue < _cumulative
            {
                return moves[_index].position
            }
            _index += 1
        }

        // returns the best move as a safe fallback
        return moves[0].position
    }

    // checks terminal states and returns a score
    private func terminalScore(board: [[TicTacToeCellState]], player: TicTacToePlayer, depth: Int) -> (isTerminal: Bool, score: Double)
    {
        let _opponent = opponent(for: player)

        // checks for an ai win
        if hasWon(board: board, player: player)
        {
            let _score = 10.0 - Double(_maxDepth - depth)
            return (isTerminal: true, score: _score)
        }

        // checks for an opponent win
        if hasWon(board: board, player: _opponent)
        {
            let _score = -10.0 + Double(_maxDepth - depth)
            return (isTerminal: true, score: _score)
        }

        // checks for a draw
        if isBoardFull(board: board)
        {
            return (isTerminal: true, score: 0.0)
        }

        return (isTerminal: false, score: 0.0)
    }

    // scores non terminal boards
    private func staticEvaluation(board: [[TicTacToeCellState]], player: TicTacToePlayer) -> Double
    {
        let _opponent = opponent(for: player)
        let _size = board.count
        var _score = 0.0

        // evaluates each row
        var _row = 0
        while _row < _size
        {
            var _line: [TicTacToeCellState] = []
            var _col = 0
            while _col < _size
            {
                _line.append(board[_row][_col])
                _col += 1
            }
            _score += evaluateLine(_line, player: player, opponent: _opponent)
            _row += 1
        }

        // evaluates each column
        var _column = 0
        while _column < _size
        {
            var _line: [TicTacToeCellState] = []
            var _rowIndex = 0
            while _rowIndex < _size
            {
                _line.append(board[_rowIndex][_column])
                _rowIndex += 1
            }
            _score += evaluateLine(_line, player: player, opponent: _opponent)
            _column += 1
        }

        // evaluates the main diagonal
        var _mainDiagonal: [TicTacToeCellState] = []
        var _diagIndex = 0
        while _diagIndex < _size
        {
            _mainDiagonal.append(board[_diagIndex][_diagIndex])
            _diagIndex += 1
        }
        _score += evaluateLine(_mainDiagonal, player: player, opponent: _opponent)

        // evaluates the anti diagonal
        var _antiDiagonal: [TicTacToeCellState] = []
        var _antiIndex = 0
        while _antiIndex < _size
        {
            let _colIndex = _size - 1 - _antiIndex
            _antiDiagonal.append(board[_antiIndex][_colIndex])
            _antiIndex += 1
        }
        _score += evaluateLine(_antiDiagonal, player: player, opponent: _opponent)

        return _score
    }


    // scores a single line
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
            case .occupied(let _piece):
                if _piece == player
                {
                    _playerCount += 1
                }
                else
                {
                    _opponentCount += 1
                }
            }
        }

        // rewards a two in a row for the ai
        if _playerCount == 2 && _emptyCount == 1 && _opponentCount == 0
        {
            return 1.0
        }

        // penalises a two in a row for the opponent
        if _opponentCount == 2 && _emptyCount == 1 && _playerCount == 0
        {
            return -1.0
        }


        return 0.0
    }

    // checks if a player has won
    private func hasWon(board: [[TicTacToeCellState]], player: TicTacToePlayer) -> Bool
    {
        let _size = board.count

        // checks each row
        var _row = 0
        while _row < _size
        {
            var _rowMatch = true
            var _col = 0
            while _col < _size
            {
                let _cell = board[_row][_col]
                if case .occupied(let _piece) = _cell
                {
                    if _piece != player
                    {
                        _rowMatch = false
                    }
                }
                else
                {
                    _rowMatch = false
                }
                if _rowMatch == false
                {
                    break
                }
                _col += 1
            }
            if _rowMatch
            {
                return true
            }
            _row += 1
        }

        // checks each column
        var _column = 0
        while _column < _size
        {
            var _columnMatch = true
            var _rowIndex = 0
            while _rowIndex < _size
            {
                let _cell = board[_rowIndex][_column]
                if case .occupied(let _piece) = _cell
                {
                    if _piece != player
                    {
                        _columnMatch = false
                    }
                }
                else
                {
                    _columnMatch = false
                }
                if _columnMatch == false
                {
                    break
                }
                _rowIndex += 1
            }
            if _columnMatch
            {
                return true
            }
            _column += 1
        }

        // checks the main diagonal
        var _mainDiagonalMatch = true
        var _diagIndex = 0
        while _diagIndex < _size
        {
            let _cell = board[_diagIndex][_diagIndex]
            if case .occupied(let _piece) = _cell
            {
                if _piece != player
                {
                    _mainDiagonalMatch = false
                }
            }
            else
            {
                _mainDiagonalMatch = false
            }
            if _mainDiagonalMatch == false
            {
                break
            }
            _diagIndex += 1
        }
        if _mainDiagonalMatch
        {
            return true
        }

        // checks the anti diagonal
        var _antiDiagonalMatch = true
        var _antiIndex = 0
        while _antiIndex < _size
        {
            let _colIndex = _size - 1 - _antiIndex
            let _cell = board[_antiIndex][_colIndex]
            if case .occupied(let _piece) = _cell
            {
                if _piece != player
                {
                    _antiDiagonalMatch = false
                }
            }
            else
            {
                _antiDiagonalMatch = false
            }
            if _antiDiagonalMatch == false
            {
                break
            }
            _antiIndex += 1
        }
        if _antiDiagonalMatch
        {
            return true
        }

        return false
    }


    // checks if the board is full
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


    // lists all empty board positions
    private func getEmptyPositions(board: [[TicTacToeCellState]]) -> [TicTacToePosition]
    {
        var _positions: [TicTacToePosition] = []
        var _row = 0
        while _row < board.count
        {
            var _col = 0
            while _col < board[_row].count
            {
                if board[_row][_col] == .empty
                {
                    _positions.append(TicTacToePosition(_row, _col))
                }
                _col += 1
            }
            _row += 1
        }
        return _positions
    }

    // builds a hash for the board state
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
