//
//  MemoryLadder.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Main Memory Ladder game view
struct MemoryLadder: View {
    let set: FlashcardSet
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    
    // MARK: - Game State
    @State var currentLevel: Int = 1
    @State var currentBatch: [LadderCard] = []
    @State var currentCardIndex: Int = 0
    @State var showingFront: Bool = true
    @State var isLoading: Bool = true
    @State var sessionStarted: Bool = false
    @State var sessionUserId: Int? = nil
    @State var sessionSetId: Int? = nil
    @State var sessionEnded: Bool = false
    @State var roundScore: Double = 0.0
    @State var totalScore: Double = 0.0
    @State var totalCardsAnswered: Int = 0
    @State var timer: Timer? = nil
    @State var timeRemaining: TimeInterval = 0
    @State var isTimerRunning: Bool = false
    @State var currentCardStartTime: Date? = nil
    @State var showRoundResult: Bool = false
    @State var roundResult: RoundResult? = nil
    @State var showResults: Bool = false
    
    // MARK: - UI State
    @State var gameStarted: Bool = false
    @State var gameEnded: Bool = false
    @State var userAnswer: String = ""
    @State var showAnswer: Bool = false
    @State var isCorrect: Bool? = nil
    @State var availableCards: [Flashcard] = []
    @State var selectedLevel: LadderLevel? = nil
    @State var showLevelDetailSheet = false
    @State var levelOffsets: [CGSize] = []
    @State var hoveredNodeId: Int? = nil
    
    private let scheduler = SM2Scheduler()
    
    // MARK: - Computed Properties
    
    var currentLevelData: LadderLevel {
        LadderLevel.levels.first { $0.id == currentLevel } ?? LadderLevel.levels[0]
    }
    
    var currentCard: LadderCard? {
        guard currentBatch.indices.contains(currentCardIndex) else { return nil }
        return currentBatch[currentCardIndex]
    }
    
    var resultText: String {
        switch roundResult {
        case .promote:
            return "Promoted!"
        case .demote:
            return "Demoted"
        case .hold:
            return "Hold Position"
        case .none:
            return "Complete"
        }
    }
    
    var resultColor: Color {
        switch roundResult {
        case .promote:
            return AppColors.accentColor
        case .demote:
            return AppColors.errorColor
        case .hold:
            return AppColors.primaryText
        case .none:
            return AppColors.primaryText
        }
    }
    
    // MARK: - Main Body
    
    var body: some View {
        ZStack {
            AppColors.background
                .ignoresSafeArea()
            
            if isLoading {
                ProgressView("Loading Memory Ladder...")
                    .font(.title2)
                    .foregroundColor(AppColors.primaryText)
            } else if !gameStarted {
                gameStartView
            } else if gameEnded {
                gameEndView
            } else {
                gameView
            }
            
            // Close button in top-left
            VStack {
                HStack(spacing: 12) {
                    Button(action: {
                        onBack?() ?? dismiss()
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(AppColors.primaryText)
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    Text("Memory Ladder")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(AppColors.primaryText)
                    
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                Spacer()
            }
        }
        .onAppear {
            loadGameData()
            // Initialize random offsets for levels - defer to avoid layout conflicts
            DispatchQueue.main.async {
                if levelOffsets.isEmpty {
                    levelOffsets = LadderLevel.levels.map { _ in
                        CGSize(
                            width: CGFloat.random(in: -30...30),
                            height: CGFloat.random(in: -20...20)
                        )
                    }
                }
            }
        }
        .onDisappear {
            endSession()
        }
        .sheet(isPresented: $showLevelDetailSheet) {
            if let level = selectedLevel {
                levelDetailSheet(for: level)
            }
        }
        .sheet(isPresented: $showResults) {
            resultsSheetView
        }
    }
    
    // MARK: - Game End View
    
    private var gameEndView: some View {
        VStack(spacing: 30) {
            Text("Game Complete!")
                .font(.largeTitle)
                .fontWeight(.bold)
                .foregroundColor(AppColors.primaryText)
            
            VStack(spacing: 15) {
                Text("Final Level: \(currentLevelData.name)")
                    .font(.title2)
                    .foregroundColor(AppColors.accentColor)
                
                Text("Total Score: \(Int(totalScore * 100))%")
                    .font(.title3)
                    .foregroundColor(AppColors.primaryText)
                
                Text("Cards Answered: \(totalCardsAnswered)")
                    .font(.body)
                    .foregroundColor(AppColors.secondaryText)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(AppColors.cardBackground)
                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
            
            HStack(spacing: 20) {
                Button("Play Again") {
                    resetGame()
                    startGame()
                }
                .buttonStyle(PrimaryButtonStyle())
                
                Button("Back to Menu") {
                    onBack?() ?? dismiss()
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding()
    }
    
    // MARK: - Results Sheet View
    
    @ViewBuilder
    private var resultsSheetView: some View {
        VStack(spacing: 12) {
            Text("Level Complete!")
                .font(.title2.weight(.semibold))
                .foregroundStyle(AppColors.primaryText)
            
            HStack {
                Text("Level").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(currentLevelData.name)").foregroundStyle(AppColors.primaryText)
            }
            
            HStack {
                Text("Round Score").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(Int(roundScore * 100))%").foregroundStyle(AppColors.primaryText)
            }
            
            HStack {
                Text("Cards Answered").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(currentBatch.count)").foregroundStyle(AppColors.primaryText)
            }
            
            HStack {
                Text("Result").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text(resultText).foregroundStyle(resultColor)
            }
            
            Button("Done") {
                showResults = false
                gameStarted = false  // Return to the ladder view
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    // MARK: - Helper Functions
    
    func showLevelDetails(_ level: LadderLevel) {
        selectedLevel = level
        showLevelDetailSheet = true
    }
}