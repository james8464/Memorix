//
//  MemoryLadderLogic.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import Foundation
import SwiftUI
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// MARK: - Memory Ladder Game Logic

extension MemoryLadder {
    
    // MARK: - Game Initialization
    
    func loadGameData() {
        isLoading = true
        
        guard let username = UserSession.currentUsername else {
            isLoading = false
            return
        }
        
        guard let root = UserSession.getCurrentUserRoot() else {
            isLoading = false
            return
        }
        
        guard let setURL = AllDecksActions.findSetFileURL(named: set.name, under: root) else {
            isLoading = false
            return
        }
        
        DispatchQueue.global(qos: .userInitiated).async {
            // Load cards
            let cards = MarkupParser.loadFlashcardsFromJSON(fileURL: setURL)
            
            // Start session tracking
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
            defer { if let db { sqlite3_close(db) } }
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
            if let userId = dbUserId(for: username, db: db) {
                var setId: Int64 = 0
                var stmt: OpaquePointer?
                let setSQL = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
                if sqlite3_prepare_v2(db, setSQL, -1, &stmt, nil) == SQLITE_OK {
                    sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
                    sqlite3_bind_text(stmt, 2, (setURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
                    if sqlite3_step(stmt) == SQLITE_ROW {
                        setId = sqlite3_column_int64(stmt, 0)
                    }
                    sqlite3_finalize(stmt)
                }
                
                if setId != 0 {
                    GameSessionTracker.shared.startSession(
                        userId: userId,
                        setId: Int(setId),
                        mode: .memoryLadder
                    )
                    DispatchQueue.main.async {
                        self.sessionStarted = true
                        self.sessionUserId = userId
                        self.sessionSetId = Int(setId)
                        self.sessionEnded = false
                    }
                }
            }
            
            DispatchQueue.main.async {
                self.availableCards = cards
                self.isLoading = false
            }
        }
    }
    
    // MARK: - Game Flow
    
    func startGame() {
        gameStarted = true
        generateNewBatch()
    }
    
    func generateNewBatch() {
        let level = currentLevelData
        let batchSize = min(level.batchSize, availableCards.count)
        
        // Select cards based on difficulty and user progress
        var selectedCards: [Flashcard] = []
        var remainingCards = availableCards
        
        for _ in 0..<batchSize {
            if let randomCard = remainingCards.randomElement() {
                selectedCards.append(randomCard)
                remainingCards.removeAll { $0.term == randomCard.term }
            }
        }
        
        currentBatch = selectedCards.map { 
            LadderCard(flashcard: $0, difficulty: level.difficulty) 
        }
        currentCardIndex = 0
        showingFront = true
        userAnswer = ""
        timeRemaining = level.timeLimit
        startTimer()
    }
    
    // MARK: - Timer Management
    
    func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            if timeRemaining > 0 {
                timeRemaining -= 0.1
            } else {
                // Time's up - auto-submit as incorrect
                submitAnswer(isCorrect: false)
            }
        }
    }
    
    // MARK: - Answer Submission
    
    func submitAnswer(isCorrect: Bool? = nil) {
        guard let card = currentCard else { return }
        
        timer?.invalidate()
        
        let responseTime = Date().timeIntervalSince(card.startTime)
        let correct = isCorrect ?? (userAnswer.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) == 
                                   card.flashcard.definition.lowercased().trimmingCharacters(in: .whitespacesAndNewlines))
        
        // Update card with result
        if let index = currentBatch.firstIndex(where: { $0.flashcard.term == card.flashcard.term }) {
            currentBatch[index].responseTime = responseTime
            currentBatch[index].isCorrect = correct
        }
        
        // Update round score
        updateRoundScore()
        
