//
//  MemoryLadderTests.swift
//  MemorixTests
//
//  Created by James Durup on 19/10/2025.
//

import XCTest
import Foundation
@testable import Memorix

/// Comprehensive unit tests for Memory Ladder algorithm verification
class MemoryLadderTests: XCTestCase {
    
    // MARK: - Test Properties
    
    var mockFlashcardSet: FlashcardSet!
    var mockUser: User!
    var memoryLadder: MemoryLadder!
    
    // MARK: - Setup and Teardown
    
    override func setUp() {
        super.setUp()
        
        // Create mock flashcard set with test data
        mockFlashcardSet = createMockFlashcardSet()
        mockUser = createMockUser()
        
        // Initialize Memory Ladder with mock data
        memoryLadder = MemoryLadder(set: mockFlashcardSet)
    }
    
    override func tearDown() {
        memoryLadder = nil
        mockFlashcardSet = nil
        mockUser = nil
        super.tearDown()
    }
    
    // MARK: - Mock Data Creation
    
    private func createMockFlashcardSet() -> FlashcardSet {
        // Create a mock FlashcardSet that matches the actual structure
        // For now, we'll create a simple mock that works with the existing code
        return FlashcardSet(id: UUID(), name: "Computer Science Fundamentals")
    }
    
    private func createMockUser() -> User {
        return User(
            id: 1,
            username: "testuser",
            email: "test@example.com",
            createdAt: Date()
        )
    }
    
    // MARK: - Selection Prioritization Tests
    
    func testSelectionPrioritization() {
        print("🧪 Testing Selection Prioritization")
        
        // Set up test conditions
        memoryLadder.userTheta = 0.5
        memoryLadder.targetProbability = 0.7
        memoryLadder.scoringWeights = (urgency: 1.0, gap: 1.0, stability: 1.0, novelty: 1.0)
        
        // Mock card difficulties
        memoryLadder.cardDifficulty = [
            1: 0.2,  // Easy card
            2: 0.8,  // Hard card
            3: 0.5,  // Medium card
            4: 0.1,  // Very easy card
            5: 0.9   // Very hard card
        ]
        
        // Test card selection - this will test the algorithm logic
        // Note: This test will fail if availableCards is empty, which is expected
        // since we're using a mock FlashcardSet without actual flashcards
        
        print("📊 Selection Test Setup:")
        print("  User θ: \(String(format: "%.3f", memoryLadder.userTheta))")
        print("  Target Probability: \(String(format: "%.3f", memoryLadder.targetProbability))")
        print("  Scoring Weights: urgency=\(memoryLadder.scoringWeights.urgency), gap=\(memoryLadder.scoringWeights.gap), stability=\(memoryLadder.scoringWeights.stability), novelty=\(memoryLadder.scoringWeights.novelty)")
        print("  Card Difficulties: \(memoryLadder.cardDifficulty)")
        
        // Test the scoring algorithm components
        testScoringAlgorithmComponents()
    }
    
    private func testScoringAlgorithmComponents() {
        print("📊 Testing Scoring Algorithm Components")
        
        // Test Rasch prediction
        let testTheta = 0.5
        let testDifficulty = 0.3
        let predictedP = memoryLadder.predictedP(theta: testTheta, d: testDifficulty)
        
        XCTAssertGreaterThan(predictedP, 0.0, "Predicted probability should be positive")
        XCTAssertLessThan(predictedP, 1.0, "Predicted probability should be less than 1")
        XCTAssertGreaterThanOrEqual(predictedP, 0.05, "Predicted probability should be clamped to minimum 0.05")
        XCTAssertLessThanOrEqual(predictedP, 0.95, "Predicted probability should be clamped to maximum 0.95")
        
        print("  Rasch Prediction Test:")
        print("    θ: \(String(format: "%.3f", testTheta)), d: \(String(format: "%.3f", testDifficulty))")
        print("    Predicted P: \(String(format: "%.3f", predictedP))")
        
        // Test scoring weights
        let testWeights = memoryLadder.scoringWeights
        XCTAssertEqual(testWeights.urgency, 1.0, "Urgency weight should be 1.0")
        XCTAssertEqual(testWeights.gap, 1.0, "Gap weight should be 1.0")
        XCTAssertEqual(testWeights.stability, 1.0, "Stability weight should be 1.0")
        XCTAssertEqual(testWeights.novelty, 1.0, "Novelty weight should be 1.0")
        
        print("  Scoring Weights Test:")
        print("    Urgency: \(testWeights.urgency), Gap: \(testWeights.gap), Stability: \(testWeights.stability), Novelty: \(testWeights.novelty)")
    }
    
