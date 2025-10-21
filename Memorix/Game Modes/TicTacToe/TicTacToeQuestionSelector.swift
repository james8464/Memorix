//
//  TicTacToeQuestionSelector.swift
//  Memorix
//
//  Adaptive question selection using Rasch model and tactical board analysis
//

import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Adaptive question selector for TicTacToe using Rasch probability model
class TTTQuestionSelector {
    
    // MARK: - Flashcard ID Mapping
    
    /// Create mapping from flashcards to their database IDs
    /// Returns dictionary mapping "term|definition" → flashcardId
    func createFlashcardIdMapping(userId: Int, setId: Int, flashcards: [Flashcard]) -> [String: Int] {
        var mapping: [String: Int] = [:]
        
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            print("[TTT][QuestionSelector] Database initialization failed: \(error)")
            return [:]
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            print("[TTT][QuestionSelector] Failed to open database")
            return [:]
        }
        defer { if let db { sqlite3_close(db) } }
        
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        for flashcard in flashcards {
            let term = flashcard.plainTerm
            let definition = flashcard.plainDefinition
            let key = "\(term)|\(definition)"
            
            // Find flashcard ID in database
            let sql = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
            var stmt: OpaquePointer?
            
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, sqlite3_int64(setId))
                sqlite3_bind_text(stmt, 2, (term as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 3, (definition as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                if sqlite3_step(stmt) == SQLITE_ROW {
                    let flashcardId = Int(sqlite3_column_int64(stmt, 0))
                    mapping[key] = flashcardId
                }
                sqlite3_finalize(stmt)
            }
        }
        
        #if DEBUG_TTT
        print("[TTT][QuestionSelector] Created flashcard ID mapping: \(mapping.count) cards")
        #endif
        
        return mapping
    }
    
    /// Get flashcard ID from mapping
    func getFlashcardId(flashcard: Flashcard, mapping: [String: Int]) -> Int? {
        let key = "\(flashcard.plainTerm)|\(flashcard.plainDefinition)"
        return mapping[key]
    }
    
    // MARK: - SM2 Data Prefetching
    
