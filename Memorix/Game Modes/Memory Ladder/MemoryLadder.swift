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

// main memory ladder game view
struct MemoryLadder: View 
{
    let set: FlashcardSet
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    
    // MARK: - Game State
    @State var currentLevel: Int = 1
    @State var currentBatch: [LadderCard] = []
    @State var orderedBatch: [LadderCard] = []
    @State var currentCardIndex: Int = 0
    @State var availableCards: [Flashcard] = []
    @State var showingFront: Bool = true
    @State var isLoading: Bool = true
    @State var sessionStarted: Bool = false
    @State var sessionUserId: Int? = nil
    @State var sessionSetId: Int? = nil
    @State var currentSessionId: Int64? = nil
    @State var currentRoundId: Int64? = nil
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
    @State var roundSummary: RoundSummary? = nil
    @State var hasPersistedThisRound: Bool = false
    @State var showSaveError: Bool = false
    @State var saveErrorMessage: String = ""
    
    // MARK: - UI State
    @State var gameStarted: Bool = false
    @State var gameEnded: Bool = false
    @State var userAnswer: String = ""
    @State var showAnswer: Bool = false
    @State var isCorrect: Bool? = nil
    @State var levelOffsets: [CGSize] = []
    @State var hoveredNodeId: Int? = nil
    @State var showLevelDetailSheet: Bool = false
    @State var selectedLevel: LadderLevel? = nil
    
    // MARK: - Rasch Prediction Properties
    @State var userTheta: Double = 0.0
    @State var cardDifficulty: [Int: Double] = [:]
    
    // MARK: - Scoring Algorithm Properties
    @State var targetProbability: Double = 0.7
    @State var scoringWeights: (urgency: Double, gap: Double, stability: Double, novelty: Double) = (1.0, 1.0, 1.0, 1.0)
    
    // MARK: - Promotion Scoring Properties
    @State var promotionWeights: (accuracy: Double, timing: Double, consistency: Double) = (1.0, 0.5, 0.3)
    
    // MARK: - Time Budget and Background State
    @State var totalMsBudget: Double = 0.0
    @State var effectiveBatchSize: Int = 0
    @State var isBackgrounded: Bool = false
    @State var roundAborted: Bool = false
    @State var pauseTimestamp: Date? = nil
    @State var sm2Snapshots: [Int: Sm2Snapshot] = [:]
    @State var flashcardIds: [String: Int] = [:]  // Cache: "term|definition" -> flashcardId
    
    // MARK: - Developer Overlay
    #if DEBUG_MEMORY_LADDER
    @State var showDeveloperOverlay: Bool = false
    @State var developerData: DeveloperOverlayData? = nil
    #endif
    
    // MARK: - Computed Properties
    
    // gets the current level data from the levels array
    var currentLevelData: LadderLevel 
    {
        LadderLevel.levels.first 
        { 
            $0.id == currentLevel 
        } ?? LadderLevel.levels[0]
    }
    
    // gets the current card being displayed
    var currentCard: LadderCard? 
    {
        guard orderedBatch.indices.contains(currentCardIndex) else 
        { 
            return nil 
        }
        return orderedBatch[currentCardIndex]
    }
    
    // formats the round result as text
    var roundResultText: String 
    {
        switch roundResult 
        {
        case .promote:
            return "PROMOTED"
        case .demote:
            return "DEMOTED"
        case .hold:
            return "HOLD"
        case .none:
            return "N/A"
        }
    }
    
    // gets the colour for the round result
    var roundResultColor: Color 
    {
        switch roundResult 
        {
        case .promote:
            return .green
        case .demote:
            return .red
        case .hold:
            return .orange
        case .none:
            return AppColors.secondaryText
        }
    }
    
    // MARK: - Main Body
    
