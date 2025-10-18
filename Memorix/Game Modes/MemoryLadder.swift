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

// MARK: - Memory Ladder Game Models

/// Represents a rung (level) on the memory ladder
struct LadderRung: Identifiable {
    let id: Int
    let name: String
    let difficulty: Double
    let timeLimit: TimeInterval
    let batchSize: Int
    
    static let rungs: [LadderRung] = [
        LadderRung(id: 1, name: "Beginner", difficulty: 0.3, timeLimit: 15.0, batchSize: 5),
        LadderRung(id: 2, name: "Novice", difficulty: 0.4, timeLimit: 12.0, batchSize: 6),
        LadderRung(id: 3, name: "Apprentice", difficulty: 0.5, timeLimit: 10.0, batchSize: 7),
        LadderRung(id: 4, name: "Intermediate", difficulty: 0.6, timeLimit: 8.0, batchSize: 8),
        LadderRung(id: 5, name: "Advanced", difficulty: 0.7, timeLimit: 6.0, batchSize: 9),
        LadderRung(id: 6, name: "Expert", difficulty: 0.8, timeLimit: 5.0, batchSize: 10),
        LadderRung(id: 7, name: "Master", difficulty: 0.9, timeLimit: 4.0, batchSize: 12),
        LadderRung(id: 8, name: "Grandmaster", difficulty: 1.0, timeLimit: 3.0, batchSize: 15)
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
    case promote    // Move up one rung
    case hold       // Stay at current rung
    case demote     // Move down one rung
}

/// Main Memory Ladder game view
struct MemoryLadder: View {
    let set: FlashcardSet
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    
    // Game state
    @State private var currentRung: Int = 1
    @State private var currentBatch: [LadderCard] = []
    @State private var currentCardIndex: Int = 0
    @State private var showingFront: Bool = true
    @State private var timeRemaining: TimeInterval = 0
    @State private var gameStarted: Bool = false
    @State private var gameEnded: Bool = false
    @State private var isLoading: Bool = true
    
    // Session tracking
    @State private var sessionStarted: Bool = false
    @State private var sessionUserId: Int? = nil
    @State private var sessionSetId: Int? = nil
    @State private var sessionEnded: Bool = false
    
    // UI state
    @State private var userAnswer: String = ""
    @State private var showAnswer: Bool = false
    @State private var isCorrect: Bool = false
    @State private var roundScore: Double = 0.0
    @State private var showRoundResult: Bool = false
    @State private var roundResult: RoundResult = .hold
    
    // Timer
    @State private var timer: Timer?
    
    // Available cards
    @State private var availableCards: [Flashcard] = []
    
    private var currentRungData: LadderRung {
        LadderRung.rungs.first { $0.id == currentRung } ?? LadderRung.rungs[0]
    }
    
    private var currentCard: LadderCard? {
        guard currentCardIndex < currentBatch.count else { return nil }
        return currentBatch[currentCardIndex]
    }
    
    var body: some View {
        ZStack {
            AppColors.background
                .ignoresSafeArea()
            
            if isLoading {
                ProgressView("Loading Memory Ladder...")
                    .foregroundColor(AppColors.primaryText)
            } else if gameEnded {
                gameEndView
            } else if !gameStarted {
                gameStartView
            } else {
                gameView
            }
        }
        .onAppear {
            loadGameData()
            // Initialize random offsets for rungs
            if rungOffsets.isEmpty {
                rungOffsets = LadderRung.rungs.map { _ in
                    CGSize(
                        width: CGFloat.random(in: -30...30),
                        height: CGFloat.random(in: -20...20)
                    )
                }
            }
        }
        .onDisappear {
            endSession()
        }
        .sheet(isPresented: $showRungDetailSheet) {
            if let rung = selectedRung {
                rungDetailSheet(for: rung)
            }
        }
    }
    
    // MARK: - Game Start View
    
