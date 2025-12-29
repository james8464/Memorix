// humanised

import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// uses Rasch model for adaptive question selection
class TTTQuestionSelector
{
    func createFlashcardIdMapping(userId: Int, setId: Int, flashcards: [Flashcard]) -> [String: Int]
    {
        var _mapping: [String: Int] = [:]
        
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[TTT][QuestionSelector] Database initialization failed: \(error)")
            return [:]
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            print("[TTT][QuestionSelector] Failed to open database")
            return [:]
        }
        defer { if let _db { sqlite3_close(_db) } }
        
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        for _flashcard in flashcards
        {
            let _term = _flashcard.plainTerm
            let _definition = _flashcard.plainDefinition
            let _key = "\(_term)|\(_definition)"
            
            // find flashcard ID in database
            let _sql = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
            var _stmt: OpaquePointer?
            
            if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(setId))
                sqlite3_bind_text(_stmt, 2, (_term as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(_stmt, 3, (_definition as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    let _flashcardId = Int(sqlite3_column_int64(_stmt, 0))
                    _mapping[_key] = _flashcardId
                }
                sqlite3_finalize(_stmt)
            }
        }
        
        #if DEBUG_TTT
        print("[TTT][QuestionSelector] Created flashcard ID mapping: \(_mapping.count) cards")
        #endif
        
        return _mapping
    }
    
    // get flashcard ID from mapping
    func getFlashcardId(flashcard: Flashcard, mapping: [String: Int]) -> Int?
    {
        let _key = "\(flashcard.plainTerm)|\(flashcard.plainDefinition)"
        return mapping[_key]
    }
    
    // MARK: - SM2 Data Prefetching
    
