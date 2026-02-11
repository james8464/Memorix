import SwiftUI
import Foundation

class TicTacToeGameEngine: ObservableObject //OBJECTIVE GM-5.3, GM-5.4
{
    @Published private var _board: [[TicTacToeCellState]]
    @Published private var _currentPlayer: TicTacToePlayer
    @Published private var _gameState: TicTacToeGameState
    @Published private var _moveCount: Int

    private let _boardSize = 3
    private var _gameMode: TicTacToeGameMode


    // constructor
    init(gameMode: TicTacToeGameMode = .playerVsPlayer)
    {
        _gameMode = gameMode
        _board = Array(repeating: Array(repeating: .empty, count: _boardSize), count: _boardSize)
        _currentPlayer = .x
        _gameState = .playing
        _moveCount = 0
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

        _board[position.row][position.column] = .occupied(_currentPlayer)
        _moveCount += 1

        // play move sound
        Sound.ticTacToeMove()

        checkGameState()

        if _gameState == .playing
        {
            switchPlayer()
            // aI move will be handled by the view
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

    // sets the game mode (for initialisation after creation)
    func setGameMode(_ gameMode: TicTacToeGameMode)
    {
        _gameMode = gameMode
    }

    // makes an AI move with adaptive difficulty
    func makeAIMove(gameMode: TicTacToeGameMode, aiEngine: TTTAIEngine, depth: Int, tau: Double)
    {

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
        let _corners = [TicTacToePosition(0, 0), TicTacToePosition(0, 2), TicTacToePosition(2, 0), TicTacToePosition(2, 2)]

        for _corner in _corners
        {
            if _board[_corner.row][_corner.column] == .empty
            {
                return _corner
            }
        }

        // take any available edge
        let _edges = [TicTacToePosition(0, 1), TicTacToePosition(1, 0), TicTacToePosition(1, 2), TicTacToePosition(2, 1)]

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
        let _lines = [[TicTacToePosition(0, 0), TicTacToePosition(0, 1), TicTacToePosition(0, 2)], [TicTacToePosition(1, 0), TicTacToePosition(1, 1), TicTacToePosition(1, 2)], [TicTacToePosition(2, 0), TicTacToePosition(2, 1), TicTacToePosition(2, 2)], [TicTacToePosition(0, 0), TicTacToePosition(1, 0), TicTacToePosition(2, 0)], [TicTacToePosition(0, 1), TicTacToePosition(1, 1), TicTacToePosition(2, 1)], [TicTacToePosition(0, 2), TicTacToePosition(1, 2), TicTacToePosition(2, 2)], [TicTacToePosition(0, 0), TicTacToePosition(1, 1), TicTacToePosition(2, 2)], [TicTacToePosition(0, 2), TicTacToePosition(1, 1), TicTacToePosition(2, 0)]]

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
                for _position in _line
                {
                    if _board[_position.row][_position.column] == .empty
                    {
                        return _position
                    }
                }
            }
        }

        return nil
    }

    // private Methods

    private func isValidMove(at position: TicTacToePosition) -> Bool
    {

        return _board[position.row][position.column] == .empty
    }


    // processes switch player
    private func switchPlayer()
    {
        if _currentPlayer == .x
        {
            _currentPlayer = .o
        }
        else
        {
            _currentPlayer = .x
        }
    }

    // checks game state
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

    // checks for winner
    private func checkForWinner() -> (player: TicTacToePlayer, positions: [TicTacToePosition])?
    {
        // check rows
        for _row in 0..<_boardSize
        {
            var _positions: [TicTacToePosition] = []
            for _column in 0..<_boardSize
            {
                _positions.append(TicTacToePosition(_row, _column))
            }
            if let _winner = checkLine(positions: _positions)
            {
                return _winner
            }
        }

        // check columns
        for _column in 0..<_boardSize
        {
            var _positions: [TicTacToePosition] = []
            for _row in 0..<_boardSize
            {
                _positions.append(TicTacToePosition(_row, _column))
            }
            if let _winner = checkLine(positions: _positions)
            {
                return _winner
            }
        }


        // check diagonals
        var _diagonal1: [TicTacToePosition] = []
        for _index in 0..<_boardSize
        {
            _diagonal1.append(TicTacToePosition(_index, _index))
        }
        if let _winner = checkLine(positions: _diagonal1)
        {
            return _winner
        }

        var _diagonal2: [TicTacToePosition] = []
        for _index in 0..<_boardSize
        {
            _diagonal2.append(TicTacToePosition(_index, _boardSize - 1 - _index))
        }
        if let _winner = checkLine(positions: _diagonal2)
        {
            return _winner
        }


        return nil
    }


    // checks line
    private func checkLine(positions: [TicTacToePosition]) -> (player: TicTacToePlayer, positions: [TicTacToePosition])?
    {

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


// processes tic tac toe is winning cell
func ticTacToeIsWinningCell(gameState: TicTacToeGameState, row: Int, column: Int) -> Bool
{
    switch gameState
    {
    case .won(_, let positions):
        return positions.contains { $0.row == row && $0.column == column }
    default:
        return false
    }
}

// processes tic tac toe winning player
func ticTacToeWinningPlayer(gameState: TicTacToeGameState) -> TicTacToePlayer?
{
    switch gameState
    {
    case .won(let player, _):
        return player
    default:
        return nil
    }
}

// processes tic tac toe game status text
func ticTacToeGameStatusText(gameState: TicTacToeGameState, gameMode: TicTacToeGameMode, currentPlayer: TicTacToePlayer) -> String
{
    switch gameState
    {
    case .playing:
        if gameMode == .playerVsComputer
        {
            if currentPlayer == .x
            {
                return "Your turn"
            }
            return "Computer's turn"
        }
        return "Player \(currentPlayer.rawValue)'s turn"
    case .won(let player, _):
        if gameMode == .playerVsComputer
        {
            if player == .x
            {
                return "You win!"
            }
            return "Computer wins!"
        }
        return "Player \(player.rawValue) wins!"
    case .draw:
        return "It's a draw!"
    }
}


// processes tic tac toe game over message
func ticTacToeGameOverMessage(gameState: TicTacToeGameState, gameMode: TicTacToeGameMode) -> String
{
    switch gameState
    {
    case .won(let player, _):
        if gameMode == .playerVsComputer
        {
            if player == .x
            {
                return "Congratulations! You win!"
            }
            return "Computer wins"
        }
        return "Congratulations! Player \(player.rawValue) wins!"
    case .draw:
        return "The game ended in a draw."
    case .playing:
        return ""
    }
}