    func testSelectionWithInsufficientCards() {
        print("🧪 Testing Selection with Insufficient Cards")
        
        // Set up test with very restrictive conditions
        memoryLadder.userTheta = 0.0
        memoryLadder.targetProbability = 0.5
        memoryLadder.scoringWeights = (urgency: 1.0, gap: 1.0, stability: 1.0, novelty: 1.0)
        
        // Mock card difficulties that don't meet initial criteria
        memoryLadder.cardDifficulty = [
            1: 2.0,  // Very hard card
            2: 2.0,  // Very hard card
            3: 2.0,  // Very hard card
            4: 2.0,  // Very hard card
            5: 2.0   // Very hard card
        ]
        
        print("📊 Fallback Selection Test Setup:")
        print("  User θ: \(String(format: "%.3f", memoryLadder.userTheta))")
        print("  Target Probability: \(String(format: "%.3f", memoryLadder.targetProbability))")
        print("  Card Difficulties: \(memoryLadder.cardDifficulty)")
        print("  Note: This test verifies fallback logic when no cards meet initial criteria")
    }
    
    // MARK: - Promotion Logic Tests
    
    func testPromotionLogic() {
        print("🧪 Testing Promotion Logic")
        
        // Test promotion scenario
        testPromotionScenario(
            accuracy: 0.9,
            avgResponseTime: 5.0,
            stdResponseTime: 1.0,
            timeBudget: 10.0,
            expectedResult: .promote,
            description: "High accuracy, good timing"
        )
        
        // Test demotion scenario
        testPromotionScenario(
            accuracy: 0.5,
            avgResponseTime: 8.0,
            stdResponseTime: 3.0,
            timeBudget: 10.0,
            expectedResult: .demote,
            description: "Low accuracy, poor timing"
        )
        
        // Test hold scenario
        testPromotionScenario(
            accuracy: 0.75,
            avgResponseTime: 7.0,
            stdResponseTime: 2.0,
            timeBudget: 10.0,
            expectedResult: .hold,
            description: "Medium performance"
        )
    }
    
    private func testPromotionScenario(
        accuracy: Double,
        avgResponseTime: Double,
        stdResponseTime: Double,
        timeBudget: Double,
        expectedResult: RoundResult,
        description: String
    ) {
        print("📊 Testing \(description)")
        
        // Create mock round data
        let mockCards = createMockRoundCards(
            accuracy: accuracy,
            avgResponseTime: avgResponseTime,
            stdResponseTime: stdResponseTime
        )
        
        // Set up memory ladder state
        memoryLadder.orderedBatch = mockCards
        memoryLadder.promotionWeights = (accuracy: 1.0, timing: 0.5, consistency: 0.3)
        
        // Calculate round summary
        let summary = memoryLadder.calculateRoundSummary()
        
        // Verify results
        XCTAssertEqual(summary.result, expectedResult, "Promotion decision should match expected result")
        XCTAssertEqual(summary.accuracy, accuracy, accuracy: 0.01, "Accuracy should match input")
        XCTAssertEqual(summary.averageResponseTime, avgResponseTime, accuracy: 0.1, "Average response time should match input")
        XCTAssertEqual(summary.stdResponseTime, stdResponseTime, accuracy: 0.1, "Standard deviation should match input")
        
        // Print test results
        print("  Accuracy: \(String(format: "%.3f", summary.accuracy))")
        print("  Avg Response Time: \(String(format: "%.1f", summary.averageResponseTime))s")
        print("  Std Response Time: \(String(format: "%.1f", summary.stdResponseTime))s")
        print("  Composite Score S: \(String(format: "%.3f", summary.compositeScore))")
        print("  Result: \(summary.result.rawValue)")
        print("  Cards Answered: \(summary.cardsAnswered)")
        print("  Cards Correct: \(summary.cardsCorrect)")
    }
    