    // prefetch all flashcard progress data for the set at game start
    func prefetchFlashcardData(userId: Int, setId: Int) -> [Int: SM2Snapshot]
    {
        var _snapshots: [Int: SM2Snapshot] = [:]
        
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[TTT][QuestionSelector] Database initialization failed: \(error)")
            return [:]
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            print("[TTT][QuestionSelector] Failed to open database")
            return [:]
        }
        defer { if let _db { sqlite3_close(_db) } }
        
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let _sql = """
            SELECT 
                f.id, 
                p.next_due_at, 
                p.interval_days, 
                p.ease_factor, 
                p.avg_difficulty, 
                p.last_reviewed_at,
                p.total_attempts,
                p.correct_attempts
            FROM flashcards f
            LEFT JOIN flashcard_progress p ON f.id = p.flashcard_id AND p.user_id = ?
            WHERE f.set_id = ?;
        """
        
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            
            while sqlite3_step(_stmt) == SQLITE_ROW
            {
                let _flashcardId = Int(sqlite3_column_int64(_stmt, 0))
                
                let _nextDueAt: Date?
                if let _dueDateText = sqlite3_column_text(_stmt, 1)
                {
                    let _dueDateString = String(cString: _dueDateText)
                    _nextDueAt = parseISO8601(_dueDateString)
                }
                else
                {
                    _nextDueAt = nil
                }
                
                let _intervalDays = Int(sqlite3_column_int64(_stmt, 2))
                let _easeFactor = sqlite3_column_double(_stmt, 3)
                let _avgDifficulty = sqlite3_column_double(_stmt, 4)
                
                let _lastReviewedAt: Date?
                if let _reviewedText = sqlite3_column_text(_stmt, 5)
                {
                    let _reviewedString = String(cString: _reviewedText)
                    _lastReviewedAt = parseISO8601(_reviewedString)
                }
                else
                {
                    _lastReviewedAt = nil
                }
                
                let _totalAttempts = Int(sqlite3_column_int64(_stmt, 6))
                let _correctAttempts = Int(sqlite3_column_int64(_stmt, 7))
                
                let _snapshot = SM2Snapshot(
                    flashcardId: _flashcardId,
                    nextDueAt: _nextDueAt,
                    intervalDays: _intervalDays,
                    easeFactor: _easeFactor,
                    avgDifficulty: _avgDifficulty,
                    lastReviewedAt: _lastReviewedAt,
                    totalAttempts: _totalAttempts,
                    correctAttempts: _correctAttempts
                )
                
                _snapshots[_flashcardId] = _snapshot
            }
            sqlite3_finalize(_stmt)
        }
        else
        {
            let _errMsg = String(cString: sqlite3_errmsg(_db))
            print("[TTT][QuestionSelector] Failed to prepare prefetch query: \(_errMsg)")
        }
        
        #if DEBUG_TTT
        print("[TTT][QuestionSelector] Prefetched \(_snapshots.count) flashcard snapshots for set \(setId)")
        #endif
        
        return _snapshots
    }
    
    // MARK: - Rasch Probability Model
    
    // calculate predicted probability of success using Rasch model
    // P(success) = 1 / (1 + exp(-(theta - difficulty)))
    func predictedProbability(theta: Double, difficulty: Double) -> Double
    {
        let _raw = 1.0 / (1.0 + exp(-(theta - difficulty)))
        return max(0.05, min(0.95, _raw))  // clamp to [0.05, 0.95]
    }
    
    // MARK: - Adaptive Flashcard Selection
    
    // select the best flashcard based on Rasch model targeting
    // returns tuple of (Flashcard, flashcardId)
    func selectFlashcard(
        candidates: [(flashcard: Flashcard, flashcardId: Int)],
        sm2Data: [Int: SM2Snapshot],
        userTheta: Double,
        targetP: Double
    ) -> (flashcard: Flashcard, flashcardId: Int)?
    {
        
        guard !candidates.isEmpty
        else
        {
            return nil
        }
        
        var _bestCandidate: (flashcard: Flashcard, flashcardId: Int)? = nil
        var _smallestDelta = Double.infinity
        var _bestPredictedP: Double = 0.0
        
        for _candidate in candidates
        {
            // get difficulty from SM2 data, default to 2.5 if not found
            let _difficulty = sm2Data[_candidate.flashcardId]?.avgDifficulty ?? 2.5
            
            // calculate predicted probability
            let _predictedP = predictedProbability(theta: userTheta, difficulty: _difficulty)
            
            // calculate delta from target probability
            let _delta = abs(_predictedP - targetP)
            
            if _delta < _smallestDelta
            {
                _smallestDelta = _delta
                _bestCandidate = _candidate
                _bestPredictedP = _predictedP
            }
        }
        
        // collect all candidates within 0.01 of smallestDelta (essentially tied)
        // this ensures variety when multiple cards have similar difficulties
        var _tiedCandidates: [(flashcard: Flashcard, flashcardId: Int)] = []
        for _candidate in candidates
        {
            let _difficulty = sm2Data[_candidate.flashcardId]?.avgDifficulty ?? 2.5
            let _predictedP = predictedProbability(theta: userTheta, difficulty: _difficulty)
            let _delta = abs(_predictedP - targetP)
            
            if abs(_delta - _smallestDelta) < 0.01  // within tolerance
            {
                _tiedCandidates.append(_candidate)
            }
        }
        
        // if multiple tied candidates, pick randomly for variety
        if _tiedCandidates.count > 1
        {
            _bestCandidate = _tiedCandidates.randomElement()
            print("🎲 Randomized selection from \(_tiedCandidates.count) tied cards")
            if let _selected = _bestCandidate
            {
                let _difficulty = sm2Data[_selected.flashcardId]?.avgDifficulty ?? 2.5
                _bestPredictedP = predictedProbability(theta: userTheta, difficulty: _difficulty)
            }
        }
        
        #if DEBUG_TTT
        if let _selected = _bestCandidate
        {
            let _difficulty = sm2Data[_selected.flashcardId]?.avgDifficulty ?? 2.5
            print("[TTT][RASCH] card=\(_selected.flashcardId) theta=\(String(format: "%.3f", userTheta)) diff=\(String(format: "%.3f", _difficulty)) P=\(String(format: "%.3f", _bestPredictedP)) targetP=\(String(format: "%.3f", targetP)) delta=\(String(format: "%.3f", _smallestDelta))")
        }
        #endif
        
        return _bestCandidate
    }
    
    // MARK: - Tactical Board Analysis
    
    // calculate tactical score for a board position
    // returns 0-3 based on strategic importance
    func calculateTacticalScore(
        board: [[TicTacToeCellState]],
        position: TicTacToePosition,
        player: TicTacToePlayer
    ) -> Int
    {
        var _score = 0
        
        // +3: move creates immediate win
        if isWinningMove(board: board, position: position, player: player)
        {
            _score = 3
        }
        // +2: move creates fork (two winning threats)
        else if createsFork(board: board, position: position, player: player)
        {
            _score = 2
        }
        // +1: move blocks opponent win
        else if blocksOpponentWin(board: board, position: position, player: player)
        {
            _score = 1
        }
        // 0: neutral move
        
        #if DEBUG_TTT
        print("[TTT][TACTICAL] pos=(\(position.row),\(position.column)) score=\(_score)")
        #endif
        
        return _score
    }
    
    // map tactical score to target probability
    // higher tactical difficulty → lower target P (harder questions)
    func tacticalScoreToTargetP(tacticalScore: Int) -> Double
    {
        switch tacticalScore
        {
        case 3:
            return 0.60  // critical win move: hardest questions
            
        case 2:
            return 0.65  // fork creation: moderately hard
            
        case 1:
            return 0.70  // blocking move: medium
            
        default:
            return 0.80 // neutral: easier
        }
    }
    
    // MARK: - Tactical Helper Methods
    
    // check if placing a piece at position would win the game
    private func isWinningMove(
        board: [[TicTacToeCellState]],
        position: TicTacToePosition,
        player: TicTacToePlayer
    ) -> Bool
    {
        var _testBoard = board
        _testBoard[position.row][position.column] = .occupied(player)
        return hasWon(board: _testBoard, player: player)
    }
    
    // check if placing a piece creates a fork (2+ winning lines)
    private func createsFork(
        board: [[TicTacToeCellState]],
        position: TicTacToePosition,
        player: TicTacToePlayer
    ) -> Bool
    {
        var _testBoard = board
        _testBoard[position.row][position.column] = .occupied(player)
        
        let _winningLines = countPotentialWinningLines(board: _testBoard, player: player)
        return _winningLines >= 2
    }
    
    // check if move blocks opponent from winning
    private func blocksOpponentWin(
        board: [[TicTacToeCellState]],
        position: TicTacToePosition,
        player: TicTacToePlayer
    ) -> Bool
    {
        let _opponent = (player == .x) ? TicTacToePlayer.o : TicTacToePlayer.x
        return isWinningMove(board: board, position: position, player: _opponent)
    }
    
    // count how many lines could lead to a win for player (lines with 2 pieces and 1 empty)
    private func countPotentialWinningLines(board: [[TicTacToeCellState]], player: TicTacToePlayer) -> Int
    {
        let _size = board.count
        var _count = 0
        
        // check rows
        for _row in 0..<_size
        {
            var _playerCount = 0
            var _emptyCount = 0
            for _col in 0..<_size
            {
                if case .occupied(let _p) = board[_row][_col], _p == player
                {
                    _playerCount += 1
                }
                else if board[_row][_col] == .empty
                {
                    _emptyCount += 1
                }
            }
            if _playerCount == 2 && _emptyCount == 1
            {
                _count += 1
            }
        }
        
        // check columns
        for _col in 0..<_size
        {
            var _playerCount = 0
            var _emptyCount = 0
            for _row in 0..<_size
            {
                if case .occupied(let _p) = board[_row][_col], _p == player
                {
                    _playerCount += 1
                }
                else if board[_row][_col] == .empty
                {
                    _emptyCount += 1
                }
            }
            if _playerCount == 2 && _emptyCount == 1
            {
                _count += 1
            }
        }
        
        // check main diagonal
        var _diagPlayerCount = 0
        var _diagEmptyCount = 0
        for _i in 0..<_size
        {
            if case .occupied(let _p) = board[_i][_i], _p == player
            {
                _diagPlayerCount += 1
            }
            else if board[_i][_i] == .empty
            {
                _diagEmptyCount += 1
            }
        }
        if _diagPlayerCount == 2 && _diagEmptyCount == 1
        {
            _count += 1
        }
        
        // check anti-diagonal
        var _antiDiagPlayerCount = 0
        var _antiDiagEmptyCount = 0
        for _i in 0..<_size
        {
            if case .occupied(let _p) = board[_i][_size - 1 - _i], _p == player
            {
                _antiDiagPlayerCount += 1
            }
            else if board[_i][_size - 1 - _i] == .empty
            {
                _antiDiagEmptyCount += 1
            }
        }
        if _antiDiagPlayerCount == 2 && _antiDiagEmptyCount == 1
        {
            _count += 1
        }
        
        return _count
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
    
    // MARK: - Remediation Filtering
    
    // get cards that need remediation (struggle cards)
    // returns array of (flashcard, flashcardId) tuples
    func getRemediationCards(
        allCards: [(flashcard: Flashcard, flashcardId: Int)],
        sm2Data: [Int: SM2Snapshot]
    ) -> [(flashcard: Flashcard, flashcardId: Int)]
    {
        return allCards.filter { _card in
            guard let _snapshot = sm2Data[_card.flashcardId]
            else
            {
                // new cards (no progress) are not remediation candidates
                return false
            }
            
            // calculate correct rate
            let _correctRate = _snapshot.correctRate
            
            // check if card is due/overdue
            let _isDue = _snapshot.isDue
            
            // check if ease factor is low
            let _lowEase = _snapshot.easeFactor < 2.0
            
            // card needs remediation if any condition is met
            return _correctRate < 0.6 || _isDue || _lowEase
        }
    }
    
    // MARK: - Helper Methods
    
    // parse ISO8601 date string to Date
    private func parseISO8601(_ dateString: String) -> Date?
    {
        let _formatter = ISO8601DateFormatter()
        _formatter.formatOptions =
            [
                .withInternetDateTime,
                .withFractionalSeconds
            ]
        return _formatter.date(from: dateString)
    }
}