    var body: some View 
    {
        ZStack 
        {
            AppColors.background
                .ignoresSafeArea()
            
            if isLoading 
            {
                ProgressView("Loading Memory Ladder...")
                    .font(.title2)
                    .foregroundColor(AppColors.primaryText)
            } 
            else if !gameStarted 
            {
                gameStartView
            } 
            else if gameEnded 
            {
                gameEndView
            } 
            else 
            {
                gameView
            }
            
            VStack 
            {
                HStack(spacing: 12) 
                {
                    Button(action: 
                    {
                        endSession()
                        onBack?() ?? dismiss()
                    }) 
                    {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(AppColors.primaryText)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                Spacer()
            }
        }
        .onAppear 
        {
            print("MemoryLadder: initializing for set \(set.name)")
            
            loadGameData()
            
            DispatchQueue.main.async 
            {
                if levelOffsets.isEmpty 
                {
                    levelOffsets = LadderLevel.levels.map 
                    { _ in
                        CGSize(
                            width: CGFloat.random(in: -30...30),
                            height: CGFloat.random(in: -20...20)
                        )
                    }
                }
            }
            
            NotificationCenter.default.addObserver(
                forName: NSApplication.didResignActiveNotification,
                object: nil,
                queue: .main
            ) 
            { _ in
                handleBackground()
            }
            
            NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification,
                object: nil,
                queue: .main
            ) 
            { _ in
                handleForeground()
            }
        }
        .onDisappear 
        {
            NotificationCenter.default.removeObserver(
                self, 
                name: NSApplication.didResignActiveNotification, 
                object: nil
            )
            NotificationCenter.default.removeObserver(
                self, 
                name: NSApplication.didBecomeActiveNotification, 
                object: nil
            )
            
            if gameStarted && !gameEnded 
            {
                abortRound()
            }
            
            endSession()
        }
        .sheet(isPresented: $showLevelDetailSheet) 
        {
            if let level = selectedLevel 
            {
                levelDetailSheet(for: level)
            }
        }
        #if DEBUG_MEMORY_LADDER
        .overlay(alignment: .topTrailing) 
        {
            developerOverlay
        }
        #endif
        .sheet(isPresented: $showResults) 
        {
            resultsSheetView
        }
    }
    
    #if DEBUG_MEMORY_LADDER
    // MARK: - Developer Overlay
    
    @ViewBuilder
    private var developerOverlay: some View 
    {
        VStack(alignment: .trailing, spacing: 8) 
        {
            Button(action: 
            {
                showDeveloperOverlay.toggle()
            }) 
            {
                Image(systemName: showDeveloperOverlay ? "eye.slash" : "eye")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 32, height: 32)
                    .background(AppColors.accentColor)
                    .clipShape(Circle())
                    .shadow(radius: 4)
            }
            .buttonStyle(PlainButtonStyle())
            
            if showDeveloperOverlay 
            {
                developerPanel
            }
        }
        .padding(.top, 20)
        .padding(.trailing, 20)
    }
    