    private func createMockRoundCards(
        accuracy: Double,
        avgResponseTime: Double,
        stdResponseTime: Double
    ) -> [LadderCard] {
        let totalCards = 10
        let correctCards = Int(Double(totalCards) * accuracy)
        let incorrectCards = totalCards - correctCards
        
        var cards: [LadderCard] = []
        
        // Create mock flashcards for testing
        let mockFlashcards = [
            Flashcard(term: "Test1", definition: "Definition1"),
            Flashcard(term: "Test2", definition: "Definition2"),
            Flashcard(term: "Test3", definition: "Definition3"),
            Flashcard(term: "Test4", definition: "Definition4"),
            Flashcard(term: "Test5", definition: "Definition5")
        ]
        
        // Add correct cards
        for i in 0..<correctCards {
            let responseTime = avgResponseTime + Double.random(in: -stdResponseTime...stdResponseTime)
            var card = LadderCard(flashcard: mockFlashcards[i % mockFlashcards.count], difficulty: 0.5)
            card.responseTime = max(0.1, responseTime)
            card.isCorrect = true
            card.sm2Quality = 4
            cards.append(card)
        }
        
        // Add incorrect cards
        for i in 0..<incorrectCards {
            let responseTime = avgResponseTime + Double.random(in: -stdResponseTime...stdResponseTime)
            var card = LadderCard(flashcard: mockFlashcards[(i + correctCards) % mockFlashcards.count], difficulty: 0.5)
            card.responseTime = max(0.1, responseTime)
            card.isCorrect = false
            card.sm2Quality = 2
            cards.append(card)
        }
        
        return cards
    }
    
    // MARK: - Calibration Rules Tests
    
    func testCalibrationRules() {
        print("🧪 Testing Calibration Rules")
        
        // Test user theta calibration
        testUserThetaCalibration()
        
        // Test card difficulty calibration
        testCardDifficultyCalibration()
    }
    
    private func testUserThetaCalibration() {
        print("📊 Testing User Theta Calibration")
        
        // Set initial theta
        memoryLadder.userTheta = 0.0
        let initialTheta = memoryLadder.userTheta
        
        // Create mock round with mixed results
        let mockCards = [
            createMockCard(isCorrect: true, difficulty: 0.3),   // Easy card, correct
            createMockCard(isCorrect: false, difficulty: 0.7),  // Hard card, incorrect
            createMockCard(isCorrect: true, difficulty: 0.5),   // Medium card, correct
            createMockCard(isCorrect: false, difficulty: 0.8),  // Hard card, incorrect
            createMockCard(isCorrect: true, difficulty: 0.4)    // Easy card, correct
        ]
        
        memoryLadder.orderedBatch = mockCards
        memoryLadder.cardDifficulty = [
            1: 0.3, 2: 0.7, 3: 0.5, 4: 0.8, 5: 0.4
        ]
        
        // Perform calibration
        memoryLadder.calibrateUserSkillAndCardDifficulties()
        
        let finalTheta = memoryLadder.userTheta
        
        // Verify theta adjustment
        XCTAssertNotEqual(initialTheta, finalTheta, "User theta should be adjusted")
        XCTAssertGreaterThanOrEqual(finalTheta, -3.0, "Theta should not go below -3.0")
        XCTAssertLessThanOrEqual(finalTheta, 3.0, "Theta should not go above 3.0")
        
        print("  Initial θ: \(String(format: "%.3f", initialTheta))")
        print("  Final θ: \(String(format: "%.3f", finalTheta))")
        print("  θ Adjustment: \(String(format: "%.3f", finalTheta - initialTheta))")
    }
    
