import SwiftUI
import Foundation
import SQLite

struct BlocksView : SwiftUI.View //OBJECTIVE GM-3.1, GM-3.3, GM-3.4
{
    // main state and flashcard/game objects
    let set: FlashcardSet
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var _dismiss
    // create a 10x10 grid filled with empty cells (nil means empty)
    @State private var grid: [[Color?]] = {
        var newGrid: [[Color?]] = []
        for _ in 0..<10 {
            var row: [Color?] = []
            for _ in 0..<10 {
                row.append(nil)
            }
            newGrid.append(row)
        }
        return newGrid
    }()
    // create an array with 3 empty block slots
    @State private var availableBlocks: [BlockShape?] = {
        var blocks: [BlockShape?] = []
        for _ in 0..<3 {
            blocks.append(nil)
        }
        return blocks
    }()
    @State private var shakeBlockHolder = false
    @State private var clearingCells: Set<GridPosition> = []
    @StateObject private var gameState = GameStateManager.shared
    @State private var showResults = false
    @State private var gameOver = false
    @State private var blocksPlaced = 0
    @State private var linesCleared = 0
    @State private var sessionStarted = false
    @State private var sessionUserId: Int? = nil
    @State private var sessionSetId: Int? = nil
    @State private var sessionEnded = false
    @State private var gameStartTime: Date = Date()
    @State private var summaryData: BlocksSummary? = nil
    @State private var highScore: Int = 0
    @State private var isNewHighScore: Bool = false
    private let scheduler = SM2Scheduler()
    private let blocksDAO = BlocksSessionDAO.shared
    @State private var database: Connection?
    @State private var answeredQuestions: [(question: Flashcard, isCorrect: Bool)] = []
    @State private var answeredQuestionsHistory: [(question: Flashcard, isCorrect: Bool)] = []
    @State private var showQuestionPopup = false
    @State private var currentQuestion: Flashcard?
    @State private var userAnswer = ""
    @State private var isAnswerCorrect: Bool?
    @State private var isAnswerAlmost = false
    @State private var isWaitingForDelay = false
    @State private var isAnimatingOut = false
    @State private var isAnimatingIn = false
    @State private var matchResult: EvaluationResult?
    @State private var showAlmostModal = false
    @State private var almostModalProcessed = false
    @State private var hintsRemaining: Int = 3
    @State private var currentHint: HintSuggestion? = nil
    @State private var showHintAnimation: Bool = false
    @State private var placementTracker = RecordBlockPlacements()
    @State private var allCards: [Flashcard] = []
    @State private var flashcardIdMapping: [String: Int] = [:]
    @State private var flashcardSM2Progress: [Int: AdaptiveCardSelector.SM2FlashcardData] = [:]

    // AI Verification functionality
    @State private var aiVerificationResult: AIVerificationResult?
    @State private var isVerifyingWithAI: Bool = false
    @State private var aiDownloadProgress: Double = 0.0
    @State private var isDownloadingAI: Bool = false

    // returns board background colour
    private var backgroundColor : Color
    {
        AppColours.background
}

struct BoardView: SwiftUI.View
{
    @SwiftUI.Binding var grid: [[Color?]]
    @SwiftUI.Binding var availableBlocks: [BlockShape?]

    var boardColor: Color
    var cellEmptyColor: Color
    var cellFilledColor: Color
    var onPlacementFailed: () -> Void
    @SwiftUI.Binding var clearingCells: Set<GridPosition>
    @SwiftUI.Binding var currentHint: HintSuggestion?
    var onBlockPlaced: () -> Void
    var onLinesCleared: (Int) -> Void
    var placementTracker: RecordBlockPlacements


    private let boardCornerRadius: CGFloat = 16
    private let cellCornerRadius: CGFloat = 6

    private func isHintCell(row: Int, col: Int) -> Bool
    {
        let _tempHint = currentHint
        if !(_tempHint == nil)
        {
            return false
        }
        let hint = _tempHint!
        return hint.move.block.cells.contains
        {
            let targetRow = hint.move.targetRow + ($0.row - hint.move.anchorRow)
            let targetCol = hint.move.targetCol + ($0.col - hint.move.anchorCol)
            return targetRow == row && targetCol == col
        }
    }


    private func getHintColor() -> Color
    {
        currentHint?.move.block.color ?? Color.yellow
    }


    private func clearCompletedLines()
    {
        let _gridSize = 10

        let _rowsToClear = (0..<_gridSize).filter { _row in (0..<_gridSize).allSatisfy { _col in grid[_row][_col] != nil } }
        let _colsToClear = (0..<_gridSize).filter { _col in (0..<_gridSize).allSatisfy { _row in grid[_row][_col] != nil } }

        var cellsToClear: Set<GridPosition> = []
        _rowsToClear.forEach { _row in (0..<_gridSize).forEach { cellsToClear.insert(GridPosition(_row, $0)) } }
        _colsToClear.forEach { _col in (0..<_gridSize).forEach { cellsToClear.insert(GridPosition($0, _col)) } }
        clearingCells = cellsToClear

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3)
        {
            _rowsToClear.forEach { _row in (0..<_gridSize).forEach { grid[_row][$0] = nil } }
            _colsToClear.forEach { _col in (0..<_gridSize).forEach { grid[$0][_col] = nil } }
            clearingCells.removeAll()
            let _totalLinesCleared = _rowsToClear.count + _colsToClear.count
            GameStateManager.shared.clearLines(_totalLinesCleared)
            onLinesCleared(_totalLinesCleared)
        }
    }