    @ViewBuilder
    private var developerPanel: some View 
    {
        VStack(alignment: .leading, spacing: 12) 
        {
            HStack 
            {
                Text("Developer Overlay")
                    .font(.headline)
                    .foregroundColor(AppColors.primaryText)
                Spacer()
                Button("Copy JSON") 
                {
                    copyDeveloperDataToClipboard()
                }
                .buttonStyle(SecondaryButtonStyle())
                .font(.caption)
            }
            
            if let data = developerData 
            {
                ScrollView 
                {
                    VStack(alignment: .leading, spacing: 8) 
                    {
                        VStack(alignment: .leading, spacing: 4) 
                        {
                            Text("Algorithm Parameters")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(AppColors.primaryText)
                            
                            Text("User Theta: \(String(format: "%.3f", data.userTheta))")
                                .font(.caption)
                                .foregroundColor(AppColors.secondaryText)
                            Text("Target Probability: \(String(format: "%.3f", data.targetProbability))")
                                .font(.caption)
                                .foregroundColor(AppColors.secondaryText)
                        }
                        
                        Divider()
                        
                        VStack(alignment: .leading, spacing: 4) 
                        {
                            Text("Selected Cards (\(data.selectedCards.count))")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(AppColors.primaryText)
                            
                            ForEach(Array(data.selectedCards.enumerated()), id: \.offset) 
                            { index, card in
                                VStack(alignment: .leading, spacing: 2) 
                                {
                                    Text("\(card.orderInRound). \(card.term)")
                                        .font(.caption)
                                        .fontWeight(.medium)
                                        .foregroundColor(AppColors.primaryText)
                                    
                                    HStack(spacing: 8) 
                                    {
                                        Text("P: \(String(format: "%.3f", card.predictedP))")
                                        Text("U: \(String(format: "%.3f", card.urgency))")
                                        Text("G: \(String(format: "%.3f", card.gap))")
                                        Text("S: \(String(format: "%.3f", card.stability))")
                                        Text("N: \(String(format: "%.3f", card.novelty))")
                                    }
                                    .font(.caption2)
                                    .foregroundColor(AppColors.secondaryText)
                                    
                                    Text("Score: \(String(format: "%.3f", card.totalScore))")
                                        .font(.caption2)
                                        .foregroundColor(AppColors.accentColor)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                        
                        if let metrics = data.roundMetrics 
                        {
                            Divider()
                            
                            VStack(alignment: .leading, spacing: 4) 
                            {
                                Text("Round Metrics")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(AppColors.primaryText)
                                
                                Text("Accuracy: \(String(format: "%.3f", metrics.accuracy))")
                                    .font(.caption)
                                    .foregroundColor(AppColors.secondaryText)
                                Text("Avg Time: \(String(format: "%.1f", metrics.averageResponseTime))s")
                                    .font(.caption)
                                    .foregroundColor(AppColors.secondaryText)
                                Text("Std Time: \(String(format: "%.1f", metrics.stdResponseTime))s")
                                    .font(.caption)
                                    .foregroundColor(AppColors.secondaryText)
                                Text("Composite: \(String(format: "%.3f", metrics.compositeScore))")
                                    .font(.caption)
                                    .foregroundColor(AppColors.secondaryText)
                                Text("Result: \(metrics.result)")
                                    .font(.caption)
                                    .foregroundColor(
                                        metrics.result == "promote" ? .green : 
                                        metrics.result == "demote" ? .red : .orange
                                    )
                            }
                        }
                    }
                }
                .frame(maxHeight: 400)
            } 
            else 
            {
                Text("No data available")
                    .font(.caption)
                    .foregroundColor(AppColors.secondaryText)
            }
        }
        .padding(12)
        .background(AppColors.background)
        .cornerRadius(8)
        .shadow(radius: 8)
        .frame(width: 300)
    }
    
    // copies developer data to clipboard as json
    private func copyDeveloperDataToClipboard() 
    {
        guard let _jsonString = exportDeveloperDataAsJSON() else 
        { 
            return 
        }
        
        let _pasteboard = NSPasteboard.general
        _pasteboard.clearContents()
        _pasteboard.setString(_jsonString, forType: .string)
    }
    #endif
    
    // MARK: - Game End View
    
    private var gameEndView: some View 
    {
        VStack(spacing: 30) 
        {
            Text("Memory Ladder Complete!")
                .font(.largeTitle)
                .fontWeight(.bold)
                .foregroundColor(AppColors.primaryText)
            
            Text("You reached level \(currentLevel)")
                .font(.title2)
                .foregroundColor(AppColors.secondaryText)
            
            Text("Total Score: \(Int(totalScore))")
                .font(.title3)
                .foregroundColor(AppColors.accentColor)
            
            HStack(spacing: 20) 
            {
                Button("Play Again") 
                {
                    endSession()
                    startSession(for: set)
                }
                .buttonStyle(PrimaryButtonStyle())
                
                Button("Back to Menu") 
                {
                    endSession()
                    onBack?() ?? dismiss()
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(40)
        .background(AppColors.background)
        .cornerRadius(16)
        .shadow(radius: 10)
    }
    
    // MARK: - Results Sheet View
    
    private var resultsSheetView: some View 
    {
        VStack(spacing: 20) 
        {
            Text("Round Results")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(AppColors.primaryText)
            
            if showSaveError 
            {
                VStack(spacing: 12) 
                {
                    HStack(alignment: .top, spacing: 12) 
                    {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.red)
                        VStack(alignment: .leading, spacing: 6) 
                        {
                            Text("Save Failed")
                                .font(.headline)
                                .foregroundColor(.red)
                            Text(
                                saveErrorMessage.isEmpty ? 
                                "We couldn't save your round. You can retry now." : 
                                saveErrorMessage
                            )
                            .font(.caption)
                            .foregroundColor(AppColors.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Button("Retry Save") 
                        {
                            print("[Results] Retry Save tapped")
                            guard let _summary = roundSummary else 
                            {
                                print("[Results] Retry aborted: no roundSummary available")
                                return
                            }
                            
                            let _levelUsed = currentLevel
                            print("[Results] Starting retry persistence - level=\(_levelUsed)")
                            
                            showSaveError = false
                            hasPersistedThisRound = false
                            persistRoundTransactionally(summary: _summary, levelUsed: _levelUsed)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                }
                .padding(12)
                .background(Color.red.opacity(0.10))
                .cornerRadius(8)
            }
            
            if let _summary = roundSummary 
            {
                VStack(spacing: 12) 
                {
                    HStack 
                    {
                        Text("Cards Answered").foregroundStyle(AppColors.secondaryText)
                        Spacer()
                        Text("\(_summary.cardsAnswered)").foregroundStyle(AppColors.primaryText)
                    }
                    
                    HStack 
                    {
                        Text("Cards Correct").foregroundStyle(AppColors.secondaryText)
                        Spacer()
                        Text("\(_summary.cardsCorrect)").foregroundStyle(AppColors.primaryText)
                    }
                    
                    HStack 
                    {
                        Text("Accuracy").foregroundStyle(AppColors.secondaryText)
                        Spacer()
                        Text("\(Int(_summary.accuracy * 100))%").foregroundStyle(AppColors.primaryText)
                    }
                    
                    HStack 
                    {
                        Text("Avg Response Time").foregroundStyle(AppColors.secondaryText)
                        Spacer()
                        Text("\(String(format: "%.1f", _summary.averageResponseTime))s")
                            .foregroundStyle(AppColors.primaryText)
                    }
                    
                    HStack 
                    {
                        Text("Composite Score").foregroundStyle(AppColors.secondaryText)
                        Spacer()
                        Text("\(String(format: "%.3f", _summary.compositeScore))")
                            .foregroundStyle(AppColors.primaryText)
                    }
                }
                .padding()
                .background(AppColors.background.opacity(0.5))
                .cornerRadius(8)
            }
            
            HStack 
            {
                Text("Result").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text(roundResultText).foregroundStyle(roundResultColor)
            }
            
            HStack(spacing: 12) 
            {
                Button("Next Round") 
                {
                    print("[Results] Next Round tapped")
                    guard hasPersistedThisRound else 
                    {
                        print("[Results] Next Round blocked: round not persisted yet")
                        return
                    }
                    showResults = false
                    hasPersistedThisRound = false
                    generateNewBatch()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!hasPersistedThisRound)
                
                Button("View Ladder") 
                {
                    print("[MemoryLadder] Returning to ladder view after results")
                    showResults = false
                    
                    timer?.invalidate()
                    isTimerRunning = false
                    showingFront = true
                    userAnswer = ""
                    isCorrect = nil
                    currentBatch.removeAll()
                    orderedBatch.removeAll()
                    currentCardIndex = 0
                    
                    gameStarted = false
                    showLevelDetailSheet = false
                }
                .buttonStyle(SecondaryButtonStyle())
                
                Button("Exit") 
                {
                    showResults = false
                    endSession()
                    onBack?() ?? dismiss()
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.top, 8)
        }
        .padding(20)
    }
    
    // MARK: - Helper Methods
    
    // shows the level details sheet for a specific level
    func showLevelDetails(_ level: LadderLevel) 
    {
        selectedLevel = level
        showLevelDetailSheet = true
    }
    
    // MARK: - Database Updates
    
    // batch updates flashcard progress for all answered cards in the round
    func updateAllFlashcardProgress(for cards: [LadderCard]) 
    {
        guard let _userId = sessionUserId else 
        {
            print("MemoryLadder: Missing userId, cannot update flashcard progress")
            return
        }
        
        let _answeredCards = cards.filter 
        { 
            $0.isCorrect != nil && $0.sm2Quality != nil && $0.flashcardId != nil 
        }
        
        guard !_answeredCards.isEmpty else 
        {
            print("MemoryLadder: No answered cards to update")
            return
        }
        
        print("MemoryLadder: Batch updating flashcard progress for \(_answeredCards.count) cards")

        let _scheduler = SM2Scheduler()
        
        for _card in _answeredCards 
        {
            guard let _flashcardId = _card.flashcardId,
                  let _quality = _card.sm2Quality else 
            {
                continue
            }
            
            let _evaluation = evaluationFromQuality(_quality)
            
            _scheduler.updateProgressSync(
                for: _flashcardId, 
                userId: _userId, 
                evaluation: _evaluation, 
                skipSetProgressUpdate: true
            )
            
            print("MemoryLadder: Updated flashcard_id=\(_flashcardId), quality=\(_quality)")
        }
        
        print("MemoryLadder: Batch flashcard progress update completed for \(_answeredCards.count) cards")
    }
    
    // updates set-level progress statistics
    func updateSetProgress() 
    {
        guard let _userId = sessionUserId,
              let _setId = sessionSetId else 
        { 
            return 
        }

        do 
        { 
            _ = try DatabaseManager.ensureDatabaseExists() 
        } 
        catch 
        { 
            return 
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else 
        { 
            return 
        }
        defer 
        { 
            if let _db 
            { 
                sqlite3_close(_db) 
            } 
        }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        updateSetProgressGeneralFields(db: _db, userId: _userId, setId: _setId)
        
        let _avgTimeTaken = calculateAverageTimeTaken()
        upsertUserSetProgress(
            db: _db,
            userId: _userId,
            setId: _setId,
            avgTimeTaken: _avgTimeTaken
        )
    }
    
    // updates the general aggregated fields in set_progress by aggregating from flashcard_progress
    private func updateSetProgressGeneralFields(db: OpaquePointer?, userId: Int, setId: Int) 
    {
        guard let _db = db else 
        { 
            return 
        }
        
        var _stmt: OpaquePointer?
        
        var _setTotalAttempts: Int64 = 0
        var _setCorrectAttempts: Int64 = 0
        var _setAvgDifficulty: Double = 0.0
        
        let _aggSQL = """
            SELECT 
                IFNULL(SUM(total_attempts),0),
                IFNULL(SUM(correct_attempts),0),
                IFNULL(AVG(NULLIF(avg_difficulty,0.0)),0.0)
            FROM flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id=? AND f.set_id=?;
        """
        
        if sqlite3_prepare_v2(_db, _aggSQL, -1, &_stmt, nil) == SQLITE_OK 
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW 
            {
                _setTotalAttempts = sqlite3_column_int64(_stmt, 0)
                _setCorrectAttempts = sqlite3_column_int64(_stmt, 1)
                _setAvgDifficulty = sqlite3_column_double(_stmt, 2)
            }
            sqlite3_finalize(_stmt)
        }
        
        var _dueToday: Int64 = 0
        let _dueSQL = """
            SELECT 
                SUM(CASE WHEN p.next_due_at IS NULL OR date(p.next_due_at) = date('now') THEN 1 ELSE 0 END) AS due_today
            FROM flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id=? AND f.set_id=?;
        """
        
        if sqlite3_prepare_v2(_db, _dueSQL, -1, &_stmt, nil) == SQLITE_OK 
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW 
            {
                _dueToday = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }
        
        let _upsertSQL = """
            INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today)
            VALUES (?,?,?,?,?,?,?)
            ON CONFLICT(user_id, set_id) DO UPDATE SET
                last_reviewed_at=excluded.last_reviewed_at,
                total_attempts=excluded.total_attempts,
                correct_attempts=excluded.correct_attempts,
                avg_difficulty=excluded.avg_difficulty,
                cards_due_today=excluded.cards_due_today;
        """
        
        if sqlite3_prepare_v2(_db, _upsertSQL, -1, &_stmt, nil) == SQLITE_OK 
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            sqlite3_bind_text(_stmt, 3, (_now as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(_stmt, 4, _setTotalAttempts)
            sqlite3_bind_int64(_stmt, 5, _setCorrectAttempts)
            sqlite3_bind_double(_stmt, 6, _setAvgDifficulty)
            sqlite3_bind_int64(_stmt, 7, _dueToday)
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
            
            print("[MemoryLadder] Updated set progress general fields: total_attempts=\(_setTotalAttempts), correct_attempts=\(_setCorrectAttempts), avg_difficulty=\(String(format: "%.2f", _setAvgDifficulty)), due_today=\(_dueToday)")
        }
    }
    
    // calculates average difficulty for the round
    private func calculateAverageDifficulty() -> Double 
    {
        let _answeredCards = orderedBatch.filter 
        { 
            $0.isCorrect != nil 
        }
        guard !_answeredCards.isEmpty else 
        { 
            return 0.0 
        }
        
        let _totalDifficulty = _answeredCards.reduce(0.0) 
        { sum, card in
            return sum + currentLevelData.difficulty
        }
        
        return _totalDifficulty / Double(_answeredCards.count)
    }
    
    // calculates average time taken for the round
    func calculateAverageTimeTaken() -> Double 
    {
        let _responseTimes = orderedBatch.compactMap 
        { 
            $0.responseTime 
        }
        guard !_responseTimes.isEmpty else 
        { 
            return 0.0 
        }
        
        return _responseTimes.reduce(0, +) / Double(_responseTimes.count)
    }
    
    // upserts set_progress record with memory ladder specific fields only
    private func upsertUserSetProgress(
        db: OpaquePointer?,
        userId: Int,
        setId: Int,
        avgTimeTaken: Double
    ) 
    {
        guard let _db = db else 
        { 
            return 
        }
        
        var _stmt: OpaquePointer?
        
        let _selectSQL = "SELECT avg_time_taken_memoryLadder, sessions_count_memory_ladder FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        
        var _existingAvgTimeTaken = 0.0
        var _existingSessionsCount = 0
        var _existingRecordFound = false
        
        if sqlite3_prepare_v2(_db, _selectSQL, -1, &_stmt, nil) == SQLITE_OK 
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            
            if sqlite3_step(_stmt) == SQLITE_ROW 
            {
                _existingAvgTimeTaken = sqlite3_column_double(_stmt, 0)
                _existingSessionsCount = Int(sqlite3_column_int64(_stmt, 1))
                _existingRecordFound = true
            }
            sqlite3_finalize(_stmt)
        }
        
        let _newSessionsCount = _existingSessionsCount + 1
        let _newAvgTimeTaken: Double
        
        if _existingRecordFound && _existingSessionsCount > 0 
        {
            _newAvgTimeTaken = (_existingAvgTimeTaken * Double(_existingSessionsCount) + avgTimeTaken) / Double(_newSessionsCount)
        } 
        else 
        {
            _newAvgTimeTaken = avgTimeTaken
        }
        
        let _upsertSQL = """
            INSERT INTO set_progress (
                user_id, set_id, avg_time_taken_memoryLadder, sessions_count_memory_ladder, last_reviewed_at
            ) VALUES (?, ?, ?, ?, ?)
            ON CONFLICT(user_id, set_id) DO UPDATE SET
                avg_time_taken_memoryLadder = excluded.avg_time_taken_memoryLadder,
                sessions_count_memory_ladder = excluded.sessions_count_memory_ladder,
                last_reviewed_at = excluded.last_reviewed_at
        """
        
        if sqlite3_prepare_v2(_db, _upsertSQL, -1, &_stmt, nil) == SQLITE_OK 
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            sqlite3_bind_double(_stmt, 3, _newAvgTimeTaken)
            sqlite3_bind_int64(_stmt, 4, sqlite3_int64(_newSessionsCount))
            sqlite3_bind_text(_stmt, 5, (_now as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(_stmt) == SQLITE_DONE 
            {
                print("[MemoryLadder] Updated set progress: avg_time=\(String(format: "%.2f", _newAvgTimeTaken)), sessions=\(_newSessionsCount)")
            }
            sqlite3_finalize(_stmt)
        }
    }
    
    // maps sm-2 quality score to evaluation for scheduler updates
    private func evaluationFromQuality(_ q: Int) -> Evaluation 
    {
        switch q 
        {
        case 5: 
            return Evaluation(score: .perfect)
        case 4: 
            return Evaluation(score: .good)
        case 3: 
            return Evaluation(score: .hard)
        case 2: 
            return Evaluation(score: .nearMiss)
        default: 
            return Evaluation(score: .blackout)
        }
    }
}
