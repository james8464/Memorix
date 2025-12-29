// humanised

import SwiftUI
import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct MemoryLadder: View 
{
    let set: FlashcardSet
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) var dismiss
    
    @State var currentLevel: Int = 1
    @State var currentBatch: [LadderCard] = []
    @State var orderedBatch: [LadderCard] = []
    @State var currentCardIndex: Int = 0
    @State var availableCards: [Flashcard] = []
    @State var showingFront: Bool = true
    @State var isLoading: Bool = true
    
    @State var sessionUserId: Int? = nil
    @State var sessionSetId: Int? = nil
    @State var currentSessionId: Int64? = nil
    @State var currentRoundId: Int64? = nil
    @State var sessionEnded: Bool = false
    
    @State var roundScore: Double = 0.0
    @State var totalScore: Double = 0.0
    @State var roundResult: RoundResult? = nil
    @State var roundSummary: RoundSummary? = nil
    @State var hasPersistedThisRound: Bool = false
    
    @State var timer: Timer? = nil
    @State var timeRemaining: TimeInterval = 0
    @State var isTimerRunning: Bool = false
    @State var currentCardStartTime: Date? = nil
    @State var showResults: Bool = false
    @State var showSaveError: Bool = false
    @State var saveErrorMessage: String = ""
    @State var gameStarted: Bool = false
    @State var gameEnded: Bool = false
    @State var isCorrect: Bool? = nil
    @State var levelOffsets: [CGSize] = []
    @State var hoveredNodeId: Int? = nil
    @State var showLevelDetailSheet: Bool = false
    @State var selectedLevel: LadderLevel? = nil
    
    // MARK: - Multiple Choice State (Quiz-style)
    @State var answerOptions: [String] = []
    @State var selectedAnswerIndex: Int? = nil
    @State var isAnswerCorrect: Bool? = nil
    @State var allAvailableCards: [Flashcard] = []
    
    // MARK: - Algorithm Properties
    @State var userTheta: Double = 0.0
    @State var cardDifficulty: [Int: Double] = [:]
    @State var targetProbability: Double = 0.7
    @State var scoringWeights: (urgency: Double, gap: Double, stability: Double, novelty: Double) = (1.0, 1.0, 1.0, 1.0)
    @State var promotionWeights: (accuracy: Double, timing: Double, consistency: Double) = (1.0, 0.5, 0.3)
    
    // MARK: - Background State
    @State var isBackgrounded: Bool = false
    @State var pauseTimestamp: Date? = nil
    @State var sm2Snapshots: [Int: Any] = [:]
    @State var flashcardIds: [String: Int] = [:]
    @State var totalMsBudget: Double = 0.0
    @State var effectiveBatchSize: Int = 0
    @State var roundAborted: Bool = false
    
    
    // MARK: - Computed Properties
    
    // get the current level data from the levels array
    var currentLevelData: LadderLevel 
    {
        LadderLevel.levels.first 
        { 
            $0.id == currentLevel 
        } ?? LadderLevel.levels[0]
    }
    
    // get the current card being displayed
    var currentCard: LadderCard? 
    {
        guard orderedBatch.indices.contains(currentCardIndex) else 
        { 
            return nil 
        }
        return orderedBatch[currentCardIndex]
    }
    
    // format the round result as text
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
    
    // get the colour for the round result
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
    
    // get the button text based on the round result
    var buttonText: String 
    {
        switch roundResult 
        {
        case .promote:
            return "Next Round"
        case .demote:
            return "Continue"
        case .hold:
            return "Try Again"
        case .none:
            return "Next Round"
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

            
        }
        .onAppear 
        {
            loadGameData()
            
            DispatchQueue.main.async 
            {
                if levelOffsets.isEmpty 
                {
                    levelOffsets = LadderLevel.levels.map 
                    {
                        _level in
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
            {
                _ in
                handleBackground()
            }
            
            NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification,
                object: nil,
                queue: .main
            ) 
            {
                _ in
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
            if let _level = selectedLevel
            {
                levelDetailSheet(for: _level)
            }
        }
        .sheet(isPresented: $showResults) 
        {
            resultsSheetView
        }
    }
    
    
    // MARK: - Game End View
    
    private var gameEndView: some View 
    {
        VStack(spacing: 30) 
        {
            Text("Memory Ladder Complete!")
                .font(.largeTitle)
                .fontWeight(.bold)
                .foregroundColor(AppColors.primaryText)
            
            Text("You reached round \(currentLevel)")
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
                            showSaveError = false
                            hasPersistedThisRound = false
                            Task
                            {
                                await retrySaveRound()
                            }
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
                Button(buttonText) 
                {
                    guard hasPersistedThisRound else 
                    {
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
                    guard hasPersistedThisRound else 
                    {
                        return
                    }
                    showResults = false
                    
                    timer?.invalidate()
                    isTimerRunning = false
                    showingFront = true
                    isCorrect = nil
                    currentBatch.removeAll()
                    orderedBatch.removeAll()
                    currentCardIndex = 0
                    
                    gameStarted = false
                    showLevelDetailSheet = false
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(!hasPersistedThisRound)
                
            }
            .padding(.top, 8)
        }
        .padding(20)
    }
    
    // MARK: - Helper Methods
    
    // show the level details sheet for a specific level
    func showLevelDetails(_ level: LadderLevel) 
    {
        selectedLevel = level
        showLevelDetailSheet = true
    }
    
    // MARK: - Database Updates
    
    // update set-level progress statistics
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
        
        // update set progress with aggregated data
        updateSetProgressStats(userId: _userId, setId: _setId, db: _db)
        
        // update average time taken
        let _avgTimeTaken = calculateAverageTimeTaken()
        updateUserSetProgress(userId: _userId, setId: _setId, avgTimeTaken: _avgTimeTaken, db: _db)
    }
    
    // update set progress statistics from flashcard_progress data
    private func updateSetProgressStats(userId: Int, setId: Int, db: OpaquePointer?)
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
        }
    }
    
    // update user set progress with average time taken
    private func updateUserSetProgress(userId: Int, setId: Int, avgTimeTaken: Double, db: OpaquePointer?)
    {
        guard let _db = db else
        {
            return
        }
        
        var _stmt: OpaquePointer?
        
        // count actual sessions from ladder_sessions table
        let _countSQL = "SELECT COUNT(*) FROM ladder_sessions WHERE user_id=? AND set_id=?;"
        var _actualSessionsCount = 0
        
        if sqlite3_prepare_v2(_db, _countSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _actualSessionsCount = Int(sqlite3_column_int64(_stmt, 0))
            }
            sqlite3_finalize(_stmt)
        }
        
        let _selectSQL = "SELECT avg_time_taken_ML FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        
        var _existingAvgTimeTaken = 0.0
        var _existingRecordFound = false
        
        if sqlite3_prepare_v2(_db, _selectSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _existingAvgTimeTaken = sqlite3_column_double(_stmt, 0)
                _existingRecordFound = true
            }
            sqlite3_finalize(_stmt)
        }
        
        let _newAvgTimeTaken: Double
        
        if _existingRecordFound && _actualSessionsCount > 1
        {
            _newAvgTimeTaken = (_existingAvgTimeTaken * Double(_actualSessionsCount - 1) + avgTimeTaken) / Double(_actualSessionsCount)
        }
        else
        {
            _newAvgTimeTaken = avgTimeTaken
        }
        
        let _upsertSQL = """
            INSERT INTO set_progress (
                user_id, set_id, avg_time_taken_ML, sessions_count_ML, last_reviewed_at
            ) VALUES (?, ?, ?, ?, ?)
            ON CONFLICT(user_id, set_id) DO UPDATE SET
                avg_time_taken_ML = excluded.avg_time_taken_ML,
                sessions_count_ML = excluded.sessions_count_ML,
                last_reviewed_at = excluded.last_reviewed_at
        """
        
        if sqlite3_prepare_v2(_db, _upsertSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            let _now = ISO8601DateFormatter().string(from: Date())
            
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            sqlite3_bind_double(_stmt, 3, _newAvgTimeTaken)
            sqlite3_bind_int64(_stmt, 4, sqlite3_int64(_actualSessionsCount))
            sqlite3_bind_text(_stmt, 5, (_now as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            _ = sqlite3_step(_stmt)
            sqlite3_finalize(_stmt)
        }
    }
    
    // calculate average time taken from current batch
    private func calculateAverageTimeTaken() -> Double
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
    
    // MARK: - Time-Adjusted Difficulty Calculation
    
    // calculate time-adjusted difficulty using a sophisticated mathematical formula
    // that considers response time relative to available time without drastically changing base difficulty
    func calculateTimeAdjustedDifficulty(
        sm2Quality: Int,
        responseTime: TimeInterval,
        timeLimit: TimeInterval
    ) -> Double
    {
        // handle edge cases
        guard timeLimit > 0, responseTime >= 0 else
        {
            return Double(sm2Quality)
        }
        
        // use SM2 quality as base difficulty (1-5 scale)
        let _baseDifficulty = Double(sm2Quality)
        
        // calculate time ratio (0.0 = instant, 1.0 = used all time, >1.0 = overtime)
        let _timeRatio = responseTime / timeLimit
        
        // time adjustment factor (maximum 0.5 points on 1-5 scale)
        let _maxAdjustment = 0.5
        
        // linear time-based adjustment:
        // - timeRatio = 0.0 (instant) → adjustment = 0.0 → difficulty = baseDifficulty
        // - timeRatio = 1.0 (100% time) → adjustment = -0.5 → difficulty = baseDifficulty - 0.5
        // this creates a direct linear relationship where penalty grows with time used
        let _timeAdjustment = -_maxAdjustment * _timeRatio
        
        // apply adjustment to base difficulty
        let _adjustedDifficulty = _baseDifficulty + _timeAdjustment
        
        // clamp to valid range [1.0, 5.0]
        return max(1.0, min(5.0, _adjustedDifficulty))
    }
    
    
    // map sm-2 quality score to evaluation for scheduler updates
    // uses centralised method from LadderCard extension (DRY principle)
    private func evaluationFromQuality(_ q: Int) -> Evaluation 
    {
        return LadderCard.evaluationFromQuality(q)
    }
}