    private var gameStartView: some View {
        ZStack {
            VStack(spacing: 20) {
                // Subtitle
                Text("Progressive study with increasing difficulty")
                    .font(.title3)
                    .foregroundColor(AppColors.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.top, 80) // Extra padding to account for header
                
                // Ladder Visualization
                ladderVisualization
                
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppColors.background)
            
            // Close button in top-left
            VStack {
                HStack(spacing: 12) {
                    Button(action: {
                        onBack?() ?? dismiss()
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppColors.primaryText)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                    
                    Text("Memory Ladder")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(AppColors.primaryText)
                    
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                Spacer()
            }
        }
    }
    
    private var ladderVisualization: some View {
        GeometryReader { geometry in
            ZStack {
                // Background path
                ladderPath(in: geometry)
                
                // Rung nodes
                ForEach(LadderRung.rungs) { rung in
                    ladderNode(for: rung, in: geometry)
                }
            }
        }
        .frame(height: 500)
        .padding(.horizontal, 40)
    }
    
    private func ladderPath(in geometry: GeometryProxy) -> some View {
        let width = geometry.size.width
        let height = geometry.size.height
        let rungCount = LadderRung.rungs.count
        
        return Path { path in
            // Create a winding path from bottom-left to top-right
            let startX = width * 0.1
            let endX = width * 0.9
            let stepX = (endX - startX) / CGFloat(rungCount - 1)
            let stepY = height / CGFloat(rungCount - 1)
            
            // Calculate all node positions first to ensure proper constraints
            var nodePositions: [CGPoint] = []
            
            for i in 0..<rungCount {
                let baseX = startX + CGFloat(i) * stepX
                let baseY = height - CGFloat(i) * stepY
                
                // Add some winding to the path
                let offsetX = sin(CGFloat(i) * 0.8) * 30
                let adjustedX = baseX + offsetX
                
                // Add random offset if available
                let finalX = adjustedX + (rungOffsets.count > i ? rungOffsets[i].width : 0)
                let finalY = baseY + (rungOffsets.count > i ? rungOffsets[i].height : 0)
                
                nodePositions.append(CGPoint(x: finalX, y: finalY))
            }
            
            // Ensure no node is lower than a previous node and maintain minimum vertical spacing
            for i in 1..<nodePositions.count {
                let minY = nodePositions[i-1].y - 40 // Minimum 40pt vertical spacing
                if nodePositions[i].y > minY {
                    nodePositions[i].y = minY
                }
            }
            
            // Draw the path connecting the nodes
            path.move(to: nodePositions[0])
            for i in 1..<nodePositions.count {
                path.addLine(to: nodePositions[i])
            }
        }
        .stroke(AppColors.accentColor, lineWidth: 3)
    }
    
    private func ladderNode(for rung: LadderRung, in geometry: GeometryProxy) -> some View {
        let width = geometry.size.width
        let height = geometry.size.height
        let rungCount = LadderRung.rungs.count
        let index = LadderRung.rungs.firstIndex { $0.id == rung.id } ?? 0
        
        // Use the same positioning logic as the path
        let startX = width * 0.1
        let endX = width * 0.9
        let stepX = (endX - startX) / CGFloat(rungCount - 1)
        let stepY = height / CGFloat(rungCount - 1)
        
        let baseX = startX + CGFloat(index) * stepX
        let baseY = height - CGFloat(index) * stepY
        
        // Add some winding to the path
        let offsetX = sin(CGFloat(index) * 0.8) * 30
        let adjustedX = baseX + offsetX
        
        // Add random offset if available
        let finalX = adjustedX + (rungOffsets.count > index ? rungOffsets[index].width : 0)
        var finalY = baseY + (rungOffsets.count > index ? rungOffsets[index].height : 0)
        
        // Apply the same constraints as the path - ensure no node is lower than previous
        if index > 0 {
            // Calculate the previous node's position to ensure this one is higher
            let prevIndex = index - 1
            let prevBaseX = startX + CGFloat(prevIndex) * stepX
            let prevBaseY = height - CGFloat(prevIndex) * stepY
            let prevOffsetX = sin(CGFloat(prevIndex) * 0.8) * 30
            let prevAdjustedX = prevBaseX + prevOffsetX
            let _ = prevAdjustedX + (rungOffsets.count > prevIndex ? rungOffsets[prevIndex].width : 0)
            let prevFinalY = prevBaseY + (rungOffsets.count > prevIndex ? rungOffsets[prevIndex].height : 0)
            
            let minY = prevFinalY - 40 // Minimum 40pt vertical spacing
            if finalY > minY {
                finalY = minY
            }
        }
        
        let isUnlocked = rung.id <= currentRung
        let isCurrent = rung.id == currentRung
        
        return Button(action: {
            if isUnlocked {
                showRungDetails(rung)
            }
        }) {
            ZStack {
                Circle()
                    .fill(isUnlocked ? AppColors.accentColor : AppColors.secondaryText.opacity(0.3))
                    .frame(width: 50, height: 50)
                    .overlay(
                        Circle()
                            .stroke(isCurrent ? AppColors.primaryText : AppColors.borderColor, lineWidth: isCurrent ? 3 : 1)
                    )
                
                if isUnlocked {
                    Text("\(rung.id)")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                } else {
                    Image(systemName: "lock.fill")
                        .foregroundColor(AppColors.secondaryText)
                }
            }
        }
        .buttonStyle(PlainButtonStyle())
        .position(x: finalX, y: finalY)
        .disabled(!isUnlocked)
    }
    
    @State private var selectedRung: LadderRung? = nil
    @State private var showRungDetailSheet = false
    @State private var rungOffsets: [CGSize] = []
    
    private func showRungDetails(_ rung: LadderRung) {
        selectedRung = rung
        showRungDetailSheet = true
    }
    
    private func rungDetailSheet(for rung: LadderRung) -> some View {
        VStack(spacing: 30) {
            // Header
            VStack(spacing: 10) {
                Text(rung.name)
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundColor(AppColors.primaryText)
                
                Text("Rung \(rung.id)")
                    .font(.title2)
                    .foregroundColor(AppColors.accentColor)
            }
            .padding(.top, 20)
            
            // Rung details
            VStack(spacing: 20) {
                detailRow(title: "Difficulty", value: "\(Int(rung.difficulty * 100))%")
                detailRow(title: "Time per card", value: "\(Int(rung.timeLimit))s")
                detailRow(title: "Cards per round", value: "\(rung.batchSize)")
                
                if rung.id > 1 {
                    detailRow(title: "Previous rung", value: LadderRung.rungs.first { $0.id == rung.id - 1 }?.name ?? "Unknown")
                }
                
                if rung.id < LadderRung.rungs.count {
                    detailRow(title: "Next rung", value: LadderRung.rungs.first { $0.id == rung.id + 1 }?.name ?? "Unknown")
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(AppColors.cardBackground)
            )
            
            // Action buttons
            VStack(spacing: 15) {
                Button("Start at this Rung") {
                    currentRung = rung.id
                    showRungDetailSheet = false
                    startGame()
                }
                .buttonStyle(PrimaryButtonStyle())
                
                Button("Cancel") {
                    showRungDetailSheet = false
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            
            Spacer()
        }
        .padding()
        .frame(maxWidth: 400)
        .background(AppColors.background)
    }
    
    private func detailRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .foregroundColor(AppColors.secondaryText)
            Spacer()
            Text(value)
                .foregroundColor(AppColors.primaryText)
                .fontWeight(.medium)
        }
    }
    
    // MARK: - Main Game View
    
    private var gameView: some View {
        HStack(spacing: 20) {
            // Left: Ladder display
            ladderView
            
            // Center: Card display
            cardView
            
            // Right: Timer and metrics
            metricsView
        }
        .padding()
    }
    
    private var ladderView: some View {
        VStack(spacing: 8) {
            Text("Memory Ladder")
                .font(.headline)
                .foregroundColor(AppColors.primaryText)
            
            ForEach(LadderRung.rungs.reversed()) { rung in
                ladderRungView(rung: rung)
            }
        }
        .frame(width: 150)
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(AppColors.cardBackground)
        )
    }
    
    private func ladderRungView(rung: LadderRung) -> some View {
        HStack {
            Text(rung.name)
                .font(.caption)
                .foregroundColor(rung.id == currentRung ? AppColors.accentColor : AppColors.secondaryText)
            
            Spacer()
            
            if rung.id == currentRung {
                Image(systemName: "arrow.right.circle.fill")
                    .foregroundColor(AppColors.accentColor)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(rung.id == currentRung ? AppColors.accentColor.opacity(0.2) : Color.clear)
        )
    }
    
    private var cardView: some View {
        VStack(spacing: 20) {
            if let card = currentCard {
                // Card display
                VStack(spacing: 15) {
                    if showingFront {
                        Text(card.flashcard.term)
                            .font(.title2)
                            .foregroundColor(AppColors.primaryText)
                            .multilineTextAlignment(.center)
                            .frame(minHeight: 100)
                    } else {
                        Text(card.flashcard.definition)
                            .font(.title2)
                            .foregroundColor(AppColors.primaryText)
                            .multilineTextAlignment(.center)
                            .frame(minHeight: 100)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(AppColors.cardBackground)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(AppColors.borderColor, lineWidth: 1)
                        )
                )
                .onTapGesture {
                    if showingFront {
                        showingFront = false
                    }
                }
                
                // Answer input (when showing back)
                if !showingFront {
                    VStack(spacing: 10) {
                        TextField("Your answer...", text: $userAnswer)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .onSubmit {
                                submitAnswer()
                            }
                        
                        HStack(spacing: 15) {
                            Button("Correct") {
                                submitAnswer(isCorrect: true)
                            }
                            .buttonStyle(SuccessButtonStyle())
                            
                            Button("Incorrect") {
                                submitAnswer(isCorrect: false)
                            }
                            .buttonStyle(DangerButtonStyle())
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var metricsView: some View {
        VStack(spacing: 15) {
            Text("Round Progress")
                .font(.headline)
                .foregroundColor(AppColors.primaryText)
            
            // Timer
            VStack {
                Text("Time Remaining")
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)
                
                Text("\(Int(timeRemaining))s")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(timeRemaining < 5 ? .red : AppColors.primaryText)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppColors.cardBackground)
            )
            
            // Progress
            VStack {
                Text("Card \(currentCardIndex + 1) of \(currentBatch.count)")
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)
                
                ProgressView(value: Double(currentCardIndex), total: Double(currentBatch.count))
                    .progressViewStyle(LinearProgressViewStyle(tint: AppColors.accentColor))
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppColors.cardBackground)
            )
            
            // Round score
            VStack {
                Text("Round Score")
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)
                
                Text("\(Int(roundScore * 100))%")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(AppColors.accentColor)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppColors.cardBackground)
            )
            
            Spacer()
            
            Button("End Session") {
                endGame()
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .frame(width: 150)
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(AppColors.cardBackground)
        )
    }
    
    // MARK: - Game End View
    
    private var gameEndView: some View {
        VStack(spacing: 30) {
            Text("Session Complete!")
                .font(.largeTitle)
                .fontWeight(.bold)
                .foregroundColor(AppColors.primaryText)
            
            VStack(spacing: 15) {
                Text("Final Rung: \(currentRungData.name)")
                    .font(.title2)
                    .foregroundColor(AppColors.primaryText)
                
                Text("Final Score: \(Int(roundScore * 100))%")
                    .font(.title3)
                    .foregroundColor(AppColors.accentColor)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(AppColors.cardBackground)
            )
            
            Button("Play Again") {
                resetGame()
            }
            .buttonStyle(PrimaryButtonStyle())
            
            Button("Back to Sets") {
                onBack?() ?? dismiss()
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding()
    }
    
    // MARK: - Game Logic
    
    private func loadGameData() {
        guard let username = UserSession.currentUsername,
              let root = UserSession.getCurrentUserRoot() else {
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
    
    private func startGame() {
        gameStarted = true
        generateNewBatch()
    }
    
    private func generateNewBatch() {
        let rung = currentRungData
        let batchSize = min(rung.batchSize, availableCards.count)
        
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
            LadderCard(flashcard: $0, difficulty: rung.difficulty) 
        }
        currentCardIndex = 0
        showingFront = true
        userAnswer = ""
        timeRemaining = rung.timeLimit
        startTimer()
    }
    
    private func startTimer() {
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
    
    private func submitAnswer(isCorrect: Bool? = nil) {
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
            timeRemaining = currentRungData.timeLimit
            startTimer()
        } else {
            endRound()
        }
    }
    
    private func updateRoundScore() {
        let correctCount = currentBatch.filter { $0.isCorrect == true }.count
        let totalCount = currentBatch.count
        roundScore = totalCount > 0 ? Double(correctCount) / Double(totalCount) : 0.0
    }
    
    private func endRound() {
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
            if currentRung < LadderRung.rungs.count {
                currentRung += 1
            }
        case .demote:
            if currentRung > 1 {
                currentRung -= 1
            }
        case .hold:
            break
        }
        
        // Save results to database
        saveRoundResults()
        
        // Show result briefly, then continue
        showRoundResult = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            showRoundResult = false
            generateNewBatch()
        }
    }
    
    private func saveRoundResults() {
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
    
    private func endGame() {
        gameEnded = true
        timer?.invalidate()
        endSession()
    }
    
    private func resetGame() {
        currentRung = 1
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
    
    private func endSession() {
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

private func dbUserId(for username: String, db: OpaquePointer?) -> Int? {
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

// MARK: - Button Styles

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.white)
            .padding()
            .background(AppColors.accentColor)
            .cornerRadius(8)
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(AppColors.primaryText)
            .padding()
            .background(AppColors.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
            .cornerRadius(8)
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
    }
}

struct SuccessButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .background(Color.green)
            .cornerRadius(6)
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
    }
}

struct DangerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .background(Color.red)
            .cornerRadius(6)
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
    }
}