        // Move to next card or end round
        if currentCardIndex < currentBatch.count - 1 {
            currentCardIndex += 1
            showingFront = true
            userAnswer = ""
            timeRemaining = currentLevelData.timeLimit
            startTimer()
        } else {
            endRound()
        }
    }
    
    // MARK: - Scoring and Progression
    
    func updateRoundScore() {
        let correctCount = currentBatch.filter { $0.isCorrect == true }.count
        let totalCount = currentBatch.count
        roundScore = totalCount > 0 ? Double(correctCount) / Double(totalCount) : 0.0
    }
    
    func endRound() {
        updateRoundScore()
        
        // Determine round result based on score
        if roundScore >= 0.8 {
            roundResult = .promote
        } else if roundScore >= 0.6 {
            roundResult = .hold
        } else {
            roundResult = .demote
        }
        
        // Update ladder position
        switch roundResult {
        case .promote:
            if currentLevel < LadderLevel.levels.count {
                currentLevel += 1
            }
        case .demote:
            if currentLevel > 1 {
                currentLevel -= 1
            }
        case .hold:
            break
        case .none:
            break
        }
        
        // Save results to database
        saveRoundResults()
        
        // Show results sheet immediately
        showResults = true
    }
    
    // MARK: - Database Operations
    
    func saveRoundResults() {
        guard let userId = sessionUserId,
              let setId = sessionSetId else { return }
        
        DispatchQueue.global(qos: .background).async {
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
            defer { if let db { sqlite3_close(db) } }
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
            // Save each card result
            for card in currentBatch {
                if let isCorrect = card.isCorrect,
                   let _ = card.responseTime {
                    
                    // Find flashcard ID
                    var flashcardId: Int64 = 0
                    var stmt: OpaquePointer?
                    let findSQL = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
                    if sqlite3_prepare_v2(db, findSQL, -1, &stmt, nil) == SQLITE_OK {
                        sqlite3_bind_int64(stmt, 1, sqlite3_int64(setId))
                        sqlite3_bind_text(stmt, 2, (card.flashcard.term as NSString).utf8String, -1, SQLITE_TRANSIENT)
                        sqlite3_bind_text(stmt, 3, (card.flashcard.definition as NSString).utf8String, -1, SQLITE_TRANSIENT)
                        if sqlite3_step(stmt) == SQLITE_ROW {
                            flashcardId = sqlite3_column_int64(stmt, 0)
                        }
                        sqlite3_finalize(stmt)
                    }
                    
                    if flashcardId != 0 {
                        // Update SM2 scheduler
                        let score = isCorrect ? Score.good : Score.blackout
                        let evaluation = Evaluation(score: score, lateness: 0)
                        SM2Scheduler().updateProgress(
                            for: Int(flashcardId),
                            userId: userId,
                            evaluation: evaluation
                        )
                    }
                }
            }
        }
    }
    
    // MARK: - Game State Management
    
    func endGame() {
        gameEnded = true
        timer?.invalidate()
        endSession()
    }
    
    func resetGame() {
        currentLevel = 1
        currentBatch = []
        currentCardIndex = 0
        showingFront = true
        timeRemaining = 0
        gameStarted = false
        gameEnded = false
        userAnswer = ""
        showAnswer = false
        isCorrect = false
        roundScore = 0.0
        showRoundResult = false
        roundResult = .hold
        timer?.invalidate()
    }
    
    func endSession() {
        if sessionStarted && !sessionEnded {
            GameSessionTracker.shared.endSession(
                userId: sessionUserId ?? 0,
                setId: sessionSetId ?? 0,
                mode: .memoryLadder
            )
            sessionEnded = true
        }
    }
}

// MARK: - Helper Functions

func dbUserId(for username: String, db: OpaquePointer?) -> Int? {
    var stmt: OpaquePointer?
    let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
    if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
        sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if sqlite3_step(stmt) == SQLITE_ROW {
            let userId = Int(sqlite3_column_int64(stmt, 0))
            sqlite3_finalize(stmt)
            return userId
        }
        sqlite3_finalize(stmt)
    }
    return nil
}
