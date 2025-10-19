import SwiftUI
import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// MARK: - Colors

// Get a random color for blocks
private func getRandomBlockColor() -> Color 
{
    if let randomColor = AppColors.blockColors.randomElement()
    {
        return randomColor
    }
    else
    {
        return AppColors.defaultBlockColor
    }
}

// MARK: - Block Shapes

// What all block shapes need to have
protocol BlockShape 
{
    var id: UUID { get }
    var cells: [BlockCell] { get }
    var dragPayload: String { get }
    var color: Color { get }
    var shapeType: BlockShapeType { get }
}

// All the different types of block shapes
enum BlockShapeType: String, CaseIterable 
{
    case single = "block1"
    case twoHorizontal = "block2"
    case threeHorizontal = "block3"
    case fourHorizontal = "block4"
    case fiveHorizontal = "block5"
    case lShape = "block6"
    case tShape = "block7"
    case square = "block8"
    case zShape = "block9"
    case plusShape = "block10"
    case corner = "block11"
    case step = "block12"
    
    var description: String 
    {
        switch self 
        {
        case .single: 
            return "Single square block"
        case .twoHorizontal: 
            return "Two-block shape (2x1 horizontal)"
        case .threeHorizontal: 
            return "Three-block line (3x1 horizontal)"
        case .fourHorizontal: 
            return "Four-block line (4x1 horizontal)"
        case .fiveHorizontal: 
            return "Five-block line (5x1 horizontal)"
        case .lShape: 
            return "L-shape (3 blocks)"
        case .tShape: 
            return "T-shape (4 blocks)"
        case .square: 
            return "2x2 square (4 blocks)"
        case .zShape: 
            return "Z-shape (4 blocks)"
        case .plusShape: 
            return "Plus-shape (5 blocks)"
        case .corner: 
            return "Corner shape (3 blocks)"
        case .step: 
            return "Step shape (3 blocks)"
        }
    }
}

// One cell in a block shape
struct BlockCell: Equatable, Hashable 
{
    let row: Int
    let col: Int
    
    init(_ row: Int, _ col: Int) 
    {
        self.row = row
        self.col = col
    }
}

// A position in the grid for animations
struct GridPosition: Equatable, Hashable 
{
    let row: Int
    let col: Int
    
    init(_ row: Int, _ col: Int) 
    {
        self.row = row
        self.col = col
    }
}

// MARK: - Block Shape Classes

// Base class for all block shapes
class BaseBlockShape: BlockShape 
{
    let id = UUID()
    let color: Color
    let shapeType: BlockShapeType
    
    // Each shape must say what cells it has
    var cells: [BlockCell] 
    {
        fatalError("Subclasses must implement cells")
    }
    
    var dragPayload: String 
    {
        return shapeType.rawValue
    }
    
    init(shapeType: BlockShapeType) 
    {
        self.shapeType = shapeType
        self.color = getRandomBlockColor()
    }
}

// MARK: - Individual Block Shapes

// Single square block
class SingleBlock: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0)]
    }
    
    init() 
    {
        super.init(shapeType: .single)
    }
}

// Two-block shape (2x1 horizontal)
class TwoBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1)]
    }
    
    init() 
    {
        super.init(shapeType: .twoHorizontal)
    }
}

// Three-block line (3x1 horizontal)
class ThreeBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2)]
    }
    
    init() 
    {
        super.init(shapeType: .threeHorizontal)
    }
}

// Four-block line (4x1 horizontal)
class FourBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3)]
    }
    
    init() 
    {
        super.init(shapeType: .fourHorizontal)
    }
}

// Five-block line (5x1 horizontal)
class FiveBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3), BlockCell(0, 4)]
    }
    
    init() 
    {
        super.init(shapeType: .fiveHorizontal)
    }
}

// L-shape (3 blocks)
class LBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init() 
    {
        super.init(shapeType: .lShape)
    }
}

// T-shape (4 blocks)
class TBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2)]
    }
    
    init() 
    {
        super.init(shapeType: .tShape)
    }
}

// 2x2 square (4 blocks)
class SquareBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init() 
    {
        super.init(shapeType: .square)
    }
}

// Z-shape (4 blocks)
class ZBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1), BlockCell(1, 2)]
    }
    
    init() 
    {
        super.init(shapeType: .zShape)
    }
}

// Plus-shape (5 blocks)
class PlusBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2), BlockCell(2, 1)]
    }
    
    init() 
    {
        super.init(shapeType: .plusShape)
    }
}

// Corner shape (3 blocks)
class CornerBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1)]
    }
    
    init() 
    {
        super.init(shapeType: .corner)
    }
}

// Step shape (3 blocks)
class StepBlockShape: BaseBlockShape 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init() 
    {
        super.init(shapeType: .step)
    }
}

// MARK: - Block Shape Classes with Specific Colors

// Base class for block shapes with specific colors
class BaseBlockShapeWithColor: BlockShape 
{
    let id = UUID()
    let color: Color
    let shapeType: BlockShapeType
    
    // Each shape must say what cells it has
    var cells: [BlockCell] 
    {
        fatalError("Subclasses must implement cells")
    }
    
    var dragPayload: String 
    {
        return shapeType.rawValue
    }
    
    init(shapeType: BlockShapeType, color: Color) 
    {
        self.shapeType = shapeType
        self.color = color
    }
}

// Color-specific block shapes
class SingleBlockWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .single, color: color)
    }
}

class TwoBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .twoHorizontal, color: color)
    }
}

class ThreeBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .threeHorizontal, color: color)
    }
}

class FourBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .fourHorizontal, color: color)
    }
}

class FiveBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(0, 2), BlockCell(0, 3), BlockCell(0, 4)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .fiveHorizontal, color: color)
    }
}

class LBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .lShape, color: color)
    }
}

class TBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .tShape, color: color)
    }
}

class SquareBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .square, color: color)
    }
}

class ZBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1), BlockCell(1, 2)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .zShape, color: color)
    }
}

class PlusBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 1), BlockCell(1, 0), BlockCell(1, 1), BlockCell(1, 2), BlockCell(2, 1)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .plusShape, color: color)
    }
}

class CornerBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(0, 1), BlockCell(1, 1)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .corner, color: color)
    }
}

class StepBlockShapeWithColor: BaseBlockShapeWithColor 
{
    override var cells: [BlockCell] 
    {
        return [BlockCell(0, 0), BlockCell(1, 0), BlockCell(1, 1)]
    }
    
    init(color: Color) 
    {
        super.init(shapeType: .step, color: color)
    }
}

// MARK: - Block Creation Functions

// Create a block shape from type
func createBlock(ofType type: BlockShapeType) -> BlockShape 
{
    switch type 
    {
        case .single:
            return SingleBlock()
        case .twoHorizontal:
            return TwoBlockShape()
        case .threeHorizontal:
            return ThreeBlockShape()
        case .fourHorizontal:
            return FourBlockShape()
        case .fiveHorizontal:
            return FiveBlockShape()
        case .lShape:
            return LBlockShape()
        case .tShape:
            return TBlockShape()
        case .square:
            return SquareBlockShape()
        case .zShape:
            return ZBlockShape()
        case .plusShape:
            return PlusBlockShape()
        case .corner:
            return CornerBlockShape()
        case .step:
            return StepBlockShape()
        }
    }

// Create a block shape from type with a specific color
func createBlockWithColor(ofType type: BlockShapeType, color: Color) -> BlockShape 
{
    switch type 
    {
        case .single:
            return SingleBlockWithColor(color: color)
        case .twoHorizontal:
            return TwoBlockShapeWithColor(color: color)
        case .threeHorizontal:
            return ThreeBlockShapeWithColor(color: color)
        case .fourHorizontal:
            return FourBlockShapeWithColor(color: color)
        case .fiveHorizontal:
            return FiveBlockShapeWithColor(color: color)
        case .lShape:
            return LBlockShapeWithColor(color: color)
        case .tShape:
            return TBlockShapeWithColor(color: color)
        case .square:
            return SquareBlockShapeWithColor(color: color)
        case .zShape:
            return ZBlockShapeWithColor(color: color)
        case .plusShape:
            return PlusBlockShapeWithColor(color: color)
        case .corner:
            return CornerBlockShapeWithColor(color: color)
        case .step:
            return StepBlockShapeWithColor(color: color)
        }
    }
    
// Generate random block shapes
func generateRandomBlocks(count: Int = 3) -> [BlockShape] 
{
    let allTypes = BlockShapeType.allCases
    let shuffledTypes = allTypes.shuffled()
    let selectedTypes = Array(shuffledTypes.prefix(count))
    
    var blocks: [BlockShape] = []
    for type in selectedTypes
    {
        let block = createBlock(ofType: type)
        blocks.append(block)
    }
    
    return blocks
}

// Generate random block shapes with unique colors
func generateRandomBlocksWithUniqueColors(count: Int = 3) -> [BlockShape] 
{
    let allTypes = BlockShapeType.allCases
    let shuffledTypes = allTypes.shuffled()
    let selectedTypes = Array(shuffledTypes.prefix(count))
    
    // Get unique colors for the blocks
    let availableColors = AppColors.blockColors.shuffled()
    let selectedColors = Array(availableColors.prefix(count))
    
    var blocks: [BlockShape] = []
    for (index, type) in selectedTypes.enumerated()
    {
        let block = createBlockWithColor(ofType: type, color: selectedColors[index])
        blocks.append(block)
    }
    
    return blocks
}

// Generate a single block with a unique color (excluding specified colors)
func generateBlockWithUniqueColor(excluding excludedColors: [Color]) -> BlockShape 
{
    let allTypes = BlockShapeType.allCases
    let randomType = allTypes.randomElement() ?? .single
    
    // Get available colors (excluding the ones already used)
    let availableColors = AppColors.blockColors.filter { color in
        !excludedColors.contains { excludedColor in
            // Compare colors by their RGB components since Color doesn't conform to Equatable
            color.description == excludedColor.description
        }
    }
    
    // If no colors are available (shouldn't happen with 10 colors), fall back to any color
    let selectedColor = availableColors.randomElement() ?? AppColors.defaultBlockColor
    
    return createBlockWithColor(ofType: randomType, color: selectedColor)
}

// MARK: - Game State

// Game state manager
class GameStateManager: ObservableObject 
{
    static let shared = GameStateManager()
    
    private init() {}
    
    @Published private var score: Int = 0
    private var linesCleared: Int = 0
    
    func getScore() -> Int 
    { 
        return score 
    }
    
    func getLinesCleared() -> Int 
    { 
        return linesCleared 
    }
    
    func addScore(_ points: Int) 
    {
        score += points
    }
    
    // Add points for placing a piece (1 point per square)
    func placePiece(_ block: BlockShape) 
    {
        let points = block.cells.count
        addScore(points)
    }
    
    // Add points for clearing lines (10 points per line)
    func clearLines(_ count: Int) 
    {
        linesCleared += count
        let points = count * 10
        addScore(points)
    }
    
    func reset() 
    {
        score = 0
        linesCleared = 0
    }
}

