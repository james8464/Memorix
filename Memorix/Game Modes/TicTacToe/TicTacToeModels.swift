import Foundation
import SwiftUI

// MARK: - Core Game Models

enum TicTacToePlayer: String, CaseIterable
{
    case x = "X"
    case o = "O"
    
    var color: SwiftUI.Color
    {
        switch self
        {
        case .x:
            return AppColors.tttXColor
            
        case .o:
            return AppColors.tttOColor
        }
    }
    
    var indicatorColor: SwiftUI.Color
    {
        switch self
        {
        case .x:
            return AppColors.tttPlayerX
            
        case .o:
            return AppColors.tttPlayerO
        }
    }
}

struct TicTacToePosition: Equatable
{
    let row: Int
    let column: Int
    
    init(_ row: Int, _ column: Int)
    {
        self.row = row
        self.column = column
    }
}

enum TicTacToeCellState: Equatable
{
    case empty
    case occupied(TicTacToePlayer)
}

enum TicTacToeGameState: Equatable
{
    case playing
    case won(TicTacToePlayer, [TicTacToePosition])
    case draw
}

// MARK: - Game Move Models

struct TTTMove
{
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

struct TTTGameStats
{
    var totalMoves: Int
    var correctAnswers: Int
    var totalQuestionTime: TimeInterval
    var remediationRequiredCount: Int
    
    var humanAccuracy: Double
    {
        guard totalMoves > 0
        else
        {
            return 0.0
        }
        return Double(correctAnswers) / Double(totalMoves)
    }
    
    var avgQuestionTime: Double
    {
        guard totalMoves > 0
        else
        {
            return 0.0
        }
        return totalQuestionTime / Double(totalMoves)
    }
    
    init(totalMoves: Int = 0, correctAnswers: Int = 0, totalQuestionTime: TimeInterval = 0.0, remediationRequiredCount: Int = 0) {
        self.totalMoves = totalMoves
        self.correctAnswers = correctAnswers
        self.totalQuestionTime = totalQuestionTime
        self.remediationRequiredCount = remediationRequiredCount
    }
    
    mutating func recordMove(isCorrect: Bool, responseTime: TimeInterval, wasRemediation: Bool)
    {
        totalMoves += 1
        if isCorrect
        {
            correctAnswers += 1
        }
        totalQuestionTime += responseTime
        if wasRemediation
        {
            remediationRequiredCount += 1
        }
    }
}

// MARK: - AI Configuration

// ai configuration for tictactoe
struct TTTAIConfig
{
    let depth: Int
    let tau: Double  // Temperature parameter for move selection randomness
    let useAlphaBeta: Bool
    
    init(depth: Int, tau: Double, useAlphaBeta: Bool = true) {
        self.depth = depth
        self.tau = tau
        self.useAlphaBeta = useAlphaBeta
    }
    
    // create ai config based on user ability
    static func adaptive(userTheta: Double) -> TTTAIConfig
    {
        let _depth = selectDepth(for: userTheta)
        let _tau = selectTau(for: userTheta)
        return TTTAIConfig(depth: _depth, tau: _tau, useAlphaBeta: true)
    }
    
    // map user theta to ai search depth
    private static func selectDepth(for theta: Double) -> Int
    {
        if theta < -1.5
        {
            return 2
        }
        else if theta < -0.5
        {
            return 3
        }
        else if theta < 0.5
        {
            return 4
        }
        else if theta < 1.5
        {
            return 5
        }
        else if theta < 2.5
        {
            return 6
        }
        else
        {
            return 7
        }
    }
    
    // map user theta to temperature
    private static func selectTau(for theta: Double) -> Double
    {
        if theta < -1.5
        {
            return 0.8
        }
        else if theta < -0.5
        {
            return 0.7
        }
        else if theta < 0.5
        {
            return 0.5
        }
        else if theta < 1.5
        {
            return 0.3
        }
        else if theta < 2.5
        {
            return 0.2
        }
        else
        {
            return 0.1
        }
    }
}

// MARK: - SM2 Snapshot

// snapshot of sm2 scheduler data for flashcard at game start
struct SM2Snapshot
{
    let flashcardId: Int
    let nextDueAt: Date?
    let intervalDays: Int
    let easeFactor: Double
    let avgDifficulty: Double
    let lastReviewedAt: Date?
    let totalAttempts: Int
    let correctAttempts: Int
    
    var correctRate: Double
    {
        guard totalAttempts > 0
        else
        {
            return 0.0
        }
        return Double(correctAttempts) / Double(totalAttempts)
    }
    
    var isDue: Bool
    {
        guard let _dueDate = nextDueAt
        else
        {
            return true
        }
        return _dueDate <= Date()
    }
}

// MARK: - Transposition Table Entry

// cache entry for minimax transposition table
struct TranspositionEntry
{
    let score: Double
    let depth: Int
    let timestamp: Date
    
    init(score: Double, depth: Int) {
        self.score = score
        self.depth = depth
        self.timestamp = Date()
    }
}

