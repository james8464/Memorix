// humanised

import Foundation
import SQLite

// uses Rasch model for adaptive question selection
class TTTQuestionSelector
{
    func createFlashcardIdMapping(userId: Int, setId: Int, flashcards: [Flashcard]) -> [String: Int]
    {
        var _mapping: [String: Int] = [:]
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
            let db = try Connection(DatabaseManager.databaseURL.path)
            try db.run("PRAGMA foreign_keys = ON;")
            let sql = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
            for _flashcard in flashcards
            {
                let _term = _flashcard.plainTerm
                let _definition = _flashcard.plainDefinition
                let _key = "\(_term)|\(_definition)"
                do {
                    let stmt = try db.prepare(sql, setId, _term, _definition)
                    if let row = stmt.makeIterator().next(), let id64 = row[0] as? Int64 {
                        _mapping[_key] = Int(id64)
                    }
                } catch {
                    print("[TTT][QuestionSelector] Error fetching flashcard id: \(error)")
                    // Return what we have so far
                    return _mapping
                }
            }
        }
        catch
        {
            print("[TTT][QuestionSelector] Database initialization failed: \(error)")
            return [:]
        }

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
            let db = try Connection(DatabaseManager.databaseURL.path)
            try db.run("PRAGMA foreign_keys = ON;")

            // get all flashcard IDs for this set
            var _flashcardIds: [Int64] = []
            let _getFlashcardIdsSQL = "SELECT id FROM flashcards WHERE set_id=?;"
            do {
                for row in try db.prepare(_getFlashcardIdsSQL, setId) {
                    if let id64 = row[0] as? Int64 {
                        _flashcardIds.append(id64)
                    }
                }
            } catch {
                print("[TTT][QuestionSelector] Error fetching flashcard ids: \(error)")
                return _snapshots
            }

            // get progress for each flashcard
            let _getProgressSQL = "SELECT next_due_at, interval_days, ease_factor, avg_difficulty, last_reviewed_at, total_attempts, correct_attempts FROM flashcard_progress WHERE flashcard_id=? AND user_id=? LIMIT 1;"
            for _flashcardId in _flashcardIds
            {
                do {
                    let stmt = try db.prepare(_getProgressSQL, _flashcardId, Int64(userId))
                    if let row = stmt.makeIterator().next() {
                        let _flashcardIdInt = Int(_flashcardId)
                        // next_due_at
                        var _nextDueAt: Date? = nil
                        if let val = row[0] as? String {
                            _nextDueAt = parseISO8601(val)
                        }
                        // interval_days
                        var _intervalDays = 0
                        if let v = row[1] as? Int64 {
                            _intervalDays = Int(v)
                        } else if let v = row[1] as? Int {
                            _intervalDays = v
                        }
                        // ease_factor
                        var _easeFactor = 2.5
                        if let v = row[2] as? Double {
                            _easeFactor = v
                        } else if let v = row[2] as? Int64 {
                            _easeFactor = Double(v)
                        }
                        // avg_difficulty
                        var _avgDifficulty = 2.5
                        if let v = row[3] as? Double {
                            _avgDifficulty = v
                        } else if let v = row[3] as? Int64 {
                            _avgDifficulty = Double(v)
                        }
                        // last_reviewed_at
                        var _lastReviewedAt: Date? = nil
                        if let val = row[4] as? String {
                            _lastReviewedAt = parseISO8601(val)
                        }
                        // total_attempts
                        var _totalAttempts = 0
                        if let v = row[5] as? Int64 {
                            _totalAttempts = Int(v)
                        } else if let v = row[5] as? Int {
                            _totalAttempts = v
                        }
                        // correct_attempts
                        var _correctAttempts = 0
                        if let v = row[6] as? Int64 {
                            _correctAttempts = Int(v)
                        } else if let v = row[6] as? Int {
                            _correctAttempts = v
                        }
                        let _snapshot = SM2Snapshot(
                            flashcardId: _flashcardIdInt,
                            nextDueAt: _nextDueAt,
                            intervalDays: _intervalDays,
                            easeFactor: _easeFactor,
                            avgDifficulty: _avgDifficulty,
                            lastReviewedAt: _lastReviewedAt,
                            totalAttempts: _totalAttempts,
                            correctAttempts: _correctAttempts
                        )
                        _snapshots[_flashcardIdInt] = _snapshot
                    }
                } catch {
                    print("[TTT][QuestionSelector] Error fetching flashcard progress: \(error)")
                    // Return what we have so far
                    return _snapshots
                }
            }
        }
        catch
        {
            print("[TTT][QuestionSelector] Database initialization failed: \(error)")
            return [:]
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