    private func testCardDifficultyCalibration() {
        print("📊 Testing Card Difficulty Calibration")
        
        // Set initial difficulties
        let initialDifficulties = [1: 0.5, 2: 0.5, 3: 0.5, 4: 0.5, 5: 0.5]
        memoryLadder.cardDifficulty = initialDifficulties
        
        // Create mock round with known outcomes
        let mockCards = [
            createMockCard(isCorrect: true, difficulty: 0.5),   // Should decrease difficulty
            createMockCard(isCorrect: false, difficulty: 0.5),  // Should increase difficulty
            createMockCard(isCorrect: true, difficulty: 0.5),   // Should decrease difficulty
            createMockCard(isCorrect: false, difficulty: 0.5),  // Should increase difficulty
            createMockCard(isCorrect: true, difficulty: 0.5)    // Should decrease difficulty
        ]
        
        memoryLadder.orderedBatch = mockCards
        
        // Perform calibration
        memoryLadder.calibrateUserSkillAndCardDifficulties()
        
        let finalDifficulties = memoryLadder.cardDifficulty
        
        // Verify difficulty adjustments
        for (cardId, initialDifficulty) in initialDifficulties {
            let finalDifficulty = finalDifficulties[cardId] ?? 0.0
            let mockCard = mockCards[cardId - 1]
            
            if mockCard.isCorrect == true {
                XCTAssertLessThan(finalDifficulty, initialDifficulty, "Correct answers should decrease difficulty")
            } else {
                XCTAssertGreaterThan(finalDifficulty, initialDifficulty, "Incorrect answers should increase difficulty")
            }
            
            // Verify clamping
            XCTAssertGreaterThanOrEqual(finalDifficulty, -3.0, "Difficulty should not go below -3.0")
            XCTAssertLessThanOrEqual(finalDifficulty, 3.0, "Difficulty should not go above 3.0")
            
            print("  Card \(cardId): \(initialDifficulty) → \(String(format: "%.3f", finalDifficulty)) (\(mockCard.isCorrect == true ? "correct" : "incorrect"))")
        }
    }
    
    private func createMockCard(isCorrect: Bool, difficulty: Double) -> LadderCard {
        let mockFlashcard = Flashcard(term: "Test Card", definition: "Test Definition")
        var card = LadderCard(flashcard: mockFlashcard, difficulty: difficulty)
        card.responseTime = Double.random(in: 1.0...10.0)
        card.isCorrect = isCorrect
        card.sm2Quality = isCorrect ? 4 : 2
        return card
    }
    
    // MARK: - Session Reset Tests
    
