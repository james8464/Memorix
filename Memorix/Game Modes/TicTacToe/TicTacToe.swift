import SwiftUI
import Foundation

class TicTacToeGameEngine: ObservableObject
{
    @Published private var _board: [[TicTacToeCellState]]
    @Published private var _currentPlayer: TicTacToePlayer
    @Published private var _gameState: TicTacToeGameState
    @Published private var _moveCount: Int

    private let _boardSize = 3
    private var _gameMode: TicTacToeGameMode

    init(gameMode: TicTacToeGameMode = .playerVsPlayer)
    {
        self._gameMode = gameMode
        self._board = Array(
            repeating: Array(
                repeating: .empty,
                count: _boardSize
            ),
            count: _boardSize
        )
        self._currentPlayer = .x
        self._gameState = .playing
        self._moveCount = 0
    }

    var board: [[TicTacToeCellState]] { _board }
    var currentPlayer: TicTacToePlayer { _currentPlayer }
    var gameState: TicTacToeGameState { _gameState }
    var moveCount: Int { _moveCount }

    var isGameOver: Bool
    {
        switch _gameState
        {
        case .playing:
            return false

        case .won, .draw:
            return true
        }
    }

    // make move at position
    func makeMove(at position: TicTacToePosition) -> Bool
    {
        guard isValidMove(at: position)
        else
        {
            return false
        }

        _board[position.row][position.column] = .occupied(_currentPlayer)
        _moveCount += 1

        // play move sound
        Sound.ticTacToeMove()

        checkGameState()

        if _gameState == .playing
        {
            switchPlayer()
            // AI move will be handled by the view
        }

        return true
    }

    // resets the game to initial state
    func resetGame()
    {
        _board = Array(repeating: Array(repeating: .empty, count: _boardSize), count: _boardSize)
        _currentPlayer = .x
        _gameState = .playing
        _moveCount = 0
    }

    // sets the game mode (for initialization after creation)
    func setGameMode(_ gameMode: TicTacToeGameMode)
    {
        _gameMode = gameMode
    }

    // makes an AI move with adaptive difficulty
    func makeAIMove(gameMode: TicTacToeGameMode, aiEngine: TTTAIEngine, depth: Int, tau: Double)
    {
        guard gameMode == .playerVsComputer && _currentPlayer == .o && _gameState == .playing
        else
        {
            return
        }

        let _aiMove = aiEngine.getBestMove(board: _board, depth: depth, tau: tau, player: .o)
        _ = makeMove(at: _aiMove)
    }

    // gets the best move for the AI using a simple strategy
    private func getBestMove() -> TicTacToePosition
    {
        // first, try to win
        if let _winningMove = findWinningMove(for: .o)
        {
            return _winningMove
        }

        // then, try to block the player from winning
        if let _blockingMove = findWinningMove(for: .x)
        {
            return _blockingMove
        }

        // if centre is available, take it
        if _board[1][1] == .empty
        {
            return TicTacToePosition(1, 1)
        }

        // take any available corner
        let _corners =
            [
                TicTacToePosition(0, 0),
                TicTacToePosition(0, 2),
                TicTacToePosition(2, 0),
                TicTacToePosition(2, 2)
            ]

        for _corner in _corners
        {
            if _board[_corner.row][_corner.column] == .empty
            {
                return _corner
            }
        }

        // take any available edge
        let _edges =
            [
                TicTacToePosition(0, 1),
                TicTacToePosition(1, 0),
                TicTacToePosition(1, 2),
                TicTacToePosition(2, 1)
            ]

        for _edge in _edges
        {
            if _board[_edge.row][_edge.column] == .empty
            {
                return _edge
            }
        }

        // fallback (should never reach here in a valid game)
        return TicTacToePosition(0, 0)
    }

    // find winning move
    private func findWinningMove(for player: TicTacToePlayer) -> TicTacToePosition?
    {
        // check all possible lines
        let _lines =
            [
                // rows
                [TicTacToePosition(0, 0), TicTacToePosition(0, 1), TicTacToePosition(0, 2)],
                [TicTacToePosition(1, 0), TicTacToePosition(1, 1), TicTacToePosition(1, 2)],
                [TicTacToePosition(2, 0), TicTacToePosition(2, 1), TicTacToePosition(2, 2)],
                // columns
                [TicTacToePosition(0, 0), TicTacToePosition(1, 0), TicTacToePosition(2, 0)],
                [TicTacToePosition(0, 1), TicTacToePosition(1, 1), TicTacToePosition(2, 1)],
                [TicTacToePosition(0, 2), TicTacToePosition(1, 2), TicTacToePosition(2, 2)],
                // diagonals
                [TicTacToePosition(0, 0), TicTacToePosition(1, 1), TicTacToePosition(2, 2)],
                [TicTacToePosition(0, 2), TicTacToePosition(1, 1), TicTacToePosition(2, 0)]
            ]

        for _line in _lines
        {
            var _playerCount = 0
            var _emptyCount = 0
            for _position in _line
            {
                if case .occupied(let _p) = _board[_position.row][_position.column]
                {
                    if _p == player
                    {
                        _playerCount += 1
                    }
                }
                else
                {
                    _emptyCount += 1
                }
            }

            // if this line has 2 of the player's pieces and 1 empty, return the empty position
            if _playerCount == 2 && _emptyCount == 1
            {
                return _line.first { _position in
                    _board[_position.row][_position.column] == .empty
                }
            }
        }

        return nil
    }

    // MARK: - Private Methods

    private func isValidMove(at position: TicTacToePosition) -> Bool
    {
        guard position.row >= 0 && position.row < _boardSize &&
              position.column >= 0 && position.column < _boardSize
        else
        {
            return false
        }

        return _board[position.row][position.column] == .empty
    }

    private func switchPlayer()
    {
        _currentPlayer = _currentPlayer == .x ? .o : .x
    }

    private func checkGameState()
    {
        if let _winner = checkForWinner()
        {
            _gameState = .won(_winner.player, _winner.positions)
        }
        else if _moveCount >= _boardSize * _boardSize
        {
            _gameState = .draw
        }
    }

    private func checkForWinner() -> (player: TicTacToePlayer, positions: [TicTacToePosition])?
    {
        // check rows
        for _row in 0..<_boardSize
        {
            if let _winner = checkLine(positions: (0..<_boardSize).map { TicTacToePosition(_row, $0) })
            {
                return _winner
            }
        }

        // check columns
        for _column in 0..<_boardSize
        {
            if let _winner = checkLine(positions: (0..<_boardSize).map { TicTacToePosition($0, _column) })
            {
                return _winner
            }
        }

        // check diagonals
        let _diagonal1 = (0..<_boardSize).map { TicTacToePosition($0, $0) }
        if let _winner = checkLine(positions: _diagonal1)
        {
            return _winner
        }

        let _diagonal2 = (0..<_boardSize).map { TicTacToePosition($0, _boardSize - 1 - $0) }
        if let _winner = checkLine(positions: _diagonal2)
        {
            return _winner
        }

        return nil
    }

    private func checkLine(positions: [TicTacToePosition]) -> (player: TicTacToePlayer, positions: [TicTacToePosition])?
    {
        guard positions.count == _boardSize else
        {
            return nil
        }

        let _firstCell = _board[positions[0].row][positions[0].column]

        guard case .occupied(let player) = _firstCell else
        {
            return nil
        }

        for position in positions
        {
            if _board[position.row][position.column] != .occupied(player)
            {
                return nil
            }
        }

        return (player: player, positions: positions)
    }
}