// A struct to hold blocks game summary information
struct BlocksSummary
{
    let totalBlocksPlaced: Int
    let totalLinesCleared: Int
    let finalScore: Int
    let sessionsCountBlocks: Int
    let avgTimeTakenBlocks: Double
}


struct BlocksView: View 
{
    let set: FlashcardSet
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    
    // 10x10 grid. Each cell stores a Color (nil = empty, Color = filled)
    @State private var grid: [[Color?]] = Array(repeating: Array(repeating: nil, count: 10), count: 10)
    @State private var availableBlocks: [BlockShape?] = Array(repeating: nil, count: 3)
    @State private var shakeBlockHolder = false
    @State private var clearingCells: Set<GridPosition> = []
    @StateObject private var gameState = GameStateManager.shared

    // Game over and results
    @State private var showResults = false
    @State private var gameOver = false
    @State private var blocksPlaced = 0
    @State private var linesCleared = 0
    
    // Database and session tracking
    @State private var sessionStarted = false
    @State private var sessionUserId: Int? = nil
    @State private var sessionSetId: Int? = nil
    @State private var sessionEnded = false
    @State private var gameStartTime: Date = Date()
    @State private var summaryData: BlocksSummary? = nil
    
    // Flashcard progress tracking
    private let scheduler = SM2Scheduler()
    @State private var database: OpaquePointer?
    @State private var answeredQuestions: [(question: Flashcard, isCorrect: Bool)] = []
    
    // Question popup state
    @State private var showQuestionPopup = false
    @State private var currentQuestion: Flashcard?
    @State private var userAnswer = ""
    @State private var isAnswerCorrect: Bool?
    @State private var isWaitingForDelay = false
    @State private var isAnimatingOut = false
    @State private var isAnimatingIn = false

    // Colors for the game
    private var backgroundColor: Color
    {
        return AppColors.background
    }
    
    private var boardColor: Color 
    { 
        return AppColors.lightBackground
    }
    
    private var cellEmptyColor: Color 
    { 
        return AppColors.subtleBackground
    }
    
    private var cellFilledColor: Color 
    { 
        return .accentColor 
    }

    // Generate new blocks (only called after correct answer)
    private func generateNewBlocks() 
    {
        // Count how many empty slots we have
        let emptySlots = availableBlocks.enumerated().compactMap { index, block in
            block == nil ? index : nil
        }
        
        if emptySlots.count == 3 
        {
            // All slots are empty - generate 3 blocks with unique colors
            let newBlocks = generateRandomBlocksWithUniqueColors(count: 3)
            for (index, block) in newBlocks.enumerated() 
            {
                availableBlocks[index] = block
            }
        }
        else 
        {
            // Some slots are filled - generate individual blocks for empty slots
            // We need to ensure colors don't conflict with existing blocks
            var existingColors = availableBlocks.compactMap { $0?.color }
            
            for index in emptySlots 
            {
                let newBlock = generateBlockWithUniqueColor(excluding: existingColors)
                availableBlocks[index] = newBlock
                existingColors.append(newBlock.color)
            }
        }
    }
    
    // Check if all blocks are used and show question popup if needed
    private func checkIfAllBlocksUsed() 
    {
        let allEmpty = availableBlocks.allSatisfy({ $0 == nil })
        if allEmpty 
        {
            displayQuestionPopup()
        }
    }
    
    // Load cards from the flashcard set
    private func loadCardsFromSet() -> [Flashcard] 
    {
        guard let setURL = UserSession.getSetURL(for: set.name) else { return [] }
        return MarkupParser.loadFlashcardsFromJSON(fileURL: setURL)
    }
    
    // Get a random flashcard from the set
    private func getRandomFlashcard() -> Flashcard? 
    {
        let cards = loadCardsFromSet()
        guard !cards.isEmpty else { return nil }
        let randomIndex = Int.random(in: 0..<cards.count)
        return cards[randomIndex]
    }
    
    // Show the question popup
    private func displayQuestionPopup()
    {
        guard let question = getRandomFlashcard() else { return }
        currentQuestion = question
        userAnswer = ""
        isAnswerCorrect = nil
        isWaitingForDelay = false
        isAnimatingOut = false
        isAnimatingIn = false
        showQuestionPopup = true
        
        // Start entrance animation
        withAnimation(.easeOut(duration: 0.3)) {
            isAnimatingIn = true
        }
    }
    