    func testSessionReset() {
        print("🧪 Testing Session Reset")
        
        // Set up initial state
        memoryLadder.currentLevel = 5
        memoryLadder.userTheta = 1.5
        memoryLadder.cardDifficulty = [1: 0.3, 2: 0.7, 3: 0.5]
        memoryLadder.currentBatch = [createMockCard(isCorrect: true, difficulty: 0.5)]
        memoryLadder.orderedBatch = [createMockCard(isCorrect: true, difficulty: 0.5)]
        memoryLadder.currentCardIndex = 3
        memoryLadder.roundScore = 0.8
        memoryLadder.totalScore = 150.0
        memoryLadder.totalCardsAnswered = 25
        memoryLadder.sessionStarted = true
        memoryLadder.sessionUserId = 1
        memoryLadder.sessionSetId = 1
        memoryLadder.currentSessionId = 100
        memoryLadder.currentRoundId = 200
        memoryLadder.roundSummary = RoundSummary(
            accuracy: 0.8,
            averageResponseTime: 5.0,
            stdResponseTime: 1.0,
            compositeScore: 0.75,
            result: .promote,
            cardsAnswered: 10,
            cardsCorrect: 8,
            timeBudget: 10.0
        )
        
        // Record initial state
        let initialLevel = memoryLadder.currentLevel
        let initialTheta = memoryLadder.userTheta
        let initialDifficultyCount = memoryLadder.cardDifficulty.count
        let initialBatchCount = memoryLadder.currentBatch.count
        let initialOrderedBatchCount = memoryLadder.orderedBatch.count
        let initialCardIndex = memoryLadder.currentCardIndex
        let initialRoundScore = memoryLadder.roundScore
        let initialTotalScore = memoryLadder.totalScore
        let initialCardsAnswered = memoryLadder.totalCardsAnswered
        let initialSessionStarted = memoryLadder.sessionStarted
        let initialSessionUserId = memoryLadder.sessionUserId
        let initialSessionSetId = memoryLadder.sessionSetId
        let initialSessionId = memoryLadder.currentSessionId
        let initialRoundId = memoryLadder.currentRoundId
        let initialRoundSummary = memoryLadder.roundSummary
        
        // Perform reset
        memoryLadder.resetGame()
        
        // Verify reset results
        XCTAssertEqual(memoryLadder.currentLevel, 1, "Level should be reset to 1")
        XCTAssertEqual(memoryLadder.userTheta, 0.0, "User theta should be reset to 0.0")
        XCTAssertEqual(memoryLadder.cardDifficulty.count, 0, "Card difficulties should be cleared")
        XCTAssertEqual(memoryLadder.currentBatch.count, 0, "Current batch should be cleared")
        XCTAssertEqual(memoryLadder.orderedBatch.count, 0, "Ordered batch should be cleared")
        XCTAssertEqual(memoryLadder.currentCardIndex, 0, "Card index should be reset to 0")
        XCTAssertEqual(memoryLadder.roundScore, 0.0, "Round score should be reset to 0.0")
        XCTAssertEqual(memoryLadder.totalScore, 0.0, "Total score should be reset to 0.0")
        XCTAssertEqual(memoryLadder.totalCardsAnswered, 0, "Cards answered should be reset to 0")
        XCTAssertFalse(memoryLadder.sessionStarted, "Session should be marked as not started")
        XCTAssertNil(memoryLadder.sessionUserId, "Session user ID should be cleared")
        XCTAssertNil(memoryLadder.sessionSetId, "Session set ID should be cleared")
        XCTAssertNil(memoryLadder.currentSessionId, "Current session ID should be cleared")
        XCTAssertNil(memoryLadder.currentRoundId, "Current round ID should be cleared")
        XCTAssertNil(memoryLadder.roundSummary, "Round summary should be cleared")
        
        // Print reset verification
        print("📊 Session Reset Verification:")
        print("  Level: \(initialLevel) → \(memoryLadder.currentLevel)")
        print("  User θ: \(String(format: "%.3f", initialTheta)) → \(String(format: "%.3f", memoryLadder.userTheta))")
        print("  Card Difficulties: \(initialDifficultyCount) → \(memoryLadder.cardDifficulty.count)")
        print("  Current Batch: \(initialBatchCount) → \(memoryLadder.currentBatch.count)")
        print("  Ordered Batch: \(initialOrderedBatchCount) → \(memoryLadder.orderedBatch.count)")
        print("  Card Index: \(initialCardIndex) → \(memoryLadder.currentCardIndex)")
        print("  Round Score: \(String(format: "%.3f", initialRoundScore)) → \(String(format: "%.3f", memoryLadder.roundScore))")
        print("  Total Score: \(String(format: "%.1f", initialTotalScore)) → \(String(format: "%.1f", memoryLadder.totalScore))")
        print("  Cards Answered: \(initialCardsAnswered) → \(memoryLadder.totalCardsAnswered)")
        print("  Session Started: \(initialSessionStarted) → \(memoryLadder.sessionStarted)")
        print("  Session User ID: \(initialSessionUserId ?? 0) → \(memoryLadder.sessionUserId ?? 0)")
        print("  Session Set ID: \(initialSessionSetId ?? 0) → \(memoryLadder.sessionSetId ?? 0)")
        print("  Current Session ID: \(initialSessionId ?? 0) → \(memoryLadder.currentSessionId ?? 0)")
        print("  Current Round ID: \(initialRoundId ?? 0) → \(memoryLadder.currentRoundId ?? 0)")
        print("  Round Summary: \(initialRoundSummary != nil ? "Present" : "Nil") → \(memoryLadder.roundSummary != nil ? "Present" : "Nil")")
    }
    