    var body: some SwiftUI.View
    {
        GeometryReader { geometry in
            // make the board square and centred
            let side = min(geometry.size.width, geometry.size.height)
            let cellSpacing: CGFloat = 4
            let calculatedCellSize = (side - (CGFloat(10 + 1) * cellSpacing)) / CGFloat(10)
            let cellSize = max(calculatedCellSize, 35) // Match the block size (35px)

            ZStack
            {
                // Board background
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                    .fill(boardColor)

                // Grid content
                VStack(spacing: cellSpacing)
                {
                    ForEach(0..<10, id: \.self) { row in
                        HStack(spacing: cellSpacing)
                        {
                            ForEach(0..<10, id: \.self) { col in
                                let cellColor = grid[row][col]
                                let isFilled = cellColor != nil
                                let isClearing = clearingCells.contains(GridPosition(row, col))
                                let isHint = isHintCell(row: row, col: col)

                                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                    .fill(isFilled ? (cellColor ?? cellFilledColor) : cellEmptyColor)
                                    .frame(width: cellSize, height: cellSize)
                                    .overlay(
                                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                            .stroke(AppColours.inputBorder, lineWidth: 1)
                                    )
                                    .overlay(
                                        // Hint highlighting overlay
                                        Group {
                                            if isHint {
                                                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                                    .fill(getHintColor().opacity(0.3))
                                                    .overlay(
                                                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                                            .stroke(getHintColor(), lineWidth: 2)
                                                    )
                                                    .scaleEffect(1.05)
                                                    .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: isHint)
                                            }
                                        }
                                    )
                                    .scaleEffect(isClearing ? 0.1 : (isHint ? 1.05 : 1.0))
                                    .opacity(isClearing ? 0.0 : 1.0)
                                    .animation(.easeInOut(duration: 0.3), value: isClearing)
                                    .animation(isHint ? .easeInOut(duration: 0.8).repeatForever(autoreverses: true) : .easeOut(duration: 0.2), value: isHint)
                                    .onDrop(of: ["public.text"], isTargeted: nil) { providers in
                                        return handleBlockDrop(providers: providers, targetRow: row, targetCol: col)
                                    }
                                    .accessibilityLabel("Cell (\(row), \(col))")
                                    .accessibilityValue(isFilled ? "Filled" : "Empty")
                            }
                        }
                    }
                }
                .padding(cellSpacing)
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .aspectRatio(1, contentMode: .fit)
    }


    // Handle dropping a block on the grid
    private func handleBlockDrop(providers: [NSItemProvider], targetRow: Int, targetCol: Int) -> Bool
    {
        let _tempProvider = providers.first
        if !(_tempProvider == nil)
        {
            return false
        }
        let provider = _tempProvider!

        _ = provider.loadObject(ofClass: String.self)
        {
            str, _ in
            let _tempPayload = str
            if !(_tempPayload == nil)
            {
                return
            }
            let payload = _tempPayload!
            let parts = payload.split(separator: ":")
            let _tempDraggedBlockId = UUID(uuidString: String(parts[1]))
            if !(_tempDraggedBlockId == nil)
            {
                return
            }
            let draggedBlockId = _tempDraggedBlockId!
            let _tempDraggedSubRow = Int(parts[3])
            if !(_tempDraggedSubRow == nil)
            {
                return
            }
            let draggedSubRow = _tempDraggedSubRow!
            let _tempDraggedSubCol = Int(parts[4])
            if !(_tempDraggedSubCol == nil)
            {
                return
            }
            let draggedSubCol = _tempDraggedSubCol!
            let _tempBlockIndex = availableBlocks.firstIndex(where: { $0?.id == draggedBlockId })
            if !(_tempBlockIndex == nil)
            {
                return
            }
            let blockIndex = _tempBlockIndex!
            let _tempBlock = availableBlocks[blockIndex]
            if !(_tempBlock == nil)
            {
                return
            }
            let block = _tempBlock!
            if !(parts.count == 5)
            {
                return
            }
            if !(parts[0] == "block")
            {
                return
            }

            if canPlaceBlock(block: block, targetRow: targetRow, targetCol: targetCol, draggedSubRow: draggedSubRow, draggedSubCol: draggedSubCol)
            {
                DispatchQueue.main.async
                {
                    placeBlock(block: block, targetRow: targetRow, targetCol: targetCol, draggedSubRow: draggedSubRow, draggedSubCol: draggedSubCol)
                    block.cells.forEach
                    {
                        let finalRow = targetRow + ($0.row - draggedSubRow)
                        let finalCol = targetCol + ($0.col - draggedSubCol)
                        placementTracker.recordPlacement(row: finalRow, col: finalCol, blockType: block.shapeType)
                    }
                    GameStateManager.shared.placePiece(block)
                    Sound.blockPlaced()
                    clearCompletedLines()
                    availableBlocks[blockIndex] = nil
                    onBlockPlaced()
                }
            }
            else
            {
                DispatchQueue.main.async { onPlacementFailed() }
            }
        }
        return true
    }

    private func canPlaceBlock(block: BlockShape, targetRow: Int, targetCol: Int, draggedSubRow: Int, draggedSubCol: Int) -> Bool
    {
        for cell in block.cells
        {
            let targetRowForCell = targetRow + (cell.row - draggedSubRow)
            let targetColForCell = targetCol + (cell.col - draggedSubCol)
            if !(0..<10).contains(targetRowForCell) || !(0..<10).contains(targetColForCell) { return false }
            if grid[targetRowForCell][targetColForCell] != nil { return false }
        }
        return true
    }

    private func placeBlock(block: BlockShape, targetRow: Int, targetCol: Int, draggedSubRow: Int, draggedSubCol: Int)
    {
        block.cells.forEach
        {
            let targetRowForCell = targetRow + ($0.row - draggedSubRow)
            let targetColForCell = targetCol + ($0.col - draggedSubCol)
            grid[targetRowForCell][targetColForCell] = block.color
        }
    }
}


struct DragPreviewShape: SwiftUI.View {
    let block: BlockShape
    let cellCornerRadius: CGFloat

    var body: some SwiftUI.View {
        let cellSize: CGFloat = 35
        let spacing: CGFloat = 2
        let minRow = block.cells.map(\.row).min() ?? 0
        let maxRow = block.cells.map(\.row).max() ?? 0
        let minCol = block.cells.map(\.col).min() ?? 0
        let maxCol = block.cells.map(\.col).max() ?? 0
        let shapeWidth = CGFloat(maxCol - minCol + 1) * cellSize + CGFloat(maxCol - minCol) * spacing
        let shapeHeight = CGFloat(maxRow - minRow + 1) * cellSize + CGFloat(maxRow - minRow) * spacing

        ZStack
        {
            ForEach(block.cells, id: \.self) { cell in
                let relativeRow = cell.row - minRow
                let relativeCol = cell.col - minCol

	                ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)
	                    .fill(block.color)
	                    .frame(width: cellSize, height: cellSize)
	                    .overlay(
	                        ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)
	                            .stroke(Color.primary.opacity(0.1), lineWidth: 1)
	                    )
	                    .position(x: CGFloat(relativeCol) * (cellSize + spacing) + cellSize / 2, y: CGFloat(relativeRow) * (cellSize + spacing) + cellSize / 2)
	            }
	        }
        .frame(width: shapeWidth, height: shapeHeight)
        .opacity(0.8) // Slightly transparent during drag
    }
}


struct BlockShapeView: SwiftUI.View {
    let block: BlockShape
    let cellCornerRadius: CGFloat
    let isHintBlock: Bool

    var body: some SwiftUI.View {
        GeometryReader { geometry in
            let cellSize: CGFloat = 35
            let spacing: CGFloat = 2
            let minRow = block.cells.map(\.row).min() ?? 0
            let maxRow = block.cells.map(\.row).max() ?? 0
            let minCol = block.cells.map(\.col).min() ?? 0
            let maxCol = block.cells.map(\.col).max() ?? 0
            let shapeWidth = CGFloat(maxCol - minCol + 1) * cellSize + CGFloat(maxCol - minCol) * spacing
            let shapeHeight = CGFloat(maxRow - minRow + 1) * cellSize + CGFloat(maxRow - minRow) * spacing

            ZStack
            {
                ForEach(block.cells, id: \.self) { cell in
                    let relativeRow = cell.row - minRow
                    let relativeCol = cell.col - minCol

                    ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)
                        .fill(block.color)
                        .frame(width: cellSize, height: cellSize)
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)
                                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                        )
                        .overlay(
                            // Hint highlighting for suggested block
                            Group {
                                if isHintBlock {
                                    ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)
                                        .fill(block.color.opacity(0.2))
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)
                                                .stroke(block.color, lineWidth: 2)
                                        )
                                        .scaleEffect(1.1)
                                        .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: isHintBlock)
                                }
                            }
                        )
	                        .scaleEffect(isHintBlock ? 1.05 : 1.0)
	                        .animation(isHintBlock ? .easeInOut(duration: 0.8).repeatForever(autoreverses: true) : .easeOut(duration: 0.2), value: isHintBlock)
	                        .position(x: CGFloat(relativeCol) * (cellSize + spacing) + cellSize / 2, y: CGFloat(relativeRow) * (cellSize + spacing) + cellSize / 2)
	                        // Make each sub-cell draggable and encode which sub-cell was dragged
	                        .draggable("block:\(block.id.uuidString):\(block.dragPayload):\(relativeRow):\(relativeCol)")
                        {
                            // Custom drag preview showing the entire shape
                            DragPreviewShape(block: block, cellCornerRadius: cellCornerRadius)
                        }
                }
            }
            .frame(width: shapeWidth, height: shapeHeight)
            .accessibilityLabel("Draggable \(block.dragPayload)")
        }
        .frame(minWidth: 75, minHeight: 50) // Increased minimum width to accommodate larger shapes
    }
}

struct BlockHolder: SwiftUI.View {
    var cellCornerRadius: CGFloat
    @SwiftUI.Binding var availableBlocks: [BlockShape?]
    @SwiftUI.Binding var shake: Bool
    @SwiftUI.Binding var currentHint: HintSuggestion?

