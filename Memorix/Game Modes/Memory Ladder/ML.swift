/*
 * Converted to SQLite.swift
 *
 * Main changes:
 * - Replaced `import SQLite3` with `import SQLite`
 * - Removed `SQLITE_TRANSIENT` constant (not needed with SQLite.swift)
 * - Replaced `OpaquePointer?` database handles with `Connection?` from SQLite.swift
 * - Replaced `sqlite3_open`/`sqlite3_close` with `Connection(path)` initialization
 * - Replaced `sqlite3_exec` with `db.run(sql)` for executing SQL statements
 * - Replaced `sqlite3_prepare_v2`/`sqlite3_step`/`sqlite3_finalize` with `db.prepare()` and row iteration
 * - Replaced `sqlite3_column_*` with row index access
 * - Replaced `sqlite3_bind_*` with parameter binding in `db.prepare()` and `db.run()`
 * - All SQL execution now uses raw SQL strings via `db.run()` or `db.prepare()` to keep code readable and "A-Level friendly"
 */

// humanised

import SwiftUI
import Foundation
import SQLite

struct MemoryLadder: SwiftUI.View 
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
    @State var roundsCompleted: Int = 0
    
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
    
    var body: some SwiftUI.View 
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
    
    private var gameEndView: some SwiftUI.View 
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
    
    private var resultsSheetView: some SwiftUI.View 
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
        
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        { 
            return 
        }
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")
        
        // update set progress with aggregated data
        updateSetProgressStats(userId: _userId, setId: _setId, db: _db)
        
        // update average time taken
        let _avgTimeTaken = calculateAverageTimeTaken()
        updateUserSetProgress(userId: _userId, setId: _setId, avgTimeTaken: _avgTimeTaken, db: _db)
    }
    
    // SQLite.swift: Converted to use Connection? and db.prepare()/db.run()
    // update set progress statistics from flashcard_progress data
    private func updateSetProgressStats(userId: Int, setId: Int, db: Connection?)
    {
        guard let _db = db else
        {
            return
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        var _setTotalAttempts: Int64 = 0
        var _setCorrectAttempts: Int64 = 0
        var _setAvgDifficulty: Double = 0.0
        
        // get all flashcard IDs for this set
        var _flashcardIds: [Int64] = []
        let _getFlashcardIdsSQL = "SELECT id FROM flashcards WHERE set_id=?;"
        if let _stmt = try? _db.prepare(_getFlashcardIdsSQL, setId)
        {
            for _row in _stmt
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                if let _id = _row[0] as? Int64
                {
                    _flashcardIds.append(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _flashcardIds.append(Int64(_id))
                }
            }
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // calculate totals for each flashcard
        var _totalSum: Int64 = 0
        var _correctSum: Int64 = 0
        var _difficultySum: Double = 0.0
        var _difficultyCount: Int64 = 0
        
        for _flashcardId in _flashcardIds
        {
            let _getProgressSQL = "SELECT total_attempts, correct_attempts, avg_difficulty FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
            let _progressStmt = try? _db.prepare(_getProgressSQL, userId, _flashcardId)
            if let _row = _progressStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double)
                var _attempts: Int64 = 0
                if let _a = _row[0] as? Int64
                {
                    _attempts = _a
                }
                else if let _a = _row[0] as? Int
                {
                    _attempts = Int64(_a)
                }
                
                var _correct: Int64 = 0
                if let _c = _row[1] as? Int64
                {
                    _correct = _c
                }
                else if let _c = _row[1] as? Int
                {
                    _correct = Int64(_c)
                }
                
                var _difficulty: Double = 0.0
                if let _d = _row[2] as? Double
                {
                    _difficulty = _d
                }
                else if let _d = _row[2] as? Int64
                {
                    _difficulty = Double(_d)
                }
                else if let _d = _row[2] as? Int
                {
                    _difficulty = Double(_d)
                }
                
                _totalSum += _attempts
                _correctSum += _correct
                if _difficulty > 0.0
                {
                    _difficultySum += _difficulty
                    _difficultyCount += 1
                }
            }
        }
        
        _setTotalAttempts = _totalSum
        _setCorrectAttempts = _correctSum
        if _difficultyCount > 0
        {
            _setAvgDifficulty = _difficultySum / Double(_difficultyCount)
        }
        else
        {
            _setAvgDifficulty = 0.0
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // calculate due cards for this set
        var _dueToday: Int64 = 0
        let _now = ISO8601DateFormatter().string(from: Date())
        
        for _flashcardId in _flashcardIds
        {
            let _getDueSQL = "SELECT next_due_at FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
            let _dueStmt = try? _db.prepare(_getDueSQL, userId, _flashcardId)
            if let _row = _dueStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_text)
                if let _dueAt = _row[0] as? String
                {
                    if _dueAt <= _now
                    {
                        _dueToday += 1
                    }
                }
                else
                {
                    // NULL means card is due
                    _dueToday += 1
                }
            }
            else
            {
                // no progress record means card is due
                _dueToday += 1
            }
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // simple upsert for set_progress - check if exists first
        var _setProgressExists = false
        let _checkExistsSQL = "SELECT id FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        let _checkStmt = try? _db.prepare(_checkExistsSQL, userId, setId)
        if let _row = _checkStmt?.makeIterator().next()
        {
            _setProgressExists = true
        }
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        if _setProgressExists
        {
            // update existing record
            let _updateSQL = "UPDATE set_progress SET last_reviewed_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=?, cards_due_today=? WHERE user_id=? AND set_id=?;"
            _ = try? _db.run(_updateSQL, _now, _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday, userId, setId)
        }
        else
        {
            // insert new record
            let _insertSQL = "INSERT INTO set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today) VALUES (?,?,?,?,?,?,?);"
            _ = try? _db.run(_insertSQL, userId, setId, _now, _setTotalAttempts, _setCorrectAttempts, _setAvgDifficulty, _dueToday)
        }
    }
    
    // SQLite.swift: Converted to use Connection? and db.prepare()/db.run()
    // update user set progress with average time taken
    private func updateUserSetProgress(userId: Int, setId: Int, avgTimeTaken: Double, db: Connection?)
    {
        guard let _db = db else
        {
            return
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // count actual sessions from ladder_sessions table
        let _countSQL = "SELECT COUNT(*) FROM ladder_sessions WHERE user_id=? AND set_id=?;"
        var _actualSessionsCount = 0
        
        let _countStmt = try? _db.prepare(_countSQL, userId, setId)
        if let _row = _countStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
            if let _count = _row[0] as? Int64
            {
                _actualSessionsCount = Int(_count)
            }
            else if let _count = _row[0] as? Int
            {
                _actualSessionsCount = _count
            }
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let _selectSQL = "SELECT avg_time_taken_ML FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        var _existingAvgTimeTaken = 0.0
        var _existingRecordFound = false
        
        let _selectStmt = try? _db.prepare(_selectSQL, userId, setId)
        if let _row = _selectStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_double)
            if let _avg = _row[0] as? Double
            {
                _existingAvgTimeTaken = _avg
                _existingRecordFound = true
            }
            else if let _avg = _row[0] as? Int64
            {
                _existingAvgTimeTaken = Double(_avg)
                _existingRecordFound = true
            }
            else if let _avg = _row[0] as? Int
            {
                _existingAvgTimeTaken = Double(_avg)
                _existingRecordFound = true
            }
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
        
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        let _now = ISO8601DateFormatter().string(from: Date())
        
        if _existingRecordFound
        {
            // update existing record
            let _updateSQL = "UPDATE set_progress SET avg_time_taken_ML=?, sessions_count_ML=?, last_reviewed_at=? WHERE user_id=? AND set_id=?;"
            _ = try? _db.run(_updateSQL, _newAvgTimeTaken, _actualSessionsCount, _now, userId, setId)
        }
        else
        {
            // insert new record
            let _insertSQL = "INSERT INTO set_progress (user_id, set_id, avg_time_taken_ML, sessions_count_ML, last_reviewed_at) VALUES (?, ?, ?, ?, ?);"
            _ = try? _db.run(_insertSQL, userId, setId, _newAvgTimeTaken, _actualSessionsCount, _now)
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
