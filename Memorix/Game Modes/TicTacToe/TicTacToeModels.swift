//
//  TicTacToeModels.swift
//  Memorix
//
//  Advanced AI and adaptive learning data models for TicTacToe
//

import Foundation

// MARK: - Move Tracking

/// Represents a single move in a TicTacToe game with associated flashcard question data
struct TTTMove {
    let position: TicTacToePosition
    let flashcardId: Int?
    let isCorrect: Bool?
    let responseTime: TimeInterval?
    let tacticalScore: Int
    let predictedP: Double?
    let targetP: Double
    let timestamp: Date
    
    init(
        position: TicTacToePosition,
        flashcardId: Int? = nil,
        isCorrect: Bool? = nil,
        responseTime: TimeInterval? = nil,
        tacticalScore: Int = 0,
        predictedP: Double? = nil,
        targetP: Double = 0.7,
        timestamp: Date = Date()
    ) {
        self.position = position
        self.flashcardId = flashcardId
        self.isCorrect = isCorrect
        self.responseTime = responseTime
        self.tacticalScore = tacticalScore
        self.predictedP = predictedP
        self.targetP = targetP
        self.timestamp = timestamp
    }
}

// MARK: - Game Statistics

/// Tracks aggregated statistics for a single TicTacToe game
struct TTTGameStats {
    var totalMoves: Int
    var correctAnswers: Int
    var totalQuestionTime: TimeInterval
    var remediationRequiredCount: Int
    
    var humanAccuracy: Double {
        guard totalMoves > 0 else { return 0.0 }
        return Double(correctAnswers) / Double(totalMoves)
    }
    
    var avgQuestionTime: Double {
        guard totalMoves > 0 else { return 0.0 }
        return totalQuestionTime / Double(totalMoves)
    }
    
    init(
        totalMoves: Int = 0,
        correctAnswers: Int = 0,
        totalQuestionTime: TimeInterval = 0.0,
        remediationRequiredCount: Int = 0
    ) {
        self.totalMoves = totalMoves
        self.correctAnswers = correctAnswers
        self.totalQuestionTime = totalQuestionTime
        self.remediationRequiredCount = remediationRequiredCount
    }
    
    mutating func recordMove(isCorrect: Bool, responseTime: TimeInterval, wasRemediation: Bool) {
        totalMoves += 1
        if isCorrect {
            correctAnswers += 1
        }
        totalQuestionTime += responseTime
        if wasRemediation {
            remediationRequiredCount += 1
        }
    }
}

// MARK: - AI Configuration

/// Configuration for the TicTacToe AI engine
struct TTTAIConfig {
    let depth: Int
    let tau: Double  // Temperature parameter for move selection randomness
    let useAlphaBeta: Bool
    
    init(depth: Int, tau: Double, useAlphaBeta: Bool = true) {
        self.depth = depth
        self.tau = tau
        self.useAlphaBeta = useAlphaBeta
    }
    
    /// Create AI config based on user's ability (theta)
    static func adaptive(userTheta: Double) -> TTTAIConfig {
        let depth = selectDepth(for: userTheta)
        let tau = selectTau(for: userTheta)
        return TTTAIConfig(depth: depth, tau: tau, useAlphaBeta: true)
    }
    
    /// Map user theta to AI search depth
    /// userTheta range: -3.0 to +3.0
    /// Depth range: 2-3 (beginners) → 6-7 (experts)
    private static func selectDepth(for theta: Double) -> Int {
        if theta < -1.5 { return 2 }
        else if theta < -0.5 { return 3 }
        else if theta < 0.5 { return 4 }
        else if theta < 1.5 { return 5 }
        else if theta < 2.5 { return 6 }
        else { return 7 }
    }
    
    /// Map user theta to temperature (randomness)
    /// Lower tau → more deterministic (harder for user)
    /// Higher tau → more random (easier for user)
    private static func selectTau(for theta: Double) -> Double {
        if theta < -1.5 { return 0.8 }       // Beginners: high randomness
        else if theta < -0.5 { return 0.7 }
        else if theta < 0.5 { return 0.5 }   // Intermediate
        else if theta < 1.5 { return 0.3 }
        else if theta < 2.5 { return 0.2 }
        else { return 0.1 }                  // Experts: near-optimal play
    }
}

// MARK: - SM2 Snapshot

/// Snapshot of SM2 scheduler data for a flashcard at game start
struct SM2Snapshot {
    let flashcardId: Int
    let nextDueAt: Date?
    let intervalDays: Int
    let easeFactor: Double
    let avgDifficulty: Double
    let lastReviewedAt: Date?
    let totalAttempts: Int
    let correctAttempts: Int
    
    var correctRate: Double {
        guard totalAttempts > 0 else { return 0.0 }
        return Double(correctAttempts) / Double(totalAttempts)
    }
    
    var isDue: Bool {
        guard let dueDate = nextDueAt else { return true }
        return dueDate <= Date()
    }
}

// MARK: - Transposition Table Entry

/// Cache entry for minimax transposition table
struct TranspositionEntry {
    let score: Double
    let depth: Int
    let timestamp: Date
    
    init(score: Double, depth: Int) {
        self.score = score
        self.depth = depth
        self.timestamp = Date()
    }
}

