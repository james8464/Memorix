import SwiftUI
import Foundation


struct MemoryLadder: SwiftUI.View //OBJECTIVE GM-4.1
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
    @State var flashcardSM2Progress: [Int: Any] = [:]
    @State var flashcardIds: [String: Int] = [:]
    @State var totalMsBudget: Double = 0.0
    @State var effectiveBatchSize: Int = 0
    @State var roundAborted: Bool = false

    var currentLevelData: LadderLevel
    {
        LadderLevel.levels.first
        {
            $0.id == currentLevel
        } ?? LadderLevel.levels[0]
    }


    var currentCard: LadderCard?
    {
        return orderedBatch[currentCardIndex]
    }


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
            return AppColours.secondaryText
        }
    }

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

    var body: some SwiftUI.View
    {
        ZStack
        {
            AppColours.background
                .ignoresSafeArea()

            if isLoading
            {
                ProgressView("Loading Memory Ladder...")
                    .font(.title2)
                    .foregroundColor(AppColours.primaryText)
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
                        CGSize(width: CGFloat.random(in: -30...30), height: CGFloat.random(in: -20...20))
                    }
                }
            }

            NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main)
            {
                _ in
                handleBackground()
            }

            NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main)
            {
                _ in
                handleForeground()
            }
        }
        .onDisappear
        {
            NotificationCenter.default.removeObserver(self, name: NSApplication.didResignActiveNotification, object: nil)
            NotificationCenter.default.removeObserver(self, name: NSApplication.didBecomeActiveNotification, object: nil)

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

    private var gameEndView: some SwiftUI.View
    {
        VStack(spacing: 30)
        {
            Text("Memory Ladder Complete!")
                .font(.largeTitle)
                .fontWeight(.bold)
                .foregroundColor(AppColours.primaryText)

            Text("You reached round \(currentLevel)")
                .font(.title2)
                .foregroundColor(AppColours.secondaryText)

            Text("Total Score: \(Int(totalScore))")
                .font(.title3)
                .foregroundColor(AppColours.accentColor)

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
        .background(AppColours.background)
        .cornerRadius(16)
        .shadow(radius: 10)
    }


    private var resultsSheetView: some SwiftUI.View
    {
        VStack(spacing: 20)
        {
            Text("Round Results")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(AppColours.primaryText)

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
                            Text(saveErrorMessage.isEmpty ? "We couldn't save your round. You can retry now." : saveErrorMessage)
                            .font(.caption)
                            .foregroundColor(AppColours.secondaryText)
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
                        Text("Cards Answered").foregroundStyle(AppColours.secondaryText)
                        Spacer()
                        Text("\(_summary.cardsAnswered)").foregroundStyle(AppColours.primaryText)
                    }


                    HStack
                    {
                        Text("Cards Correct").foregroundStyle(AppColours.secondaryText)
                        Spacer()
                        Text("\(_summary.cardsCorrect)").foregroundStyle(AppColours.primaryText)
                    }

                    HStack
                    {
                        Text("Accuracy").foregroundStyle(AppColours.secondaryText)
                        Spacer()
                        Text("\(Int(_summary.accuracy * 100))%").foregroundStyle(AppColours.primaryText)
                    }

                    HStack
                    {
                        Text("Avg Response Time").foregroundStyle(AppColours.secondaryText)
                        Spacer()
                        Text("\(String(format: "%.1f", _summary.averageResponseTime))s")
                            .foregroundStyle(AppColours.primaryText)
                    }

                    HStack
                    {
                        Text("Composite Score").foregroundStyle(AppColours.secondaryText)
                        Spacer()
                        Text("\(String(format: "%.3f", _summary.compositeScore))")
                            .foregroundStyle(AppColours.primaryText)
                    }
                }
                .padding()
                .background(AppColours.background.opacity(0.5))
                .cornerRadius(8)
            }

            HStack
            {
                Text("Result").foregroundStyle(AppColours.secondaryText)
                Spacer()
                Text(roundResultText).foregroundStyle(roundResultColor)
            }

            HStack(spacing: 12)
            {
                Button(buttonText)
                {
                    showResults = false
                    hasPersistedThisRound = false
                    generateNewBatch()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!hasPersistedThisRound)

                Button("View Ladder")
                {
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


    func showLevelDetails(_ level: LadderLevel)
    {
        selectedLevel = level
        showLevelDetailSheet = true
    }

}


extension MemoryLadder
{
    var gameStartView: some View
    {
        VStack(spacing: 0)
        {
            HStack(spacing: 12)
            {
                Button(action:
                {
                    onBack?() ?? dismiss()
                })
                {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppColours.primaryText)
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)

                Text(set.name)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(AppColours.primaryText)

                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 8)

            ladderVisualization(hoveredNodeId: $hoveredNodeId)

            Spacer()
        }
        .background(Color.clear)
    }

    // MARK: - Ladder Visualisation

    func ladderVisualization(hoveredNodeId: Binding<Int?>) -> some View //OBJECTIVE GM-4.6
    {
        GeometryReader
        {
            _geometry in
            ZStack
            {
                ladderPath(in: _geometry)

                ForEach(LadderLevel.levels)
                {
                    _level in
                    ladderNode(for: _level, in: _geometry, hoveredNodeId: hoveredNodeId)
                }
            }
        }
        .frame(maxHeight: .infinity)
        .padding(.horizontal, 32)
        .padding(.vertical, 48)
    }


    func ladderPath(in geometry: GeometryProxy) -> some View
    {
        let _width = geometry.size.width
        let _height = geometry.size.height
        let _levelCount = LadderLevel.levels.count

        return Path
        {
            _path in
            // create a winding path from bottom-left to top-right
            let _startX = _width * 0.1
            let _endX = _width * 0.9
            let _stepX = (_endX - _startX) / CGFloat(_levelCount - 1)

            // define absolute positions: start near bottom, end near top
            let _bottomMargin: CGFloat = 30  // margin from bottom
            let _topMargin: CGFloat = 30     // margin from top
            let _startY = _height - _bottomMargin  // first node position
            let _endY = _topMargin                // last node position
            let _stepY = (_startY - _endY) / CGFloat(_levelCount - 1)

            // calculate all node positions first to ensure proper constraints
            var _nodePositions: [CGPoint] = []

            for _i in 0..<_levelCount
            {
                let _baseX = _startX + CGFloat(_i) * _stepX
                // position nodes evenly from bottom to top
                let _baseY = _startY - CGFloat(_i) * _stepY

                // add some winding to the path
                let _offsetX = sin(CGFloat(_i) * 0.8) * 30
                let _adjustedX = _baseX + _offsetX

                // add random offset if available
                let _finalX = _adjustedX + (levelOffsets.count > _i ? levelOffsets[_i].width : 0)
                let _finalY = _baseY + (levelOffsets.count > _i ? levelOffsets[_i].height : 0)

                _nodePositions.append(CGPoint(x: _finalX, y: _finalY))
            }

            // ensure no node is lower than a previous node and maintain minimum vertical spacing
            for _i in 1..<_nodePositions.count
            {
                let _minY = _nodePositions[_i-1].y - 40 // minimum 40pt vertical spacing
                if _nodePositions[_i].y > _minY
                {
                    _nodePositions[_i].y = _minY
                }
            }

            // draw the path connecting the nodes
            _path.move(to: _nodePositions[0])
            for _i in 1..<_nodePositions.count
            {
                _path.addLine(to: _nodePositions[_i])
            }
        }
        .stroke(AppColours.accentColor, lineWidth: 2)
        .shadow(color: AppColours.accentColor.opacity(0.2), radius: 4, x: 0, y: 2)
    }


    func ladderNode(for level: LadderLevel, in geometry: GeometryProxy, hoveredNodeId: Binding<Int?>) -> some View
    {
        let _index = LadderLevel.levels.firstIndex
        {
            $0.id == level.id
        } ?? 0
        let _position = calculateNodePosition(for: _index, in: geometry)

        let _isUnlocked = level.id <= currentLevel
        let _isCurrent = level.id == currentLevel
        let _isHovered = hoveredNodeId.wrappedValue == level.id

        return Button(action:
        {
            if _isUnlocked
            {
                showLevelDetails(level)
            }
        })
        {
            ZStack
            {
                Circle()
                    .fill(_isUnlocked ?
                        (_isCurrent ? AppColours.accentColor :
                         (_isHovered ? AppColours.accentColor.opacity(0.9) : AppColours.accentColor.opacity(0.7))) :
                        Color.secondary.opacity(0.2))
                    .frame(width: 44, height: 44)
                    .overlay(Circle() .stroke(_isCurrent ? Color.white : (_isHovered ? AppColours.accentColor : Color.secondary.opacity(0.3)), lineWidth: _isCurrent ? 2 : 1))
                    .shadow(color: _isCurrent ? AppColours.accentColor.opacity(0.3) :
                            (_isHovered ? AppColours.accentColor.opacity(0.2) : Color.black.opacity(0.1)),
                            radius: _isCurrent ? 8 : (_isHovered ? 6 : 2),
                            x: 0, y: _isCurrent ? 4 : (_isHovered ? 3 : 1))

                if _isUnlocked
                {
                    Text("\(level.id)")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(_isCurrent ? .white : AppColours.primaryText)
                }
                else
                {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                }
            }
        }
        .buttonStyle(PlainButtonStyle())
        .onHover
        {
            _hovering in
            withAnimation(.easeInOut(duration: 0.2))
            {
                hoveredNodeId.wrappedValue = _hovering ? level.id : nil
            }
        }
        .scaleEffect(_isHovered ? 1.05 : 1.0)
        .animation(.easeInOut(duration: 0.2), value: _isHovered)
        .position(x: _position.x, y: _position.y)
        .disabled(!_isUnlocked)
        .accessibilityLabel(_isUnlocked ? "Round \(level.id)" : "Round \(level.id) - Locked")
        .accessibilityHint(_isUnlocked ? "Tap to view round details" : "Complete previous rounds to unlock")
    }

    // MARK: - Level Detail Sheet

    func levelDetailSheet(for level: LadderLevel) -> some View
    {
        VStack(spacing: 0)
        {
            VStack(spacing: 12)
            {
                VStack(spacing: 6)
                {
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(AppColours.accentColor)

                    Text(level.name)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.primary)

                    Text("Round \(level.id)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 20)
            .padding(.horizontal, 20)
            .padding(.bottom, 12)

            VStack(spacing: 16)
            {
                VStack(spacing: 8)
                {
                    HStack
                    {
                        Text("Difficulty")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(level.difficulty * 100))%")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                    }


                    ProgressView(value: level.difficulty)
                        .progressViewStyle(LinearProgressViewStyle(tint: AppColours.accentColor))
                        .scaleEffect(x: 1, y: 1.5, anchor: .center)
                }


                VStack(spacing: 12)
                {
                    detailRow(title: "Time per card", value: "\(Int(level.timeLimit))s", icon: "clock")
                    detailRow(title: "Cards per round", value: "\(level.batchSize)", icon: "rectangle.stack")

                    if level.id > 1
                    {
                        detailRow(title: "Previous round", value: LadderLevel.levels.first
                        {
                            $0.id == level.id - 1
                        }?.name ?? "Unknown", icon: "arrow.down")
                    }

                    if level.id < LadderLevel.levels.count
                    {
                        detailRow(title: "Next round", value: LadderLevel.levels.first
                        {
                            $0.id == level.id + 1
                        }?.name ?? "Unknown", icon: "arrow.up")
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)

            VStack(spacing: 8)
            {
                Button(action:
                {
                    currentLevel = level.id
                    showLevelDetailSheet = false
                    startGame()
                })
                {
                    HStack(spacing: 6)
                    {
                        Image(systemName: "play.fill")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Start Round")
                            .font(.body.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .fill(AppColours.accentColor))
                }
                .buttonStyle(.plain)

                Button("Cancel")
                {
                    showLevelDetailSheet = false
                }
                .font(.body.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(height: 36)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .background(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial))
        .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColours.strongBorderColor, lineWidth: 1))
        .frame(maxWidth: 420)
        .shadow(color: AppColours.shadowColor, radius: 20, x: 0, y: 10)
    }

    func detailRow(title: String, value: String, icon: String? = nil) -> some View
    {
        HStack(spacing: 10)
        {
            if let _icon = icon
            {
                Image(systemName: _icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 16, alignment: .center)
            }

            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            Spacer()

            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
        }
        .padding(.vertical, 2)
    }

    // MARK: - Main Game View (Matches FlashcardReview Design)

    var gameView: some View
    {
        VStack(spacing: 18)
        {
            topBar
            Spacer(minLength: 8)
            cardArea
            controls
            progressButtons
            Spacer(minLength: 8)
        }
        .padding(20)
    }

    var ladderView: some View
    {
        VStack(spacing: 8)
        {
            Text("Memory Ladder")
                .font(.headline)
                .foregroundColor(AppColours.primaryText)

            ForEach(LadderLevel.levels.reversed())
            {
                _level in
                ladderLevelView(level: _level)
            }
        }
        .padding()
        .background(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true) .fill(AppColours.cardBackground) .stroke(AppColours.borderColor, lineWidth: 1))
    }

    func ladderLevelView(level: LadderLevel) -> some View
    {
        HStack
        {
            Text(level.name)
                .font(.caption)
                .foregroundColor(level.id == currentLevel ? AppColours.accentColor : AppColours.secondaryText)

            Spacer()

            if level.id == currentLevel
            {
                Image(systemName: "arrow.right.circle.fill")
                    .foregroundColor(AppColours.accentColor)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true) .fill(level.id == currentLevel ? AppColours.accentColor.opacity(0.2) : Color.clear))
    }

    // MARK: - Top Bar (Matches FlashcardReview Design)


    private var topBar: some View
    {
        HStack(spacing: 12)
        {
            Button(action:
            {
                // allow exit if: game not started, game ended, or round successfully persisted
                endSession()
                // go back to ladder view (not AllSetsView)
                gameStarted = false
            })
            {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle((!gameStarted || gameEnded || hasPersistedThisRound) ? AppColours.primaryText : AppColours.primaryText.opacity(0.3))
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            .disabled(!(!gameStarted || gameEnded || hasPersistedThisRound))

            Text(set.name)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(AppColours.primaryText)

            Spacer()

            HStack(spacing: 16)
            {
                VStack(alignment: .trailing, spacing: 2)
                {
                    Text("\(Int(timeRemaining))s")
                        .monospacedDigit()
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(timeRemaining <= 5 ? .red : AppColours.accentColor)
                    Text("Time")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .trailing, spacing: 2)
                {
                    Text("\(Int(roundScore * 100))%")
                        .monospacedDigit()
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppColours.accentColor)
                    Text("Score")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .trailing, spacing: 2)
                {
                    Text("\(currentCardIndex + 1) / \(orderedBatch.count)")
                        .monospacedDigit()
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppColours.secondaryText)
                    Text("Progress")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }


                VStack(alignment: .trailing, spacing: 2)
                {
                    Text("\(currentLevel)")
                        .monospacedDigit()
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppColours.accentColor)
                    Text("Round")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 10)
                .background(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                        .fill(Color.clear) .glassEffect(.regular, in: .rect(cornerRadius: 20)))
            }
        }
    }

    // MARK: - Card Area (Question Only - No Flip)


    private var cardArea: some View
    {
        ZStack
        {
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .fill(Color.clear)
                .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
                .overlay(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                        .stroke(AppColours.borderColor, lineWidth: 1))
            Group
            {
                if let _currentCard = orderedBatch.indices.contains(currentCardIndex) ? orderedBatch[currentCardIndex] : nil
                {
                    VStack(spacing: 12)
                    {
                        // Display media if available
                        if let termMediaPath = _currentCard.flashcard.termMediaPath, !termMediaPath.isEmpty
                        {
                            let _ = print("[MemoryLadder] Rendering MediaDisplayView for term, path: \(termMediaPath)")
                            MediaDisplayView(mediaPath: termMediaPath, context: .term)
                                .padding(.horizontal, 20)
                        }
                        else
                        {
                            let _ = print("[MemoryLadder] No media to display. termMediaPath: \(_currentCard.flashcard.termMediaPath ?? "nil")")
                        }

                    Text(parseSavedMarkup(_currentCard.flashcard.term))
                        .lineLimit(6)
                        .minimumScaleFactor(0.7)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .frame(maxWidth: .infinity, alignment: .center)
                    }
                        .padding(.vertical, 40)
                }
                else
                {
                    VStack(spacing: 8)
                    {
                        Image(systemName: "rectangle.stack")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(AppColours.secondaryText)
                        Text("No cards in this set")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(AppColours.tertiaryText)
                    }
                }
            }
        }
        .frame(maxWidth: 820)
        .frame(height: 420)
        .shadow(color: AppColours.textShadowColor, radius: 20, x: 0, y: 12)
    }

    // MARK: - Answer Options (Quiz-style Multiple Choice)

    private var controls: some View
    {
        answerOptionsView()
    }


    @ViewBuilder func answerOptionsView() -> some View
    {
        let _columns = [GridItem(.flexible(minimum: 140), spacing: 14), GridItem(.flexible(minimum: 140), spacing: 14)]

        LazyVGrid(columns: _columns, spacing: 14)
        {
            ForEach(answerOptions.indices, id: \.self)
            {
                _optionIndex in
                let _optionText = answerOptions[_optionIndex]

                Button(action:
                {
                    selectAnswerOption(index: _optionIndex)
                })
                {
                    ZStack(alignment: .leading)
                    {
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .fill(optionBackgroundColor(index: _optionIndex))
                            .overlay(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                    .stroke(AppColours.strongBorderColor, lineWidth: 1))
                        HStack(alignment: .top, spacing: 8)
                        {
                            Text(parseSavedMarkupForOptions(_optionText))
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                    .opacity(optionOpacity(index: _optionIndex))
                }
                .buttonStyle(.plain)
                .contentShape(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true))
                .accessibilityLabel("Option \(_optionIndex + 1): \(_optionText)")
                .accessibilityAddTraits(selectedAnswerIndex == _optionIndex ? .isSelected : [])
                .disabled(selectedAnswerIndex != nil)
            }
        }
        .frame(maxWidth: 820)
    }


    func optionBackgroundColor(index: Int) -> Color
    {
        if let _selectedIndex = selectedAnswerIndex
        {
            if _selectedIndex == index
            {
                if isAnswerCorrect == true
                {
                    return AppColours.correctAnswerBackground
                }
                else
                {
                    return AppColours.incorrectAnswerBackground
                }
            }
            else
            {
                if isAnswerCorrect == false,
                   let _currentCard = currentCard
                {
                    let _isCorrectOption = answerOptions.indices.contains(index) &&
                                        answerOptions[index] == _currentCard.flashcard.definition
                    if _isCorrectOption
                    {
                        return AppColours.correctAnswerBackground
                    }
                }
                return AppColours.defaultAnswerBackground
            }
        }
        return AppColours.selectedAnswerBackground
    }

    func optionOpacity(index: Int) -> Double
    {
        if let _selectedIndex = selectedAnswerIndex
        {
            if _selectedIndex == index
            {
                return 1.0
            }
            else
            {
                return 0.55
            }
        }
        return 1.0
    }

    // MARK: - Progress Buttons (Empty for MemoryLadder)

    private var progressButtons: some View
    {
        EmptyView()
    }

    // MARK: - Markup parsing (for rendering)
    // parse saved lightweight markup into an attributed string for display
    private func parseSavedMarkup(_ s: String) -> AttributedString
    {
        return MarkupParser.parseSavedMarkup(s, defaultFontSize: 28, defaultFontWeight: .regular, defaultTextColor: AppColours.primaryText)
    }

    // MARK: - Markup parsing for answer options (smaller text)
    // parse saved lightweight markup into an attributed string for answer options
    private func parseSavedMarkupForOptions(_ s: String) -> AttributedString
    {
        return MarkupParser.parseSavedMarkup(s, defaultFontSize: 16, defaultFontWeight: .regular, defaultTextColor: AppColours.primaryText)
    }

    // MARK: - Button Styles (Apple Design)


    struct PrimaryButtonStyle: ButtonStyle
    {
        func makeBody(configuration: Configuration) -> some View
        {
            configuration.label
                .foregroundStyle(.white)
                .padding(.vertical, 12)
                .padding(.horizontal, 16)
                .background(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                        .fill(AppColours.accentColor))
                .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
                .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
        }
    }

    struct SecondaryButtonStyle: ButtonStyle
    {
        func makeBody(configuration: Configuration) -> some View
        {
            configuration.label
                .foregroundStyle(.primary)
                .padding(.vertical, 12)
                .padding(.horizontal, 16)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                        .fill(Color.secondary.opacity(0.1))
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
                        )
                )
                .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
                .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
        }
    }

    // MARK: - Helper Functions


    // calculate node position to avoid complex calculations during layout
    private func calculateNodePosition(for index: Int, in geometry: GeometryProxy) -> CGPoint
    {
        let _width = geometry.size.width
        let _height = geometry.size.height
        let _levelCount = LadderLevel.levels.count

        // use the same positioning logic as the path
        let _startX = _width * 0.1
        let _endX = _width * 0.9
        let _stepX = (_endX - _startX) / CGFloat(_levelCount - 1)

        // define absolute positions: start near bottom, end near top
        let _bottomMargin: CGFloat = 30  // margin from bottom
        let _topMargin: CGFloat = 30     // margin from top
        let _startY = _height - _bottomMargin  // first node position
        let _endY = _topMargin                // last node position
        let _stepY = (_startY - _endY) / CGFloat(_levelCount - 1)

        let _baseX = _startX + CGFloat(index) * _stepX
        // position nodes evenly from bottom to top
        let _baseY = _startY - CGFloat(index) * _stepY

        // add some winding to the path
        let _offsetX = sin(CGFloat(index) * 0.8) * 30
        let _adjustedX = _baseX + _offsetX

        // add random offset if available
        let _finalX = _adjustedX + (levelOffsets.count > index ? levelOffsets[index].width : 0)
        var _finalY = _baseY + (levelOffsets.count > index ? levelOffsets[index].height : 0)

        // apply the same constraints as the path - ensure no node is lower than previous
        if index > 0
        {
            // calculate the previous node's position to ensure this one is higher
            let _prevIndex = index - 1
            let _prevBaseX = _startX + CGFloat(_prevIndex) * _stepX
            let _prevBaseY = _startY - CGFloat(_prevIndex) * _stepY
            let _prevOffsetX = sin(CGFloat(_prevIndex) * 0.8) * 30
            let _prevAdjustedX = _prevBaseX + _prevOffsetX
            let _ = _prevAdjustedX + (levelOffsets.count > _prevIndex ? levelOffsets[_prevIndex].width : 0)
            let _prevFinalY = _prevBaseY + (levelOffsets.count > _prevIndex ? levelOffsets[_prevIndex].height : 0)

            let _minY = _prevFinalY - 40 // minimum 40pt vertical spacing
            if _finalY > _minY
            {
                _finalY = _minY
            }
        }

        return CGPoint(x: _finalX, y: _finalY)
    }

}