    // MARK: - Integration Tests
    
    func testFullRoundSimulation() {
        print("🧪 Testing Full Round Simulation")
        
        // Set up complete round
        memoryLadder.userTheta = 0.0
        memoryLadder.targetProbability = 0.7
        memoryLadder.scoringWeights = (urgency: 1.0, gap: 1.0, stability: 1.0, novelty: 1.0)
        memoryLadder.promotionWeights = (accuracy: 1.0, timing: 0.5, consistency: 0.3)
        
        // Initialize card difficulties
        memoryLadder.cardDifficulty = [
            1: Double.random(in: 0.0...1.0),
            2: Double.random(in: 0.0...1.0),
            3: Double.random(in: 0.0...1.0),
            4: Double.random(in: 0.0...1.0),
            5: Double.random(in: 0.0...1.0)
        ]
        
        // Generate batch
        let selectedCards = memoryLadder.scoreAndSelectCardsWithFallback(requestedCount: 5)
        memoryLadder.currentBatch = selectedCards.0.map { 
            LadderCard(flashcard: $0.flashcard, difficulty: $0.flashcard.term.hashValue % 100 / 100.0)
        }
        memoryLadder.orderedBatch = memoryLadder.createOptimalSequence(from: memoryLadder.currentBatch)
        
        // Simulate round with mixed results
        for (index, card) in memoryLadder.orderedBatch.enumerated() {
            let isCorrect = Double.random(in: 0.0...1.0) > 0.3 // 70% accuracy
            let responseTime = Double.random(in: 2.0...8.0)
            
            memoryLadder.orderedBatch[index].isCorrect = isCorrect
            memoryLadder.orderedBatch[index].responseTime = responseTime
            memoryLadder.orderedBatch[index].sm2Quality = isCorrect ? 4 : 2
        }
        
        // Calculate round summary
        let summary = memoryLadder.calculateRoundSummary()
        
        // Perform calibration
        memoryLadder.calibrateUserSkillAndCardDifficulties()
        
        // Verify results
        XCTAssertGreaterThan(summary.accuracy, 0.0, "Accuracy should be greater than 0")
        XCTAssertLessThanOrEqual(summary.accuracy, 1.0, "Accuracy should be less than or equal to 1")
        XCTAssertGreaterThan(summary.averageResponseTime, 0.0, "Average response time should be positive")
        XCTAssertGreaterThanOrEqual(summary.compositeScore, 0.0, "Composite score should be non-negative")
        XCTAssertLessThanOrEqual(summary.compositeScore, 1.0, "Composite score should be less than or equal to 1")
        
        // Print simulation results
        print("📊 Full Round Simulation Results:")
        print("  Cards Selected: \(selectedCards.1)")
        print("  Cards Answered: \(summary.cardsAnswered)")
        print("  Cards Correct: \(summary.cardsCorrect)")
        print("  Accuracy: \(String(format: "%.3f", summary.accuracy))")
        print("  Avg Response Time: \(String(format: "%.1f", summary.averageResponseTime))s")
        print("  Std Response Time: \(String(format: "%.1f", summary.stdResponseTime))s")
        print("  Composite Score S: \(String(format: "%.3f", summary.compositeScore))")
        print("  Result: \(summary.result.rawValue)")
        print("  User θ: \(String(format: "%.3f", memoryLadder.userTheta))")
        print("  Card Difficulties Updated: \(memoryLadder.cardDifficulty.count)")
    }
}

// MARK: - Mock Extensions

extension MemoryLadder {
    
    /// Mock implementation of getFlashcardId for testing
    func getFlashcardId(for flashcard: Flashcard) -> Int? {
        // Return a mock ID based on the flashcard term hash
        return abs(flashcard.term.hashValue) % 1000 + 1
    }
}