    // Check if user's answer is correct
    private func checkAnswer() 
    {
        guard let question = currentQuestion else { return }
        let userAnswerTrimmed = userAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        let correctAnswer = question.plainDefinition
        
        isAnswerCorrect = userAnswerTrimmed.lowercased() == correctAnswer.lowercased()
        
        // Track the answered question for database updates
        answeredQuestions.append((question: question, isCorrect: isAnswerCorrect == true))
        
        if isAnswerCorrect == true 
        {
            // Play correct answer sound
            Sound.correctAnswerBlocks()
            
            // Correct answer - wait 0.5 seconds then animate out and give new blocks
            isWaitingForDelay = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) 
            {
                // Start exit animation
                withAnimation(.easeInOut(duration: 0.3)) {
                    isAnimatingOut = true
                }
                
                // Close popup and generate new blocks after animation completes
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) 
                {
                    showQuestionPopup = false
                    isAnimatingOut = false
                    generateNewBlocks()
                    isWaitingForDelay = false
                }
            }
        } else {
            // Wrong answer - wait 1 second then automatically load new question
            isWaitingForDelay = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) 
            {
                showNewQuestion()
                isWaitingForDelay = false
            }
        }
    }
    
    // Show a new question (for wrong answers)
    private func showNewQuestion() 
    {
        guard let question = getRandomFlashcard() else { 
            // No more questions available, close popup and check for game over
            showQuestionPopup = false
            checkForGameOver()
            return 
        }
        currentQuestion = question
        userAnswer = ""
        isAnswerCorrect = nil
        isAnimatingIn = false
        
        // Start entrance animation for new question
        withAnimation(.easeOut(duration: 0.3)) {
            isAnimatingIn = true
        }
    }
    
    // Ensure flashcard exists in database and return its ID
    private func ensureFlashcardId(for question: Flashcard) -> Int64?
    {
        guard let database = self.database else 
        { 
            return nil 
        }
        guard let sessionSetId = self.sessionSetId else 
        { 
            return nil 
        }
        
        var statement: OpaquePointer?
        
        // Get plain text versions for database operations
        let term = question.plainTerm
        let definition = question.plainDefinition
        
        guard !term.isEmpty, !definition.isEmpty else 
        { 
            return nil 
        }
        
        var flashcardId: Int64 = 0
        
        // First, try to find existing flashcard
        let findSQL = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
        if sqlite3_prepare_v2(database, findSQL, -1, &statement, nil) == SQLITE_OK 
        {
            sqlite3_bind_int64(statement, 1, Int64(sessionSetId))
            sqlite3_bind_text(statement, 2, (term as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 3, (definition as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(statement) == SQLITE_ROW 
            {
                flashcardId = sqlite3_column_int64(statement, 0)
            }
            sqlite3_finalize(statement)
        }
        
        // If not found, create new flashcard
        if flashcardId == 0 
        {
            let nextId = DatabaseManager.nextAvailableId(db: database, table: "flashcards") ?? 1
            let insertSQL = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
            
            if sqlite3_prepare_v2(database, insertSQL, -1, &statement, nil) == SQLITE_OK 
            {
                sqlite3_bind_int64(statement, 1, sqlite3_int64(nextId))
                sqlite3_bind_int64(statement, 2, Int64(sessionSetId))
                sqlite3_bind_text(statement, 3, (term as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(statement, 4, (definition as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                if sqlite3_step(statement) == SQLITE_DONE 
                {
                    flashcardId = sqlite3_int64(nextId)
                }
                sqlite3_finalize(statement)
            }
        }
        
        return flashcardId == 0 ? nil : flashcardId
    }
    
    // Commit all answered questions to the database
    private func commitAnsweredQuestions()
    {
        guard let userId = sessionUserId else { return }
        
        for (question, isCorrect) in answeredQuestions 
        {
            let score: Score = isCorrect ? .good : .blackout
            let evaluation = Evaluation(score: score)
            
            if let flashcardId = ensureFlashcardId(for: question) 
            {
                scheduler.updateProgress(for: Int(flashcardId), userId: userId, evaluation: evaluation)
            }
        }
        
        // Clear the answered questions array
        answeredQuestions.removeAll()
    }
    
    // Check if any of the available blocks can be placed anywhere on the board
    private func canPlaceAnyBlock() -> Bool
    {
        for block in availableBlocks 
        {
            if let block = block 
            {
                // Try to place this block at every possible position
                for row in 0..<10 
                {
                    for col in 0..<10 
                    {
                        // Try placing with each cell of the block as the anchor point
                        for cell in block.cells 
                        {
                            let canPlace = canPlaceBlockAtPosition(
                                block: block, 
                                targetRow: row, 
                                targetCol: col, 
                                anchorRow: cell.row, 
                                anchorCol: cell.col
                            )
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
    
    // Check if a block can be placed at a specific position with a specific anchor
    private func canPlaceBlockAtPosition(block: BlockShape, targetRow: Int, targetCol: Int, anchorRow: Int, anchorCol: Int) -> Bool
    {
        for cell in block.cells 
        {
            let finalRow = targetRow + (cell.row - anchorRow)
            let finalCol = targetCol + (cell.col - anchorCol)
            
            // Check if position is within grid bounds
            if finalRow >= 10 || finalCol >= 10 || finalRow < 0 || finalCol < 0 
            {
                return false
            }
            
            // Check if position is already filled
            if grid[finalRow][finalCol] != nil 
            {
                return false
            }
        }
        return true
    }
    
    // Check for game over and show results if needed
    private func checkForGameOver() 
    {
        // Don't trigger game over if we're showing a question popup
        // The game should only end if no blocks can be placed and we're not in a popup state
        if !canPlaceAnyBlock() && !showQuestionPopup 
        {
            gameOver = true
            finishGame()
        }
    }
    
    // Setup database and session tracking
    private func setupDatabaseAndSession() 
    {
        let setName = set.name
        
        do 
        { 
            _ = try DatabaseManager.ensureDatabaseExists() 
        } 
        catch 
        { 
            return 
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else 
        { 
            return 
        }
        self.database = db
        
        // Get user ID from UserSession
        if let username = UserSession.currentUsername 
        {
            sessionUserId = SetPersistence.dbUserId(for: username, db: db)
        }
        
        // Get set ID from database
        var statement: OpaquePointer?
        let sql = "SELECT id FROM flashcard_sets WHERE name=? LIMIT 1;"
        
        if sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK 
        {
            sqlite3_bind_text(statement, 1, (setName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            if sqlite3_step(statement) == SQLITE_ROW 
            {
                sessionSetId = Int(sqlite3_column_int64(statement, 0))
            }
            sqlite3_finalize(statement)
        }
        
        // Start session tracking
        if let userId = sessionUserId, let setId = sessionSetId 
        {
            GameSessionTracker.shared.startSession(userId: userId, setId: setId, mode: .blocks)
            sessionStarted = true
            gameStartTime = Date()
        }
    }
    
    // Finish the game and update database
    private func finishGame() 
    {
        // Commit all answered questions to the database
        commitAnsweredQuestions()
        
        // End session tracking
        if sessionStarted, !sessionEnded, let userId = sessionUserId, let setId = sessionSetId 
        {
            GameSessionTracker.shared.endSession(userId: userId, setId: setId, mode: .blocks)
            sessionEnded = true
        }
        
        // Load and present summary
        loadAndPresentSummary()
        showResults = true
    }
    
    // Load summary data from database and present it
    private func loadAndPresentSummary() 
    {
        guard let userId = sessionUserId, let setId = sessionSetId else 
        {
            showBasicSummary()
            return
        }
        
        do 
        { 
            _ = try DatabaseManager.ensureDatabaseExists() 
        } 
        catch 
        {
            showBasicSummary()
            return
        }
        
        var database: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &database) == SQLITE_OK else 
        {
            showBasicSummary()
            return
        }
        
        defer 
        { 
            if let database 
            { 
                sqlite3_close(database) 
            } 
        }
        
        _ = sqlite3_exec(database, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        var sessionsCountBlocks: Int = 0
        var avgTimeTakenBlocks: Double = 0.0

        var statement: OpaquePointer?
        let sql = "SELECT sessions_count_blocks, avg_time_taken_blocks FROM user_set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        
        if sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK 
        {
            sqlite3_bind_int64(statement, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(statement, 2, sqlite3_int64(setId))
            
            if sqlite3_step(statement) == SQLITE_ROW 
            {
                sessionsCountBlocks = Int(sqlite3_column_int64(statement, 0))
                avgTimeTakenBlocks = sqlite3_column_double(statement, 1)
            }
            sqlite3_finalize(statement)
        }

        DispatchQueue.main.async 
        {
            self.summaryData = BlocksSummary(
                totalBlocksPlaced: self.blocksPlaced,
                totalLinesCleared: self.linesCleared,
                finalScore: self.gameState.getScore(),
                sessionsCountBlocks: sessionsCountBlocks,
                avgTimeTakenBlocks: avgTimeTakenBlocks
            )
        }
    }
    
    // Show basic summary without database data
    private func showBasicSummary() 
    {
        DispatchQueue.main.async 
        {
            self.summaryData = BlocksSummary(
                totalBlocksPlaced: self.blocksPlaced,
                totalLinesCleared: self.linesCleared,
                finalScore: self.gameState.getScore(),
                sessionsCountBlocks: 0,
                avgTimeTakenBlocks: 0.0
            )
        }
    }
    
    
    var body: some View 
    {
        ZStack 
        {
            backgroundColor.ignoresSafeArea()

            VStack(spacing: 18) 
            {
                // Top bar with back button and set name
                HStack(spacing: 12) 
                {
                    Button(action: { 
                        if let onBack 
                        { 
                            onBack() 
                        } 
                        else 
                        { 
                            dismiss() 
                        } 
                    }) 
                    {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                    
                    Text(set.name)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.white)
                    
                    Spacer()
                    
                    Text("Score: \(gameState.getScore())")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                        .padding(.vertical, 6)
                        .padding(.horizontal, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.clear)
                                .glassEffect(.regular, in: .rect(cornerRadius: 10))
                        )
                }

                Spacer(minLength: 8)

                // Game board
                BoardView(grid: $grid,
                          availableBlocks: $availableBlocks,
                          boardColor: boardColor,
                          cellEmptyColor: cellEmptyColor,
                          cellFilledColor: cellFilledColor,
                          onPlacementFailed: { shakeBlockHolder = true },
                          clearingCells: $clearingCells,
                          onBlockPlaced: { 
                              blocksPlaced += 1
                              checkIfAllBlocksUsed()
                              checkForGameOver()
                          },
                          onLinesCleared: { count in
                              linesCleared += count
                          })
                    .frame(width: 520, height: 520)
                    .padding(.horizontal, 0)

                BlockHolder(cellCornerRadius: 6, availableBlocks: $availableBlocks, shake: $shakeBlockHolder)
                    .padding(.top, 8)
                    .frame(width: 520)

                Spacer(minLength: 8)
            }
            .padding(20)
        }
        .navigationTitle("Blocks")
        .onAppear 
        {
            // Setup database and session tracking
            setupDatabaseAndSession()
            
            // Initialize blocks when view appears
            let allEmpty = availableBlocks.allSatisfy({ $0 == nil })
            if allEmpty 
            {
                // Generate initial 3 blocks with unique colors
                let initialBlocks = generateRandomBlocksWithUniqueColors(count: 3)
                for (index, block) in initialBlocks.enumerated() 
                {
                    availableBlocks[index] = block
                }
            }
        }
        .sheet(isPresented: $showResults)
        {
            resultsSheetView
        }
        .onDisappear
        {
            if sessionStarted, !sessionEnded, let userId = sessionUserId, let setId = sessionSetId
            {
                GameSessionTracker.shared.endSession(userId: userId, setId: setId, mode: .blocks)
                sessionEnded = true
            }
            
            // Close database connection
            if let database = database 
            { 
                sqlite3_close(database) 
                self.database = nil
            }
        }
        .overlay(
            // Question popup overlay
            Group {
                if showQuestionPopup {
                    questionPopupView
                        .scaleEffect(isAnimatingOut ? 0.8 : (isAnimatingIn ? 1.0 : 0.8))
                        .opacity(isAnimatingOut ? 0.0 : (isAnimatingIn ? 1.0 : 0.0))
                        .animation(.easeInOut(duration: 0.3), value: isAnimatingOut)
                        .animation(.easeOut(duration: 0.3), value: isAnimatingIn)
                }
            }
        )
    }
    
    // Results popup that matches FlashcardReview and Quiz style
    @ViewBuilder
    private var resultsSheetView: some View
    {
        let totalBlocksPlaced = summaryData?.totalBlocksPlaced ?? blocksPlaced
        let totalLinesCleared = summaryData?.totalLinesCleared ?? linesCleared
        let finalScore = summaryData?.finalScore ?? gameState.getScore()
        let sessionsCountBlocks = summaryData?.sessionsCountBlocks ?? 0
        let avgTimeTakenBlocks = summaryData?.avgTimeTakenBlocks ?? 0.0
        
        VStack(spacing: 12)
        {
                Text("Game Over")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)
            
            HStack
            { 
                Text("Final Score").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(finalScore)").foregroundStyle(AppColors.primaryText) 
            }
            
            HStack
            { 
                Text("Blocks Placed").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(totalBlocksPlaced)").foregroundStyle(AppColors.primaryText) 
            }
            
            HStack
            {
                Text("Lines Cleared").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(totalLinesCleared)").foregroundStyle(AppColors.primaryText)
            }
            
            HStack
            { 
                Text("Blocks Remaining").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(availableBlocks.compactMap { $0 }.count)").foregroundStyle(AppColors.primaryText) 
            }
            
            HStack
            { 
                Text("Total Sessions").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(sessionsCountBlocks)").foregroundStyle(AppColors.primaryText) 
            }
            
            HStack
            { 
                Text("Avg Time/Session").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text(String(format: "%.1fs", avgTimeTakenBlocks)).foregroundStyle(AppColors.primaryText) 
            }
            
            Button("Done")
            {
                showResults = false
                if let onBack { onBack() } else { dismiss() }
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
    
    // Question popup view
    @ViewBuilder
    private var questionPopupView: some View
    {
        ZStack 
        {
            VStack(spacing: 0) 
            {
                if let question = currentQuestion 
                {
                    // Header section
                    VStack(spacing: 16) 
                    {
                        // Icon and title
                        VStack(spacing: 8) 
                        {
                            Image(systemName: "brain.head.profile")
                                .font(.system(size: 32, weight: .medium))
                                .foregroundStyle(AppColors.tertiaryText)
                            
                            Text("Quick Quiz")
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(AppColors.primaryText)
                        }
                        
                        // Question prompt
                        VStack(spacing: 12) 
                        {
                            Text("What is the definition of:")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(AppColors.tertiaryText)
                            
                            Text(question.formattedTerm)
                                .multilineTextAlignment(.center)
                                .lineLimit(4)
                                .minimumScaleFactor(0.7)
                                .padding(.horizontal, 16)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.top, 24)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
                    
                    // Content section
                    VStack(spacing: 20) 
                    {
                        // Answer input field
                        VStack(spacing: 8) 
                        {
                            TextField("Type your answer here...", text: $userAnswer)
                                .textFieldStyle(.plain)
                                .font(.body)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(answerFieldBackgroundColor)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .stroke(answerFieldBorderColor, lineWidth: 1.5)
                                        )
                                )
                                .disabled(isAnswerCorrect != nil || isWaitingForDelay)
                                .onSubmit {
                                    if isAnswerCorrect == nil && !isWaitingForDelay {
                                        checkAnswer()
                                    }
                                }
                                .animation(.easeInOut(duration: 0.2), value: isAnswerCorrect)
                            
                            // Feedback message
                            if let isCorrect = isAnswerCorrect 
                            {
                                HStack(spacing: 6) 
                                {
                                    Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(isCorrect ? AppColors.successColor : AppColors.errorColor)
                                    
                                    Text(isCorrect ? "Correct!" : "Not quite right")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(isCorrect ? AppColors.successColor : AppColors.errorColor)
                                }
                                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                            }
                        }
                        
                        // Action buttons
                        VStack(spacing: 12) 
                        {
                            // Primary action button
                            Button(action: {
                                if isAnswerCorrect == nil && !isWaitingForDelay {
                                    checkAnswer()
                                }
                            }) 
                            {
                                HStack(spacing: 8) 
                                {
                                    Image(systemName: submitButtonIcon)
                                        .font(.system(size: 16, weight: .semibold))
                                    
                                    Text(submitButtonText)
                                        .font(.body.weight(.semibold))
                                }
                                .foregroundStyle(AppColors.primaryText)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(submitButtonBackgroundColor)
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(isAnswerCorrect != nil || isWaitingForDelay)
                            .opacity(isAnswerCorrect == nil || isWaitingForDelay ? 1.0 : 0.6)
                            .animation(.easeInOut(duration: 0.2), value: isAnswerCorrect)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(AppColors.strongBorderColor, lineWidth: 1)
            )
            .frame(maxWidth: 420)
            .shadow(color: AppColors.shadowColor, radius: 20, x: 0, y: 10)
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: showQuestionPopup)
    }
    
    // Helper computed properties for the popup
    private var answerFieldBackgroundColor: Color 
    {
        if let isCorrect = isAnswerCorrect 
        {
            return isCorrect ? AppColors.successBackground : AppColors.errorBackground
        }
        return AppColors.inputBackground
    }
    
    private var answerFieldBorderColor: Color 
    {
        if let isCorrect = isAnswerCorrect 
        {
            return isCorrect ? AppColors.successColor : AppColors.errorColor
        }
        return AppColors.subtleText
    }
    
    private var submitButtonBackgroundColor: Color 
    {
        if let isCorrect = isAnswerCorrect 
        {
            return isCorrect ? AppColors.successBorder : AppColors.errorBorder
        }
        return AppColors.buttonBackground
    }
    
    private var submitButtonText: String 
    {
        if isWaitingForDelay 
        {
            if isAnswerCorrect == true {
                return "Correct! Getting new blocks..."
            } else {
                return "Submit Answer"
            }
        }
        else if let isCorrect = isAnswerCorrect 
        {
            return isCorrect ? "Correct!" : "Submit Answer"
        }
        return "Submit Answer"
    }
    
    private var submitButtonIcon: String 
    {
        if isWaitingForDelay 
        {
            if isAnswerCorrect == true {
                return "checkmark.circle.fill"
            } else {
                return "paperplane.fill"
            }
        }
        else if let isCorrect = isAnswerCorrect 
        {
            return isCorrect ? "checkmark.circle.fill" : "paperplane.fill"
        }
        return "paperplane.fill"
    }
    
} // End of BlocksView

// Board view that draws a 10x10 grid
struct BoardView: View 
{
    @Binding var grid: [[Color?]]
    @Binding var availableBlocks: [BlockShape?]

    var boardColor: Color
    var cellEmptyColor: Color
    var cellFilledColor: Color
    var onPlacementFailed: () -> Void
    @Binding var clearingCells: Set<GridPosition>
    var onBlockPlaced: () -> Void
    var onLinesCleared: (Int) -> Void

    // Corner radius for the board and cells
    private let boardCornerRadius: CGFloat = 16
    private let cellCornerRadius: CGFloat = 6

    // Clear any row or column that is fully filled
    private func clearCompletedLines() 
    {
        let gridSize = 10

        // Find rows to clear
        var rowsToClear: [Int] = []
        for row in 0..<gridSize 
        {
            var isRowFull = true
            for col in 0..<gridSize 
            {
                if grid[row][col] == nil 
                {
                    isRowFull = false
                    break
                }
            }
            if isRowFull 
            { 
                rowsToClear.append(row) 
            }
        }

        // Find columns to clear
        var colsToClear: [Int] = []
        for col in 0..<gridSize 
        {
            var isColFull = true
            for row in 0..<gridSize 
            {
                if grid[row][col] == nil 
                {
                    isColFull = false
                    break
                }
            }
            if isColFull 
            { 
                colsToClear.append(col) 
            }
        }

        // If there are lines to clear, animate them
        let hasRowsToClear = !rowsToClear.isEmpty
        let hasColsToClear = !colsToClear.isEmpty
        if hasRowsToClear || hasColsToClear 
        {
            // Mark cells for clearing animation
            var cellsToClear: Set<GridPosition> = []
            
            // Add row cells
            for row in rowsToClear 
            {
                for col in 0..<gridSize 
                {
                    cellsToClear.insert(GridPosition(row, col))
                }
            }
            
            // Add column cells
            for col in colsToClear 
            {
                for row in 0..<gridSize 
                {
                    cellsToClear.insert(GridPosition(row, col))
                }
            }
            
            // Start animation
            clearingCells = cellsToClear
            
            // Clear the cells after animation delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) 
            {
                // Clear rows
                for row in rowsToClear 
                {
                    for col in 0..<gridSize 
                    {
                        grid[row][col] = nil
                    }
                }

                // Clear columns
                for col in colsToClear 
                {
                    for row in 0..<gridSize 
                    {
                        grid[row][col] = nil
                    }
                }
                
                // Remove from clearing set
                clearingCells.removeAll()
                
                // Update score
                let totalLinesCleared = rowsToClear.count + colsToClear.count
                GameStateManager.shared.clearLines(totalLinesCleared)
                onLinesCleared(totalLinesCleared)
            }
        }
    }

    var body: some View 
    {
        GeometryReader { geometry in
            // Make the board square and centered
            let side = min(geometry.size.width, geometry.size.height)
            let cellSpacing: CGFloat = 4
            let columns = 10
            let rows = 10
            let calculatedCellSize = (side - (CGFloat(columns + 1) * cellSpacing)) / CGFloat(columns)
            let cellSize = max(calculatedCellSize, 35) // Match the block size (35px)

            ZStack 
            {
                // Board background
                RoundedRectangle(cornerRadius: boardCornerRadius, style: .continuous)
                    .fill(boardColor)

                // Grid content
                VStack(spacing: cellSpacing) 
                {
                    ForEach(0..<rows, id: \.self) { row in
                        HStack(spacing: cellSpacing) 
                        {
                            ForEach(0..<columns, id: \.self) { col in
                                let cellColor = grid[row][col]
                                let isFilled = cellColor != nil
                                let isClearing = clearingCells.contains(GridPosition(row, col))
                                
                                RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                                    .fill(isFilled ? (cellColor ?? cellFilledColor) : cellEmptyColor)
                                    .frame(width: cellSize, height: cellSize)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                                            .stroke(AppColors.inputBorder, lineWidth: 1)
                                    )
                                    .scaleEffect(isClearing ? 0.1 : 1.0)
                                    .opacity(isClearing ? 0.0 : 1.0)
                                    .animation(.easeInOut(duration: 0.3), value: isClearing)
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
        guard let provider = providers.first else 
        { 
            return false 
        }
        
                                            _ = provider.loadObject(ofClass: String.self) { str, _ in
                                                guard let payload = str else { return }

            // Expected payload format: "block:<uuid>:<dragPayload>:<dragSubRow>:<dragSubCol>"
            let parts = payload.split(separator: ":")
            guard parts.count == 5,
                  parts[0] == "block",
                  let draggedBlockId = UUID(uuidString: String(parts[1])),
                  let draggedSubRow = Int(parts[3]),
                  let draggedSubCol = Int(parts[4]) else 
            {
                                                    return
                                                }

                                                // Find the matching block shape by id
            if let blockIndex = availableBlocks.firstIndex(where: { $0?.id == draggedBlockId }),
               let block = availableBlocks[blockIndex] 
            {
                                                    // Check if all cells can be placed
                let canPlace = canPlaceBlock(block: block, targetRow: targetRow, targetCol: targetCol, draggedSubRow: draggedSubRow, draggedSubCol: draggedSubCol)
                
                if canPlace 
                {
                    DispatchQueue.main.async 
                    {
                                                            // Place all cells of the block with their color
                        placeBlock(block: block, targetRow: targetRow, targetCol: targetCol, draggedSubRow: draggedSubRow, draggedSubCol: draggedSubCol)
                                                            
                                                            // Add score for placing the piece
                        GameStateManager.shared.placePiece(block)
                                                            
                                                            // Play block placement sound
                                                            Sound.blockPlaced()
                                                            
                                                            // Clear any completed lines created by this placement
                                                            clearCompletedLines()

                                                            // Remove the used block by setting it to nil
                        availableBlocks[blockIndex] = nil
                                                            
                        // Notify that a block was placed
                        onBlockPlaced()
                                                        }
                } 
                else 
                {
                                                        // Placement failed - trigger shake animation
                    DispatchQueue.main.async 
                    {
                                                            onPlacementFailed()
                                                        }
                                                    }
                                                }
                                            }
                                            return true
                                        }
    
    // Check if a block can be placed at the target location
    private func canPlaceBlock(block: BlockShape, targetRow: Int, targetCol: Int, draggedSubRow: Int, draggedSubCol: Int) -> Bool
    {
        for cell in block.cells 
        {
            let targetRowForCell = targetRow + (cell.row - draggedSubRow)
            let targetColForCell = targetCol + (cell.col - draggedSubCol)
            
            // Check if position is within grid bounds
            if targetRowForCell >= 10 || targetColForCell >= 10 || targetRowForCell < 0 || targetColForCell < 0 
            {
                                        return false
                                    }
            
            // Check if position is already filled
            if grid[targetRowForCell][targetColForCell] != nil 
            {
                return false
            }
        }
        return true
    }
    
    // Place a block at the target location
    private func placeBlock(block: BlockShape, targetRow: Int, targetCol: Int, draggedSubRow: Int, draggedSubCol: Int)
    {
        for cell in block.cells 
        {
            let targetRowForCell = targetRow + (cell.row - draggedSubRow)
            let targetColForCell = targetCol + (cell.col - draggedSubCol)
            grid[targetRowForCell][targetColForCell] = block.color
        }
    }
}

struct DragPreviewShape: View 
{
    let block: BlockShape
    let cellCornerRadius: CGFloat
    
    var body: some View 
    {
        let cellSize: CGFloat = 35
        let spacing: CGFloat = 2
        
        // Calculate the bounds of the block shape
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
                
                RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                    .fill(block.color)
                    .frame(width: cellSize, height: cellSize)
                    .overlay(
                        RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                            .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                    )
                    .position(
                        x: CGFloat(relativeCol) * (cellSize + spacing) + cellSize / 2,
                        y: CGFloat(relativeRow) * (cellSize + spacing) + cellSize / 2
                    )
            }
        }
        .frame(width: shapeWidth, height: shapeHeight)
        .opacity(0.8) // Slightly transparent during drag
    }
}

struct BlockShapeView: View 
{
    let block: BlockShape
    let cellCornerRadius: CGFloat
    
    var body: some View 
    {
        GeometryReader { geometry in
            let cellSize: CGFloat = 35
            let spacing: CGFloat = 2
            
            // Calculate the bounds of the block shape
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
                    
                    RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                        .fill(block.color)
                        .frame(width: cellSize, height: cellSize)
                        .overlay(
                            RoundedRectangle(cornerRadius: cellCornerRadius, style: .continuous)
                                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                        )
                        .position(
                            x: CGFloat(relativeCol) * (cellSize + spacing) + cellSize / 2,
                            y: CGFloat(relativeRow) * (cellSize + spacing) + cellSize / 2
                        )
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

struct BlockHolder: View 
{
    var cellCornerRadius: CGFloat
    @Binding var availableBlocks: [BlockShape?]
    @Binding var shake: Bool

    var body: some View 
    {
        // Keep spacing symmetric under the board (520pt wide)
        let holderWidth: CGFloat = 520
        let holderHeight: CGFloat = 90
        let slotSpacing: CGFloat = 120 // spacing between slot centers

        return HStack(spacing: slotSpacing) 
        {
            // Left slot
            Group 
            {
                if let block = availableBlocks[0] 
                {
                    BlockShapeView(block: block, cellCornerRadius: cellCornerRadius)
                } 
                else 
                {
                    Color.clear.frame(minWidth: 75, minHeight: 50)
                }
            }
            .frame(maxWidth: .infinity)

            // Middle slot (anchored to center of holder)
            Group 
            {
                if let block = availableBlocks[1] 
                {
                    BlockShapeView(block: block, cellCornerRadius: cellCornerRadius)
                } 
                else 
                {
                    Color.clear.frame(minWidth: 75, minHeight: 50)
                }
            }
            .frame(maxWidth: .infinity)

            // Right slot
            Group 
            {
                if let block = availableBlocks[2] 
                {
                    BlockShapeView(block: block, cellCornerRadius: cellCornerRadius)
                } 
                else 
                {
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
            if newValue 
            {
                // Reset shake after animation completes
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) 
                {
                    shake = false
                }
            }
        }
    }
}


 