    /// Prefetch all flashcard progress data for the set at game start
    func prefetchFlashcardData(userId: Int, setId: Int) -> [Int: SM2Snapshot] {
        var snapshots: [Int: SM2Snapshot] = [:]
        
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            print("[TTT][QuestionSelector] Database initialization failed: \(error)")
            return [:]
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            print("[TTT][QuestionSelector] Failed to open database")
            return [:]
        }
        defer { if let db { sqlite3_close(db) } }
        
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let sql = """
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
        
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            
            while sqlite3_step(stmt) == SQLITE_ROW {
                let flashcardId = Int(sqlite3_column_int64(stmt, 0))
                
                let nextDueAt: Date?
                if let dueDateText = sqlite3_column_text(stmt, 1) {
                    let dueDateString = String(cString: dueDateText)
                    nextDueAt = parseISO8601(dueDateString)
                } else {
                    nextDueAt = nil
                }
                
                let intervalDays = Int(sqlite3_column_int64(stmt, 2))
                let easeFactor = sqlite3_column_double(stmt, 3)
                let avgDifficulty = sqlite3_column_double(stmt, 4)
                
                let lastReviewedAt: Date?
                if let reviewedText = sqlite3_column_text(stmt, 5) {
                    let reviewedString = String(cString: reviewedText)
                    lastReviewedAt = parseISO8601(reviewedString)
                } else {
                    lastReviewedAt = nil
                }
                
                let totalAttempts = Int(sqlite3_column_int64(stmt, 6))
                let correctAttempts = Int(sqlite3_column_int64(stmt, 7))
                
                let snapshot = SM2Snapshot(
                    flashcardId: flashcardId,
                    nextDueAt: nextDueAt,
                    intervalDays: intervalDays,
                    easeFactor: easeFactor,
                    avgDifficulty: avgDifficulty,
                    lastReviewedAt: lastReviewedAt,
                    totalAttempts: totalAttempts,
                    correctAttempts: correctAttempts
                )
                
                snapshots[flashcardId] = snapshot
            }
            sqlite3_finalize(stmt)
        } else {
            let errMsg = String(cString: sqlite3_errmsg(db))
            print("[TTT][QuestionSelector] Failed to prepare prefetch query: \(errMsg)")
        }
        
        #if DEBUG_TTT
        print("[TTT][QuestionSelector] Prefetched \(snapshots.count) flashcard snapshots for set \(setId)")
        #endif
        
        return snapshots
    }
    
    // MARK: - Rasch Probability Model
    
    /// Calculate predicted probability of success using Rasch model
    /// P(success) = 1 / (1 + exp(-(theta - difficulty)))
    func predictedProbability(theta: Double, difficulty: Double) -> Double {
        let raw = 1.0 / (1.0 + exp(-(theta - difficulty)))
        return max(0.05, min(0.95, raw))  // Clamp to [0.05, 0.95]
    }
    
    // MARK: - Adaptive Flashcard Selection
    
    /// Select the best flashcard based on Rasch model targeting
    /// Returns tuple of (Flashcard, flashcardId)
    func selectFlashcard(
        candidates: [(flashcard: Flashcard, flashcardId: Int)],
        sm2Data: [Int: SM2Snapshot],
        userTheta: Double,
        targetP: Double
    ) -> (flashcard: Flashcard, flashcardId: Int)? {
        
        guard !candidates.isEmpty else { return nil }
        
        var bestCandidate: (flashcard: Flashcard, flashcardId: Int)? = nil
        var smallestDelta = Double.infinity
        var bestPredictedP: Double = 0.0
        
        for candidate in candidates {
            // Get difficulty from SM2 data, default to 2.5 if not found
            let difficulty = sm2Data[candidate.flashcardId]?.avgDifficulty ?? 2.5
            
            // Calculate predicted probability
            let predictedP = predictedProbability(theta: userTheta, difficulty: difficulty)
            
            // Calculate delta from target probability
            let delta = abs(predictedP - targetP)
            
            if delta < smallestDelta {
                smallestDelta = delta
                bestCandidate = candidate
                bestPredictedP = predictedP
            }
        }
        
        // Collect all candidates within 0.01 of smallestDelta (essentially tied)
        // This ensures variety when multiple cards have similar difficulties
        var tiedCandidates: [(flashcard: Flashcard, flashcardId: Int)] = []
        for candidate in candidates {
            let difficulty = sm2Data[candidate.flashcardId]?.avgDifficulty ?? 2.5
            let predictedP = predictedProbability(theta: userTheta, difficulty: difficulty)
            let delta = abs(predictedP - targetP)
            
            if abs(delta - smallestDelta) < 0.01 {  // Within tolerance
                tiedCandidates.append(candidate)
            }
        }
        
        // If multiple tied candidates, pick randomly for variety
        if tiedCandidates.count > 1 {
            bestCandidate = tiedCandidates.randomElement()
            print("🎲 Randomized selection from \(tiedCandidates.count) tied cards")
            if let selected = bestCandidate {
                let difficulty = sm2Data[selected.flashcardId]?.avgDifficulty ?? 2.5
                bestPredictedP = predictedProbability(theta: userTheta, difficulty: difficulty)
            }
        }
        
        #if DEBUG_TTT
        if let selected = bestCandidate {
            let difficulty = sm2Data[selected.flashcardId]?.avgDifficulty ?? 2.5
            print("[TTT][RASCH] card=\(selected.flashcardId) theta=\(String(format: "%.3f", userTheta)) diff=\(String(format: "%.3f", difficulty)) P=\(String(format: "%.3f", bestPredictedP)) targetP=\(String(format: "%.3f", targetP)) delta=\(String(format: "%.3f", smallestDelta))")
        }
        #endif
        
        return bestCandidate
    }
    
    // MARK: - Tactical Board Analysis
    
    /// Calculate tactical score for a board position
    /// Returns 0-3 based on strategic importance
    func calculateTacticalScore(
        board: [[TicTacToeCellState]],
        position: TicTacToePosition,
        player: TicTacToePlayer
    ) -> Int {
        var score = 0
        
        // +3: Move creates immediate win
        if isWinningMove(board: board, position: position, player: player) {
            score = 3
        }
        // +2: Move creates fork (two winning threats)
        else if createsFork(board: board, position: position, player: player) {
            score = 2
        }
        // +1: Move blocks opponent win
        else if blocksOpponentWin(board: board, position: position, player: player) {
            score = 1
        }
        // 0: Neutral move
        
        #if DEBUG_TTT
        print("[TTT][TACTICAL] pos=(\(position.row),\(position.column)) score=\(score)")
        #endif
        
        return score
    }
    
    /// Map tactical score to target probability
    /// Higher tactical difficulty → lower target P (harder questions)
    func tacticalScoreToTargetP(tacticalScore: Int) -> Double {
        switch tacticalScore {
        case 3: return 0.60  // Critical win move: hardest questions
        case 2: return 0.65  // Fork creation: moderately hard
        case 1: return 0.70  // Blocking move: medium
        default: return 0.80 // Neutral: easier
        }
    }
    
    // MARK: - Tactical Helper Methods
    
    /// Check if placing a piece at position would win the game
    private func isWinningMove(
        board: [[TicTacToeCellState]],
        position: TicTacToePosition,
        player: TicTacToePlayer
    ) -> Bool {
        var testBoard = board
        testBoard[position.row][position.column] = .occupied(player)
        return hasWon(board: testBoard, player: player)
    }
    
    /// Check if placing a piece creates a fork (2+ winning lines)
    private func createsFork(
        board: [[TicTacToeCellState]],
        position: TicTacToePosition,
        player: TicTacToePlayer
    ) -> Bool {
        var testBoard = board
        testBoard[position.row][position.column] = .occupied(player)
        
        let winningLines = countPotentialWinningLines(board: testBoard, player: player)
        return winningLines >= 2
    }
    
    /// Check if move blocks opponent from winning
    private func blocksOpponentWin(
        board: [[TicTacToeCellState]],
        position: TicTacToePosition,
        player: TicTacToePlayer
    ) -> Bool {
        let opponent = (player == .x) ? TicTacToePlayer.o : TicTacToePlayer.x
        return isWinningMove(board: board, position: position, player: opponent)
    }
    
    /// Count how many lines could lead to a win for player (lines with 2 pieces and 1 empty)
    private func countPotentialWinningLines(board: [[TicTacToeCellState]], player: TicTacToePlayer) -> Int {
        let size = board.count
        var count = 0
        
        // Check rows
        for row in 0..<size {
            var playerCount = 0
            var emptyCount = 0
            for col in 0..<size {
                if case .occupied(let p) = board[row][col], p == player {
                    playerCount += 1
                } else if board[row][col] == .empty {
                    emptyCount += 1
                }
            }
            if playerCount == 2 && emptyCount == 1 {
                count += 1
            }
        }
        
        // Check columns
        for col in 0..<size {
            var playerCount = 0
            var emptyCount = 0
            for row in 0..<size {
                if case .occupied(let p) = board[row][col], p == player {
                    playerCount += 1
                } else if board[row][col] == .empty {
                    emptyCount += 1
                }
            }
            if playerCount == 2 && emptyCount == 1 {
                count += 1
            }
        }
        
        // Check main diagonal
        var diagPlayerCount = 0
        var diagEmptyCount = 0
        for i in 0..<size {
            if case .occupied(let p) = board[i][i], p == player {
                diagPlayerCount += 1
            } else if board[i][i] == .empty {
                diagEmptyCount += 1
            }
        }
        if diagPlayerCount == 2 && diagEmptyCount == 1 {
            count += 1
        }
        
        // Check anti-diagonal
        var antiDiagPlayerCount = 0
        var antiDiagEmptyCount = 0
        for i in 0..<size {
            if case .occupied(let p) = board[i][size - 1 - i], p == player {
                antiDiagPlayerCount += 1
            } else if board[i][size - 1 - i] == .empty {
                antiDiagEmptyCount += 1
            }
        }
        if antiDiagPlayerCount == 2 && antiDiagEmptyCount == 1 {
            count += 1
        }
        
        return count
    }
    
    /// Check if a player has won
    private func hasWon(board: [[TicTacToeCellState]], player: TicTacToePlayer) -> Bool {
        let size = board.count
        
        // Check rows
        for row in 0..<size {
            if (0..<size).allSatisfy({ col in
                if case .occupied(let p) = board[row][col] {
                    return p == player
                }
                return false
            }) {
                return true
            }
        }
        
        // Check columns
        for col in 0..<size {
            if (0..<size).allSatisfy({ row in
                if case .occupied(let p) = board[row][col] {
                    return p == player
                }
                return false
            }) {
                return true
            }
        }
        
        // Check main diagonal
        if (0..<size).allSatisfy({ i in
            if case .occupied(let p) = board[i][i] {
                return p == player
            }
            return false
        }) {
            return true
        }
        
        // Check anti-diagonal
        if (0..<size).allSatisfy({ i in
            if case .occupied(let p) = board[i][size - 1 - i] {
                return p == player
            }
            return false
        }) {
            return true
        }
        
        return false
    }
    
    // MARK: - Remediation Filtering
    
    /// Get cards that need remediation (struggle cards)
    /// Returns array of (flashcard, flashcardId) tuples
    func getRemediationCards(
        allCards: [(flashcard: Flashcard, flashcardId: Int)],
        sm2Data: [Int: SM2Snapshot]
    ) -> [(flashcard: Flashcard, flashcardId: Int)] {
        return allCards.filter { card in
            guard let snapshot = sm2Data[card.flashcardId] else {
                // New cards (no progress) are not remediation candidates
                return false
            }
            
            // Calculate correct rate
            let correctRate = snapshot.correctRate
            
            // Check if card is due/overdue
            let isDue = snapshot.isDue
            
            // Check if ease factor is low
            let lowEase = snapshot.easeFactor < 2.0
            
            // Card needs remediation if any condition is met
            return correctRate < 0.6 || isDue || lowEase
        }
    }
    
    // MARK: - Helper Methods
    
    /// Parse ISO8601 date string to Date
    private func parseISO8601(_ dateString: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: dateString)
    }
}