    var body: some SwiftUI.View {
        // Keep spacing symmetric under the board (520pt wide)
        let holderWidth: CGFloat = 520
        let holderHeight: CGFloat = 90
        let slotSpacing: CGFloat = 120 // spacing between slot centres

	        HStack(spacing: slotSpacing) {
	            // Left slot
	            Group {
	                if let block = availableBlocks[0] {
	                    BlockShapeView(block: block, cellCornerRadius: cellCornerRadius, isHintBlock: currentHint?.move.blockIndex == 0)
	                } else {
	                    Color.clear.frame(minWidth: 75, minHeight: 50)
	                }
	            }
            .frame(maxWidth: .infinity)

	            // middle slot (anchored to centre of holder)
	            Group {
	                if let block = availableBlocks[1] {
	                    BlockShapeView(block: block, cellCornerRadius: cellCornerRadius, isHintBlock: currentHint?.move.blockIndex == 1)
	                } else {
	                    Color.clear.frame(minWidth: 75, minHeight: 50)
	                }
	            }
            .frame(maxWidth: .infinity)

	            // Right slot
	            Group {
	                if let block = availableBlocks[2] {
	                    BlockShapeView(block: block, cellCornerRadius: cellCornerRadius, isHintBlock: currentHint?.move.blockIndex == 2)
	                } else {
	                    Color.clear.frame(minWidth: 75, minHeight: 50)
	                }
	            }
            .frame(maxWidth: .infinity)
        }
        .frame(width: holderWidth, height: holderHeight) // Fix the container size so positions match the board
        .padding(.vertical, 6)
        .offset(x: shake ? -5 : 0)
        .animation(.easeInOut(duration: 0.1).repeatCount(3, autoreverses: true), value: shake)
        .onChange(of: shake) { _, newValue in
            if newValue {
                // Reset shake after animation completes
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    shake = false
                }
            }
        }
    }
}


    // returns inference for board
    private var boardColor : Color
    {
        AppColours.lightBackground
    }


    // returns empty cell colour
    private var cellEmptyColor : Color
    {
        AppColours.subtleBackground
    }


    // returns filled cell colour
    private var cellFilledColor : Color
    {
        .accentColor
    }

    // returns animation scale for question popup
    private var animationScale: CGFloat {
        if isAnimatingOut {
            return 0.8
        } else if isAnimatingIn {
            return 1.0
        } else {
            return 0.8
        }
    }

    // returns animation opacity for question popup
    private var animationOpacity: Double {
        if isAnimatingOut {
            return 0.0
        } else if isAnimatingIn {
            return 1.0
        } else {
            return 0.0
        }
    }

    // MARK: - Game Logic

     // generates new block shapes as required. counts empty block slots, generates for empty slots only.
    private func generateNewBlocks( )
    {
        // Find all empty slots (where block is nil)
        var emptySlots: [Int] = []
        for index in 0..<availableBlocks.count
        {
            if availableBlocks[index] == nil
            {
                emptySlots.append(index)
            }
        }

        if emptySlots.count == 3
        {
            // All slots are empty, generate 3 new blocks
            let newBlocks = generateRandomBlocksWithUniqueColors( count : 3 )
            for index in 0..<newBlocks.count
            {
                availableBlocks[ index ] = newBlocks[ index ]
            }
        }
        else
        {
            // some slots are empty, get colours from existing blocks
            var existingColors: [Color] = []
            for block in availableBlocks
            {
                if let existingBlock = block
                {
                    existingColors.append(existingBlock.color)
                }
            }

            // Generate new blocks for empty slots
            for slotIndex in emptySlots
            {
                let newBlock = generateBlockWithUniqueColor( excluding : existingColors )
                availableBlocks[ slotIndex ] = newBlock
                existingColors.append( newBlock.color )
            }
        }
    }


    // shows question popup when all blocks placed
    private func checkIfAllBlocksUsed( )
    {
        // Check if all blocks are nil (all used)
        var allBlocksUsed = true
        for block in availableBlocks
        {
            if block != nil
            {
                allBlocksUsed = false
                break
            }
        }

        if allBlocksUsed
        {
            displayQuestionPopup( )
        }
    }


    // MARK: - Flashcard Management


    // loads all flashcards for current set
    private func loadCardsFromSet( ) -> [ Flashcard ]
    {
        let _tempSetUrl = UserSession.getSetURL( for : set.name )
        if !(_tempSetUrl == nil)
        {
            return [ ]
        }
        let setUrl = _tempSetUrl!
        let _cards = MarkupParser.loadFlashcardsFromJSON( fileURL : setUrl )

        // preload all media for cards
        var _allMediaPaths: [String] = []
        for _card in _cards
        {
            if let _termPath = _card.termMediaPath, !_termPath.isEmpty
            {
                _allMediaPaths.append(_termPath)
            }
            if let _defPath = _card.definitionMediaPath, !_defPath.isEmpty
            {
                _allMediaPaths.append(_defPath)
            }
        }
        MediaCache.shared.preloadMedia(paths: _allMediaPaths)

        return _cards
    }


    // fetches a flashcard adaptively based on SM2 data
    private func getRandomFlashcard( ) -> Flashcard?
    {
        if allCards.isEmpty
        {
            allCards = loadCardsFromSet()
        }

	        // use adaptive selection if we have SM2 data
	        if let _ = sessionUserId, let _ = sessionSetId, !flashcardSM2Progress.isEmpty, !flashcardIdMapping.isEmpty
	        {
	            let _selected = AdaptiveCardSelector.selectCards(flashcards: allCards, flashcardIdMapping: flashcardIdMapping, flashcardSM2Progress: flashcardSM2Progress,
	                                                            count: 1, targetDifficulty: 0.7)
	            return _selected.first
	        }

        // fallback to random if no adaptive data
        let randomIndex = Int.random( in : 0..<allCards.count )
        return allCards[ randomIndex ]
    }

    // shows the short popup quiz
    private func displayQuestionPopup( )
    {
        let _tempQuestion = getRandomFlashcard( )
        if !(_tempQuestion == nil)
        {
            return
        }
        let question = _tempQuestion!
        currentQuestion = question
        userAnswer = ""
        isAnswerCorrect = nil
        isAnswerAlmost = false
        isWaitingForDelay = false
        isAnimatingOut = false
        isAnimatingIn = false
        showQuestionPopup = true
        withAnimation( .easeOut( duration : 0.3 ) )
        {
            isAnimatingIn = true
        }
    }


    // evaluates the answer for current question
    private func checkAnswer( )
    {
        let _tempQuestion2 = currentQuestion
        if !(_tempQuestion2 == nil)
        {
            return
        }
        let question = _tempQuestion2!
        let given = userAnswer.trimmingCharacters( in : .whitespacesAndNewlines )
	        let correct = question.plainDefinition

	        // Use semantic similarity for answer evaluation
	        let result = ManualEvaluator.evaluate(userAnswer: given, storedAnswers: [correct])
	        matchResult = result

        // Handle different evaluation results
        switch result.decision
        {
        case .correct:
            isAnswerCorrect = true
            let _entry = ( question : question, isCorrect : true )
            answeredQuestions.append( _entry )
            answeredQuestionsHistory.append( _entry )
            proceedWithCorrectAnswer()

        case .almost:
            // Show blocking modal for user to Accept/Reject
            isAnswerCorrect = nil
            almostModalProcessed = false
            showAlmostModal = true
            return

        case .incorrect:
            isAnswerCorrect = false
            // Reset AI verification when answer is marked incorrect
            aiVerificationResult = nil
            let _entry = ( question : question, isCorrect : false )
            answeredQuestions.append( _entry )
            answeredQuestionsHistory.append( _entry )
            proceedWithIncorrectAnswer()
        }
    }

    // Proceed with correct answer animation and logic
    private func proceedWithCorrectAnswer() {
        Sound.correctAnswerBlocks( )
        // don't automatically close - wait for user to click next button
    }

    // Proceed with incorrect answer flow
    private func proceedWithIncorrectAnswer() {
        // don't automatically show new question - wait for user to click next button
    }

    // move to next question (called by arrow button)
    private func goToNextQuestion( )
    {

        isWaitingForDelay = true

        if isAnswerCorrect == true
        {
            // correct answer - close popup and generate new blocks
            withAnimation( .easeInOut( duration : 0.3 ) )
            {
                isAnimatingOut = true
            }
            // Wait 0.3 seconds then close popup and generate new blocks
            let delayTime = DispatchTime.now() + 0.3
            DispatchQueue.main.asyncAfter(deadline: delayTime)
            {
                showQuestionPopup = false
                isAnimatingOut = false
                generateNewBlocks( )
                isWaitingForDelay = false
            }
        }
        else
        {
            // incorrect answer - show new question
            showNewQuestion( )
            isWaitingForDelay = false
        }
    }

    // MARK: - AI Verification

     // verifies the current answer using MLX Swift LLM. only available when answer is marked as incorrect.
    private func verifyWithAI( )
    {
        print( "[Blocks] Verify with AI: Starting verification" )

        let _tempQuestion3 = currentQuestion
        if !(_tempQuestion3 == nil)
        {
            return
        }
        let question = _tempQuestion3!
        if !(isAnswerCorrect == false)
        {
            return
        }

        isVerifyingWithAI = true

        // start observing download progress
        startObservingDownloadProgress( )

        // perform verification on background thread using MLX Swift
        Task
        {
            // use the correct answer
	            let storedAnswer = question.plainDefinition

	            // use MLX Swift for verification
	            let result = await AIEvaluator.shared.verify(userAnswer: userAnswer, storedAnswers: [storedAnswer])

            // Print the result
            let resultText = result.isCorrect ? "Correct" : "Incorrect"
            let confidenceText = String(format: "%.2f", result.confidence)
            print( "[Blocks] Verify with AI: Result - \(resultText) (confidence: \(confidenceText))" )

            await MainActor.run
            {
                self.aiVerificationResult = result
                self.isVerifyingWithAI = false
                self.isDownloadingAI = false
                self.aiDownloadProgress = 1.0

                // if AI says it's correct, update the answer correctness
                if result.isCorrect
                {
                    self.isAnswerCorrect = true
                    // update the answered questions list
                    if let question = self.currentQuestion
                    {
                        // remove the incorrect entry if it exists (compare by term and definition)
                        var index = 0
                        while index < self.answeredQuestions.count
                        {
                            let answeredQuestion = self.answeredQuestions[index]
                            let sameTerm = answeredQuestion.question.plainTerm == question.plainTerm
                            let sameDefinition = answeredQuestion.question.plainDefinition == question.plainDefinition
                            let isIncorrect = answeredQuestion.isCorrect == false

                            // Check if this is the same question marked as incorrect
                            if sameTerm && sameDefinition && isIncorrect
                            {
                                self.answeredQuestions.remove(at: index)
                                // Don't increment index because we removed an item
                            }
                            else
                            {
                                index = index + 1
                            }
                        }
                        // remove matching incorrect entries from history as well
                        var historyIndex = 0
                        while historyIndex < self.answeredQuestionsHistory.count
                        {
                            let answeredQuestion = self.answeredQuestionsHistory[historyIndex]
                            let sameTerm = answeredQuestion.question.plainTerm == question.plainTerm
                            let sameDefinition = answeredQuestion.question.plainDefinition == question.plainDefinition
                            let isIncorrect = answeredQuestion.isCorrect == false

                            if sameTerm && sameDefinition && isIncorrect
                            {
                                self.answeredQuestionsHistory.remove(at: historyIndex)
                            }
                            else
                            {
                                historyIndex = historyIndex + 1
                            }
                        }
                        // Add the question as correct
                        let correctAnswer = (question: question, isCorrect: true)
                        self.answeredQuestions.append(correctAnswer)
                        self.answeredQuestionsHistory.append(correctAnswer)
                    }
                    // proceed with correct answer flow
                    self.proceedWithCorrectAnswer( )
                }
            }
        }
    }


    // observes download progress from AIEvaluator and updates published properties
    private func startObservingDownloadProgress()
    {
        Task
        {
            @MainActor in
            let evaluator = AIEvaluator.shared

            // check initial state immediately
            self.aiDownloadProgress = evaluator.downloadProgress
            self.isDownloadingAI = evaluator.isDownloading

            // only observe if actually downloading
            if !evaluator.isDownloading && evaluator.downloadProgress >= 1.0
            {
                return
            }

            while isVerifyingWithAI
            {
                // update progress from evaluator
                self.aiDownloadProgress = evaluator.downloadProgress
                self.isDownloadingAI = evaluator.isDownloading

                // check every 50ms for progress updates
                do {
                    try await Task.sleep(nanoseconds: 50_000_000)
                }
                catch {
                    // if sleep fails, just continue
                }
                // stop observing if verification is complete
                let verificationComplete = !isVerifyingWithAI
                let downloadComplete = !evaluator.isDownloading && evaluator.downloadProgress >= 1.0

                if verificationComplete || downloadComplete
                {
                    // final update
                    self.aiDownloadProgress = evaluator.downloadProgress
                    self.isDownloadingAI = evaluator.isDownloading
                    break
                }
            }
        }
    }

    // loads a fresh question for popup after incorrect answer
    private func showNewQuestion( )
    {
        guard let question = getRandomFlashcard( )
        else
        {
            showQuestionPopup = false
            return
        }
        currentQuestion = question
        userAnswer = ""
        isAnswerCorrect = nil
        isAnswerAlmost = false
        aiVerificationResult = nil
        isVerifyingWithAI = false
        isDownloadingAI = false
        aiDownloadProgress = 0.0
        isAnimatingIn = false
        withAnimation( .easeOut( duration : 0.3 ) )
        {
            isAnimatingIn = true
        }
    }

    // Handle user accepting "Almost" answer
    private func acceptAlmostAnswer() { //OBJECTIVE GM-3.6
        let _tempQuestion4 = currentQuestion
        if !(_tempQuestion4 == nil)
        {
            return
        }
        let question = _tempQuestion4!

        isAnswerCorrect = true
        isAnswerAlmost = true
        almostModalProcessed = true
        showAlmostModal = false
        let _entry = (question: question, isCorrect: true)
        answeredQuestions.append(_entry)
        answeredQuestionsHistory.append(_entry)

        Sound.correctAnswerBlocks()
        proceedWithCorrectAnswer()
    }

    // Handle user rejecting "Almost" answer
    private func rejectAlmostAnswer() { //OBJECTIVE GM-3.6
        let _tempQuestion5 = currentQuestion
        if !(_tempQuestion5 == nil)
        {
            return
        }
        let question = _tempQuestion5!

        isAnswerCorrect = false
        isAnswerAlmost = false
        almostModalProcessed = true
        showAlmostModal = false
        let _entry = (question: question, isCorrect: false)
        answeredQuestions.append(_entry)
        answeredQuestionsHistory.append(_entry)

        proceedWithIncorrectAnswer()
    }

    // MARK: - Database Operations

    //  question totals for the session using history that is not cleared on commit
    private func computeQuestionStats() -> (questionsCorrect: Int, questionsTotal: Int)
    {
        let _questionsTotal = answeredQuestionsHistory.count
        let _questionsCorrect = answeredQuestionsHistory.filter { $0.isCorrect }.count
        return (_questionsCorrect, _questionsTotal)
    }

    // ensures flashcard is present in Database and returns its id
	    private func ensureFlashcardId( for question : Flashcard ) -> Int64?
	    {
	        return ensureBlocksFlashcardId(question: question, database: database, setId: sessionSetId)
	    }

    // commits flashcard progress to Database
	    private func commitAnsweredQuestions( )
	    {
	        commitBlocksAnsweredQuestions(answeredQuestions: answeredQuestions, database: database, userId: sessionUserId, setId: sessionSetId, scheduler: scheduler) {
	            self.answeredQuestions.removeAll()
	        }
	    }

    // detects if there is any way to place a block
    private func canPlaceAnyBlock( ) -> Bool
    {
        for block in availableBlocks
        {
            if let block = block
            {
                for row in 0..<10
                {
                    for col in 0..<10
                    {
	                        for cell in block.cells
	                        {
	                            let canPlace = canPlaceBlockAtPosition(block: block, targetRow: row, targetCol: col, anchorRow: cell.row, anchorCol: cell.col)
	                            if canPlace
	                            {
	                                return true
	                            }
                        }
                    }
                }
            }
        }
        return false
    }

    // checks if block fits on the grid at given anchor
	    private func canPlaceBlockAtPosition(block: BlockShape, targetRow: Int, targetCol: Int, anchorRow: Int, anchorCol: Int) -> Bool
	    {
        for cell in block.cells
        {
            let finalRow = targetRow + (cell.row - anchorRow)
            let finalCol = targetCol + (cell.col - anchorCol)
            if finalRow >= 10 || finalCol >= 10 || finalRow < 0 || finalCol < 0
            {
                return false
            }
            if grid[ finalRow ][ finalCol ] != nil
            {
                return false
            }
        }
        return true
    }

    // checks for game end, displays result if needed
    private func checkForGameOver( )
    {
        if !canPlaceAnyBlock( ) && !showQuestionPopup
        {
            gameOver = true
            finishGame( )
        }
    }

    // MARK: - Hint System

    // Request a hint for the best block placement
    private func requestHint() {

        let engine = HintEngine()
        let boardState = BoardState(copying: grid)

	        if let suggestion = engine.findBestPlacement(board: boardState, availableBlocks: availableBlocks) {
	            currentHint = suggestion
	            hintsRemaining -= 1
	            showHintAnimation = true
            gameState.setCurrentHint(suggestion)
            gameState.useHint()
            Sound.hintActivated()
        }
    }


    // Clear the current hint
    private func clearHint() {
        withAnimation(.easeOut(duration: 0.2)) {
            currentHint = nil
            showHintAnimation = false
        }
        gameState.clearHint()
    }

    // initialises database access and session
    private func setupDatabaseAndSession( )
    {
        setupBlocksDatabaseAndSession(setName: set.name, blocksDAO: blocksDAO) { database, userId, setId, highScore, mapping, snapshots in
            self.database = database
            self.sessionUserId = userId
            self.sessionSetId = setId
            self.highScore = highScore
            self.flashcardIdMapping = mapping
            self.flashcardSM2Progress = snapshots

            if let userId = userId, let setId = setId
            {
                // load cards
                self.allCards = self.loadCardsFromSet()

	                GameSessionTracker.shared.startSession(userId: userId, setId: setId, mode: .blocks)
	                self.sessionStarted = true
	                self.gameStartTime = Date()
	            }
        }
    }

    // wraps up session, saves results and shows summary
    private func finishGame( )
    {
        commitAnsweredQuestions()

        guard sessionStarted, !sessionEnded, sessionUserId != nil, sessionSetId != nil else
        {
            loadAndPresentSummary()
            showResults = true
            return
        }

        // reuse the same end-session flow as the explicit End Session button
        endSession( )
        showResults = true
    }

    // queries Database for user statistics and populates summary
    private func loadAndPresentSummary( )
    {
        guard let userId = sessionUserId, let setId = sessionSetId
        else
        {
            showBasicSummary()
            return
        }


	        loadBlocksSummary(userId: userId, setId: setId, blocksPlaced: blocksPlaced, linesCleared: linesCleared, finalScore: gameState.getScore()) { summary in
	            self.summaryData = summary
	        }
	    }

    // fallback summary for when Database unavailable
	    private func showBasicSummary( )
	    {
	        summaryData = BlocksSummary(totalBlocksPlaced: blocksPlaced, totalLinesCleared: linesCleared, finalScore: gameState.getScore(), sessionsCountBlocks: 0, avgTimeTakenBlocks: 0.0)
	    }


    private func formatSessionDuration() -> String
    {
        let duration = Date().timeIntervalSince(gameStartTime)
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60

        if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        } else {
            return "\(seconds)s"
        }
    }

    private func endSession( )
    {
        let _tempUserId = sessionUserId
        if !(_tempUserId == nil)
        {
            return
        }
        let userId = _tempUserId!
        let _tempSetId = sessionSetId
        if !(_tempSetId == nil)
        {
            return
        }
        let setId = _tempSetId!

        // Complete the Blocks session with current stats
	        let currentScore = gameState.getScore()
	        let placementJSON = placementTracker.PlacementDatatoJSON()
	        let questionStats = computeQuestionStats()
	        let result = blocksDAO.completeSession(userId: userId, setId: setId, finalScore: currentScore, blocksPlaced: blocksPlaced, linesCleared: linesCleared,
	                                              hintsUsed: 3 - hintsRemaining, questionsCorrect: questionStats.questionsCorrect, questionsTotal: questionStats.questionsTotal,
	                                              placementData: placementJSON)

        switch result {
        case .success(let sessionId):
            print("[Blocks] Session ended successfully: \(sessionId)")
            // Update high score if this is a new record
            if currentScore > highScore {
                highScore = currentScore
                isNewHighScore = true
            }
        case .failure(let error):
            print("[Blocks] Failed to end session: \(error.message)")
        }

        // Mark session as ended immediately to prevent onDisappear from duplicating work
        sessionEnded = true

        Task {
            await commitAnsweredQuestionsInBackground()
            await endSessionInBackground()
        }

        loadAndPresentSummary( )
    }

    // Helper method to commit questions in background
    private func commitAnsweredQuestionsInBackground() async {
        guard let database = database else
        {
            return
        }

        for (question, isCorrect) in answeredQuestions {
            let score: Score = isCorrect ? .good : .blackout
            let evaluation = Evaluation(score: score)

	            if let flashcardId = findOrCreateFlashcard(question: question, database: database),
	               let userId = sessionUserId
	            {
	                scheduler.updateProgress(database: database, for: Int(flashcardId), userId: userId, evaluation: evaluation)
	            }
	        }
	    }

    // Helper method to end session in background
	    private func endSessionInBackground() async {
	        let _tempUserId2 = sessionUserId
	        if !(_tempUserId2 == nil)
	        {
	            return
	        }
	        let userId = _tempUserId2!
	        let _tempSetId2 = sessionSetId
	        if !(_tempSetId2 == nil)
	        {
	            return
	        }
	        let setId = _tempSetId2!
	        let _tempDatabase = database
	        if !(_tempDatabase == nil)
	        {
	            return
	        }
	        let database = _tempDatabase!

	        GameSessionTracker.shared.endSessionWithConnection(database: database, userId: userId, setId: setId, mode: .blocks)

        await MainActor.run {
            sessionEnded = true
        }
    }

    // finds or creates flashcard in database
	    private func findOrCreateFlashcard(question: Flashcard, database: Connection) -> Int64?
	    {
	        return findOrCreateBlocksFlashcard(question: question, setId: sessionSetId, database: database)
	    }

    // MARK: - UI Components

    // builds main game UI
    var body : some SwiftUI.View
    {
	            VStack( spacing : 18 )
	        {
	                HStack( spacing : 12 )
	                {
	                    Button(action: {
	                        // End session and show summary instead of directly exiting
	                        endSession()
	                        showResults = true
	                    }) {
	                        Image( systemName : "xmark" )
	                            .font( .system( size : 16, weight : .semibold ) )
	                            .foregroundStyle( .white )
	                            .frame( width : 34, height : 34 )
	                    }
                    .buttonStyle( .plain )
                    Text( set.name )
                        .font( .system( size : 24, weight : .semibold ) )
                        .foregroundStyle( .white )
                    Spacer( )
                    HStack( spacing : 12 )
                    {
                        VStack( spacing : 2 )
                        {
                            Text( "Score" )
                                .font( .system( size : 12, weight : .medium ) )
                                .foregroundStyle( .white.opacity( 0.7 ) )
                            Text( "\( gameState.getScore( ) )" )
                                .font( .system( size : 18, weight : .semibold ) )
                                .foregroundStyle( .white )
                        }
                        .padding( .vertical, 6 )
                        .padding( .horizontal, 10 )
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                .fill( Color.clear )
                                .glassEffect( .regular, in : .rect(cornerRadius: 20) )
                        )

                        VStack( spacing : 2 )
                        {
                            Text( "High Score" )
                                .font( .system( size : 12, weight : .medium ) )
                                .foregroundStyle( .white.opacity( 0.7 ) )
                            Text( "\( highScore )" )
                                .font( .system( size : 18, weight : .semibold ) )
                                .foregroundStyle({
                                    if highScore > 0
                                    {
                                        return AppColours.successColor
                                    }
                                    else
                                    {
                                        return .white.opacity(0.6)
                                    }
                                }())
                        }
                        .padding( .vertical, 6 )
                        .padding( .horizontal, 10 )
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                .fill( Color.clear )
                                .glassEffect( .regular, in : .rect(cornerRadius: 20) )
                        )
                    }
                    Button( action: { requestHint() } )
                    {
                        HStack( spacing : 6 )
                        {
                            Image( systemName : "lightbulb.fill" )
                                .font( .system( size : 14, weight : .semibold ) )
                            Text( "Hint (\(hintsRemaining))" )
                                .font( .system( size : 14, weight : .semibold ) )
                        }
                    }
                    .buttonStyle( .plain )
                    .padding( .horizontal, 12 )
                    .padding( .vertical, 6 )
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                            .fill({
                                if hintsRemaining == 0
                                {
                                    return AppColours.subtleText.opacity(0.2)
                                }
                                else
                                {
                                    return AppColours.accentColor.opacity(0.2)
                                }
                            }())
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                            .stroke({
                                if hintsRemaining == 0
                                {
                                    return AppColours.subtleText
                                }
                                else
                                {
                                    return AppColours.accentColor
                                }
                            }(), lineWidth : 1 )
                    )
                    .disabled( hintsRemaining == 0 || currentHint != nil )
                    .opacity({
                        if hintsRemaining == 0
                        {
                            return 0.4
                        }
                        else
                        {
                            return 1.0
                        }
                    }())

                    Button( "End Session" )
                    {
                        if sessionStarted && !sessionEnded
                        {
                            endSession( )
                        }
                        showResults = true
                    }
                    .buttonStyle( .plain )
                    .padding( .horizontal, 12 )
                    .padding( .vertical, 6 )
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .fill( AppColours.errorColor.opacity( 0.2 ) )
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .stroke( AppColours.errorColor, lineWidth : 1 )
                    )
                }
                Spacer( minLength : 8 )
	                BoardView(grid: $grid, availableBlocks: $availableBlocks, boardColor: boardColor, cellEmptyColor: cellEmptyColor, cellFilledColor: cellFilledColor,
	                          onPlacementFailed: { shakeBlockHolder = true }, clearingCells: $clearingCells, currentHint: $currentHint,
	                          onBlockPlaced: {
	                              blocksPlaced += 1
	                              clearHint()  // Clear hint when block is placed
	                              checkIfAllBlocksUsed()
	                              checkForGameOver()
	                          }, onLinesCleared: { count in linesCleared += count }, placementTracker: placementTracker)
	                    .frame( width : 520, height : 520 )
	                    .padding( .horizontal, 0 )
	                BlockHolder(cellCornerRadius: 6, availableBlocks: $availableBlocks, shake: $shakeBlockHolder, currentHint: $currentHint)
	                    .padding( .top, 8 )
	                    .frame( width : 520 )
                Spacer( minLength : 8 )
            }
            .padding( 20 )
        .navigationTitle( "Blocks" )
        .onAppear
        {
            setupDatabaseAndSession( )
            placementTracker.clear() // Reset placement tracking for new session

            // Check if all blocks are empty
            var allEmpty = true
            for block in availableBlocks
            {
                if block != nil
                {
                    allEmpty = false
                    break
                }
            }

            if allEmpty
            {
                let initialBlocks = generateRandomBlocksWithUniqueColors( count : 3 )
                for index in 0..<initialBlocks.count
                {
                    availableBlocks[ index ] = initialBlocks[ index ]
                }
            }
        }
        .sheet( isPresented : $showResults )
        {
            resultsSheetView
        }
        .onDisappear
        {
             // when user quits, just end session without checking achievements. achievements should only be checked when game finishes properly.
            if sessionStarted && !sessionEnded
            {
                if let userId = sessionUserId, let setId = sessionSetId
                {
                    // complete session but don't check achievements (user quit, didn't finish)
                    let currentScore = gameState.getScore()
                    let placementJSON = placementTracker.PlacementDatatoJSON()
                    let questionStats = computeQuestionStats()
	                    let _ = blocksDAO.completeSession(userId: userId, setId: setId, finalScore: currentScore, blocksPlaced: blocksPlaced, linesCleared: linesCleared,
	                                                     hintsUsed: 3 - hintsRemaining, questionsCorrect: questionStats.questionsCorrect, questionsTotal: questionStats.questionsTotal,
	                                                     placementData: placementJSON)

	                    // end session without checking achievements
	                    if let database = database
	                    {
	                        GameSessionTracker.shared.endSessionWithConnection(database: database, userId: userId, setId: setId, mode: .blocks)
	                    }
                    sessionEnded = true
                }
            }
            // SQLite.swift: Connection automatically closes when it goes out of scope (no need for sqlite3_close)
            self.database = nil
        }
        .overlay(
            Group
            {
	                if showAlmostModal
	                {
	                    almostModalView
	                        .transition(.asymmetric(insertion: .scale(scale: 0.9).combined(with: .opacity), removal: .scale(scale: 0.95).combined(with: .opacity)))
	                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: showAlmostModal)
	                }

	                if showQuestionPopup
	                {
	                    questionPopupView
	                        .transition(.asymmetric(insertion: .scale(scale: 0.9).combined(with: .opacity), removal: .scale(scale: 0.95).combined(with: .opacity)))
	                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: showQuestionPopup)
	                }
            }
        )
    }


    // renders game results/summary popup
    @ViewBuilder
    private var resultsSheetView : some SwiftUI.View
    {
        // Get values from summary data if available, otherwise use current values
        let totalBlocksPlaced = summaryData?.totalBlocksPlaced ?? blocksPlaced
        let totalLinesCleared = summaryData?.totalLinesCleared ?? linesCleared
        let finalScore = summaryData?.finalScore ?? gameState.getScore()

        VStack( spacing : 12 )
        {
            Text( "Game Over" )
                .font( .title2.weight( .semibold ) )
                .foregroundStyle( AppColours.primaryText )
            HStack
            {
                Text( "Final Score" )
                    .foregroundStyle( AppColours.secondaryText )
                Spacer( )
                Text( "\(finalScore)" )
                    .foregroundStyle( AppColours.primaryText )
            }
            HStack
            {
                Text( "High Score" )
                    .foregroundStyle( AppColours.secondaryText )
                Spacer( )
                HStack( spacing : 4 )
                {
                    if isNewHighScore
                    {
                        Image( systemName : "star.fill" )
                            .font( .system( size : 14, weight : .semibold ) )
                            .foregroundStyle( AppColours.successColor )
                    }
                    Text( "\(highScore)" )
                        .foregroundStyle( highScore > 0 ? AppColours.successColor : AppColours.primaryText )
                }
            }
            if isNewHighScore
            {
                HStack
                {
                    Image( systemName : "trophy.fill" )
                        .font( .system( size : 16, weight : .semibold ) )
                        .foregroundStyle( AppColours.successColor )
                    Text( "New High Score!" )
                        .font( .system( size : 16, weight : .semibold ) )
                        .foregroundStyle( AppColours.successColor )
                    Spacer( )
                }
                .padding( .vertical, 8 )
                .padding( .horizontal, 12 )
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                        .fill( AppColours.successColor.opacity( 0.1 ) )
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                        .stroke( AppColours.successColor.opacity( 0.3 ), lineWidth : 1 )
                )
            }
            HStack
            {
                Text( "Blocks Placed" )
                    .foregroundStyle( AppColours.secondaryText )
                Spacer( )
                Text( "\(totalBlocksPlaced)" )
                    .foregroundStyle( AppColours.primaryText )
            }
            HStack
            {
                Text( "Lines Cleared" )
                    .foregroundStyle( AppColours.secondaryText )
                Spacer( )
                Text( "\(totalLinesCleared)" )
                    .foregroundStyle( AppColours.primaryText )
            }
            HStack
            {
                Text( "Blocks Remaining" )
                    .foregroundStyle( AppColours.secondaryText )
                Spacer( )
                Text({
                    var count = 0
                    for block in availableBlocks
                    {
                        if block != nil
                        {
                            count += 1
                        }
                    }
                    return "\(count)"
                }())
                    .foregroundStyle( AppColours.primaryText )
            }
            HStack
            {
                Text( "Session Duration" )
                    .foregroundStyle( AppColours.secondaryText )
                Spacer( )
                Text( formatSessionDuration() )
                    .foregroundStyle( AppColours.primaryText )
            }
            Button( "Done" )
            {
                showResults = false
                if let onBack
                { onBack( ) }
                else
                { _dismiss( ) }
            }
            .buttonStyle( .plain )
            .padding( .top, 8 )
        }
        .padding( 20 )
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .fill( .regularMaterial )
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .stroke( AppColours.borderColor, lineWidth : 1 )
        )
    }

    // renders question popup quiz for extra block generation
    @ViewBuilder
    private var questionPopupView : some SwiftUI.View
    {
        ZStack
        {
            VStack( spacing : 0 )
            {
                if let question = currentQuestion
                {
                    VStack( spacing : 16 )
                    {
                        VStack( spacing : 8 )
                        {
                            Image( systemName : "brain.head.profile" )
                                .font( .system( size : 32, weight : .medium ) )
                                .foregroundStyle( AppColours.tertiaryText )
                            Text( "Quick Quiz" )
                                .font( .title2.weight( .semibold ) )
                                .foregroundStyle( AppColours.primaryText )
                        }
                        VStack( spacing : 12 )
                        {
                            Text( "What is the definition of:" )
                                .font( .subheadline.weight( .medium ) )
                                .foregroundStyle( AppColours.tertiaryText )

                            // Display media if available
                            if let termMediaPath = question.termMediaPath, !termMediaPath.isEmpty
                            {
                                let _ = print("[Blocks] Rendering MediaDisplayView for question, path: \(termMediaPath)")
                                MediaDisplayView(mediaPath: termMediaPath, context: .term)
                                    .padding(.horizontal, 16)
                            }
                            else
                            {
                                let _ = print("[Blocks] No media to display for question. termMediaPath: \(question.termMediaPath ?? "nil")")
                            }

                            Text( question.formattedTerm )
                                .multilineTextAlignment( .center )
                                .lineLimit( 4 )
                                .minimumScaleFactor( 0.7 )
                                .padding( .horizontal, 16 )
                                .fixedSize( horizontal : false, vertical : true )
                        }
                    }
                    .padding( .top, 24 )
                    .padding( .horizontal, 24 )
                    .padding( .bottom, 16 )
                    VStack( spacing : 20 )
                    {
                        VStack( spacing : 8 )
                        {
                            TextField("Type the term", text: $userAnswer)
                                .textFieldStyle( .plain )
                                .font( .body )
                                .foregroundStyle( AppColours.primaryText )
                                .padding( .horizontal, 16 )
                                .padding( .vertical, 14 )
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                        .fill( answerFieldBackgroundColor )
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                                .stroke( answerFieldBorderColor, lineWidth : 1.5 )
                                        )
                                )
                                .disabled(
                                    isAnswerCorrect != nil
                                    || isWaitingForDelay
                                )
                                .onSubmit
                                {
                                    if isAnswerCorrect == nil
                                        && !isWaitingForDelay
                                    {
                                        checkAnswer( )
                                    }
                                }
                                .animation(.easeInOut( duration : 0.2 ), value : isAnswerCorrect)
                            if let isCorrect = isAnswerCorrect
                            {
                                VStack( spacing : 12 )
                                {
                                    HStack( spacing : 6 )
                                    {
	                                        Image(systemName: {
	                                                if isCorrect
	                                                {
	                                                    return "checkmark.circle.fill"
                                                }
                                                else
                                                {
                                                    return "xmark.circle.fill"
                                                }
	                                            }())
                                            .font( .caption.weight( .semibold ) )
                                            .foregroundStyle({
                                                if isCorrect && isAnswerAlmost
                                                {
                                                    return Color.orange
                                                }
                                                else if isCorrect
                                                {
                                                    return AppColours.successColor
                                                }
                                                else
                                                {
                                                    return AppColours.errorColor
                                                }
                                            }())
                                        Text({
                                            if isCorrect && isAnswerAlmost
                                            {
                                                return "Close enough"
                                            }
                                            else if isCorrect
                                            {
                                                return "Correct!"
                                            }
                                            else
                                            {
                                                return "Not quite right"
                                            }
                                        }())
                                            .font( .caption.weight( .medium ) )
                                            .foregroundStyle({
                                                if isCorrect && isAnswerAlmost
                                                {
                                                    return Color.orange
                                                }
                                                else if isCorrect
                                                {
                                                    return AppColours.successColor
                                                }
                                                else
                                                {
                                                    return AppColours.errorColor
                                                }
                                            }())
                                    }
	                                    .transition(.asymmetric(insertion: .scale(scale: 0.8).combined(with: .opacity), removal: .opacity))
	                                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isAnswerCorrect)

                                    // show "Verify with AI" button only when answer is incorrect
                                    if !isCorrect
                                    {
                                        VStack( spacing : 12 )
                                        {
                                            Button( action :
                                            {
                                                verifyWithAI( )
                                            } )
                                            {
                                                HStack
                                                {
                                                    if isVerifyingWithAI
                                                    {
                                                        ProgressView( )
                                                            .scaleEffect( 0.8 )
                                                            .progressViewStyle( CircularProgressViewStyle( tint : AppColours.accentColor ) )
                                                    }
                                                    else
                                                    {
                                                        Image( systemName : "sparkles" )
                                                    }
                                                    Text({
                                                        if isVerifyingWithAI
                                                        {
                                                            return "Verifying..."
                                                        }
                                                        else
                                                        {
                                                            return "Verify with AI"
                                                        }
                                                    }())
                                                        .font( .system( size : 14, weight : .medium ) )
                                                }
                                                .foregroundStyle( AppColours.accentColor )
                                                .padding( .horizontal, 16 )
                                                .padding( .vertical, 10 )
                                                .background(
                                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                        .fill( Color.clear )
                                                        .glassEffect( .regular, in : .rect(cornerRadius: 20) )
                                                )
                                                .overlay(
                                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                        .stroke( AppColours.accentColor.opacity( 0.4 ), lineWidth : 1 )
                                                )
                                            }
                                            .buttonStyle( .plain )
                                            .disabled( isVerifyingWithAI )

                                            // show download progress only when actually downloading
                                            if isDownloadingAI && aiDownloadProgress < 1.0
                                            {
                                                VStack(spacing: 12)
                                                {
                                                    ProgressView(value: aiDownloadProgress)
                                                        .progressViewStyle(.linear)
                                                        .tint(AppColours.accentColor)

                                                    HStack
                                                    {
                                                        Text("Downloading AI model")
                                                            .font(.subheadline)
                                                            .foregroundStyle(AppColours.secondaryText)
                                                        Spacer()
                                                        Text("\(Int(aiDownloadProgress * 100))%")
                                                            .font(.subheadline.monospacedDigit())
                                                            .foregroundStyle(AppColours.textOpacity80)
                                                    }
                                                }
                                                .padding(.horizontal, 4)
                                                .transition( .opacity.combined( with : .scale( scale : 0.9 ) ) )
                                            }
                                        }

                                        // show AI verification result if available
                                        if let aiResult = aiVerificationResult
                                        {
                                            HStack
                                            {
                                                Image( systemName: {
                                                    if aiResult.isCorrect
                                                    {
                                                        return "checkmark.circle.fill"
                                                    }
                                                    else
                                                    {
                                                        return "xmark.circle.fill"
                                                    }
                                                }() )
                                                    .foregroundStyle({
                                                        if aiResult.isCorrect
                                                        {
                                                            return AppColours.successColor
                                                        }
                                                        else
                                                        {
                                                            return AppColours.errorColor
                                                        }
                                                    }())
                                                VStack( alignment : .leading, spacing : 4 )
                                                {
                                                    Text({
                                                        if aiResult.isCorrect
                                                        {
                                                            return "AI Verification: Correct"
                                                        }
                                                        else
                                                        {
                                                            return "AI Verification: Incorrect"
                                                        }
                                                    }())
                                                        .font( .system( size : 14, weight : .semibold ) )
                                                        .foregroundStyle({
                                                            if aiResult.isCorrect
                                                            {
                                                                return AppColours.successColor
                                                            }
                                                            else
                                                            {
                                                                return AppColours.errorColor
                                                            }
                                                        }())
                                                    Text( aiResult.explanation )
                                                        .font( .system( size : 12 ) )
                                                        .foregroundStyle( AppColours.secondaryText )
                                                }
                                                Spacer( )
                                            }
                                            .padding( .horizontal, 12 )
                                            .padding( .vertical, 8 )
                                            .background(
                                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                                    .fill({
                                                        if aiResult.isCorrect
                                                        {
                                                            return AppColours.successColor.opacity(0.1)
                                                        }
                                                        else
                                                        {
                                                            return AppColours.errorColor.opacity(0.1)
                                                        }
                                                    }())
                                            )
                                            .transition( .opacity.combined( with : .scale( scale : 0.9 ) ) )
                                        }
                                    }
                                }
                            }
                        }
                        VStack( spacing : 12 )
                        {
                            // Only show Submit Answer button when answer hasn't been submitted yet
                            if isAnswerCorrect == nil
                        {
	                            Button(action: {
	                                if !isWaitingForDelay
	                                {
	                                    checkAnswer( )
	                                }
	                            }) {
	                                HStack( spacing : 8 )
	                                {
                                    Image( systemName : submitButtonIcon )
                                        .font( .system( size : 16, weight : .semibold ) )
                                    Text( submitButtonText )
                                        .font( .body.weight( .semibold ) )
                                }
                                .foregroundStyle( AppColours.primaryText )
                                .frame( maxWidth : .infinity )
                                .padding( .vertical, 14 )
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                        .fill( submitButtonBackgroundColor )
                                )
                            }
                            .buttonStyle( .plain )
                                .disabled( isWaitingForDelay )
                                .opacity( isWaitingForDelay ? 0.6 : 1.0 )
                            .animation(.easeInOut( duration : 0.2 ), value : isWaitingForDelay)
                            }

                            // show next question button when answer is submitted
                            if isAnswerCorrect != nil
                            {
                                Button( action :
                                {
                                    goToNextQuestion( )
                                } )
                                {
                                    HStack( spacing : 8 )
                                    {
                                        Text( "Continue" )
                                            .font( .body.weight( .semibold ) )
                                        Image( systemName : "chevron.right" )
                                            .font( .system( size : 16, weight : .semibold ) )
                                    }
                                    .foregroundStyle( AppColours.primaryText )
                                    .frame( maxWidth : .infinity )
                                    .padding( .vertical, 14 )
                                    .background(
                                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                            .fill( AppColours.buttonBackground )
                                    )
                                }
                                .buttonStyle( .plain )
                                .disabled( isWaitingForDelay )
                                .opacity({
                                    if isWaitingForDelay
                                    {
                                        return 0.6
                                    }
                                    else
                                    {
                                        return 1.0
                                    }
                                }())
                                .animation(.easeInOut( duration : 0.2 ), value : isWaitingForDelay)
                            }
                        }
                    }
                    .padding( .horizontal, 24 )
                    .padding( .bottom, 24 )
                }
            }
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .fill( Color.clear )
                    .glassEffect( .regular, in : .rect(cornerRadius: 24) )
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .stroke( AppColours.strongBorderColor, lineWidth : 1 )
            )
            .frame( maxWidth : 420 )
	                            .shadow(color: AppColours.shadowColor, radius: 20, x: 0, y: 10)
        }
    }

    // MARK: - Computed Properties

    // returns popup background colour based on answer
    private var answerFieldBackgroundColor : Color
    {
        let _tempIsCorrect = isAnswerCorrect
        if !(_tempIsCorrect == nil)
        {
            return AppColours.inputBackground
        }
        let isCorrect = _tempIsCorrect!

        if isCorrect && isAnswerAlmost {
            return Color.orange.opacity(0.15)
        }

        if isCorrect
        {
            return AppColours.successBackground
        }
        else
        {
            return AppColours.errorBackground
        }
    }


    // returns popup border colour based on answer
    private var answerFieldBorderColor : Color
    {
        let _tempIsCorrect2 = isAnswerCorrect
        if !(_tempIsCorrect2 == nil)
        {
            return AppColours.subtleText
        }
        let isCorrect = _tempIsCorrect2!

        if isCorrect && isAnswerAlmost {
            return Color.orange
        }


        if isCorrect
        {
            return AppColours.successColor
        }
        else
        {
            return AppColours.errorColor
        }
    }


    // returns button background colour according to answer correctness
    private var submitButtonBackgroundColor : Color
    {
        let _tempIsCorrect3 = isAnswerCorrect
        if !(_tempIsCorrect3 == nil)
        {
            return AppColours.buttonBackground
        }
        let isCorrect = _tempIsCorrect3!

        if isCorrect && isAnswerAlmost {
            return Color.orange.opacity(0.8)
        }

        if isCorrect
        {
            return AppColours.successBorder
        }
        else
        {
            return AppColours.errorBorder
        }
    }

    // decides popup button label
    private var submitButtonText : String
    {
        return "Submit Answer"
    }

    // decides popup button icon
    private var submitButtonIcon : String
    {
        if isWaitingForDelay
        {
            if isAnswerCorrect == true
            {
                return "checkmark.circle.fill"
            }
            else
            {
                return "paperplane.fill"
            }
        }

        let _tempIsCorrect4 = isAnswerCorrect
        if !(_tempIsCorrect4 == nil)
        {
            return "paperplane.fill"
        }
        let isCorrect = _tempIsCorrect4!

        if isCorrect
        {
            return "checkmark.circle.fill"
        }
        else
        {
            return "paperplane.fill"
        }
    }


    // MARK: - Almost Modal View

    /// Blocking modal for "Almost" decision (user must Accept or Reject)
    @ViewBuilder private var almostModalView: some SwiftUI.View
    {
        ZStack
        {
            // Dimmed background
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture { /* Prevent dismissal by tapping outside */ }

            VStack(spacing: 0)
            {
                VStack(spacing: 16)
                {
                    // Icon and title
                    VStack(spacing: 8)
                    {
                        Image(systemName: "questionmark.circle")
                            .font(.system(size: 36, weight: .medium))
                            .foregroundStyle(Color.orange)
                        Text("Almost Correct")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(AppColours.primaryText)
                    }

                    // Explanation
                    VStack(spacing: 12)
                    {
                        Text("Your answer is close to the expected answer.")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppColours.tertiaryText)
                            .multilineTextAlignment(.center)

                        // Show user answer
                        VStack(spacing: 8)
                        {
                            Text("Your answer:")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppColours.tertiaryText)
                            Text(userAnswer)
                                .font(.body.weight(.medium))
                                .foregroundStyle(AppColours.primaryText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .fill(Color.orange.opacity(0.15))
                                )
                                .overlay(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .stroke(Color.orange.opacity(0.3), lineWidth: 1)
                                )
                        }

                        // Show expected answer
                        VStack(spacing: 8)
                        {
                            Text("Expected answer:")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppColours.tertiaryText)
                            if let question = currentQuestion
                            {
                                Text(question.plainDefinition)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(AppColours.primaryText)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                            .fill(AppColours.successBackground)
                                    )
                                    .overlay(
                                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                            .stroke(AppColours.successColor.opacity(0.3), lineWidth: 1)
                                    )
                            }
                        }

                        // Show similarity score
                        if let result = matchResult
                        {
                            VStack(spacing: 8) {
                                // User-friendly similarity display
                                let similarityPercent = Int(result.score * 100)

                                // Determine which threshold was crossed
                                let thresholdCrossed = result.score >= 0.72 ? "Correct" : (result.score >= 0.62 ? "Almost" : "Incorrect")

                                Text("Similarity: \(similarityPercent)% (\(thresholdCrossed))")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(AppColours.tertiaryText)
                            }
                        }
                    }
                }
                .padding(.top, 24)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)

                // Action buttons
                VStack(spacing: 12)
                {
                    // Accept button
                    Button(action: { acceptAlmostAnswer() })
                    {
                        HStack(spacing: 8)
                        {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 16, weight: .semibold))
                            Text("Accept as Correct")
                                .font(.body.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                .fill(AppColours.successColor)
                        )
                    }
                    .buttonStyle(.plain)

                    // Reject button
                    Button(action: { rejectAlmostAnswer() })
                    {
                        HStack(spacing: 8)
                        {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 16, weight: .semibold))
                            Text("This is Wrong")
                                .font(.body.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                                .fill(AppColours.errorColor)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .fill(.ultraThinMaterial)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .stroke(AppColours.strongBorderColor, lineWidth: 1)
            )
            .frame(maxWidth: 440)
            .shadow(color: AppColours.shadowColor, radius: 20, x: 0, y: 10)
        }
    }

}
