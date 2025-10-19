//
//  MemoryLadderModels.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import Foundation
import SwiftUI

// MARK: - Memory Ladder Game Models

/// Represents a level on the memory ladder
struct LadderLevel: Identifiable {
    let id: Int
    let name: String
    let difficulty: Double
    let timeLimit: TimeInterval
    let batchSize: Int
    
    static let levels: [LadderLevel] = [
        LadderLevel(id: 1, name: "Beginner", difficulty: 0.3, timeLimit: 20.0, batchSize: 5),
        LadderLevel(id: 2, name: "Novice", difficulty: 0.4, timeLimit: 17.0, batchSize: 6),
        LadderLevel(id: 3, name: "Apprentice", difficulty: 0.5, timeLimit: 14.0, batchSize: 7),
        LadderLevel(id: 4, name: "Intermediate", difficulty: 0.6, timeLimit: 11.0, batchSize: 8),
        LadderLevel(id: 5, name: "Advanced", difficulty: 0.7, timeLimit: 8.0, batchSize: 9),
        LadderLevel(id: 6, name: "Expert", difficulty: 0.8, timeLimit: 6.5, batchSize: 10),
        LadderLevel(id: 7, name: "Master", difficulty: 0.9, timeLimit: 5.5, batchSize: 12),
        LadderLevel(id: 8, name: "Grandmaster", difficulty: 1.0, timeLimit: 5.0, batchSize: 15)
    ]
}

/// Represents a card in the current batch with timing and scoring info
struct LadderCard {
    let flashcard: Flashcard
    let startTime: Date
    var responseTime: TimeInterval?
    var isCorrect: Bool?
    var difficulty: Double
    
    init(flashcard: Flashcard, difficulty: Double) {
        self.flashcard = flashcard
        self.startTime = Date()
        self.difficulty = difficulty
    }
}

/// Result of a round evaluation
enum RoundResult {
    case promote    // Move up one level
    case hold       // Stay at current level
    case demote     // Move down one level
}
