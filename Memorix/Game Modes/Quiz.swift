//
//  Quiz.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation
import SQLite3
import AppKit

// MARK: - Simple helpers for formatting parsing

// A simple struct to keep track of text formatting
struct TextFormatting
{
    var isBold = false
    var isItalic = false
    var isUnderlined = false
    var isStrikethrough = false
    var highlightColor: Color? = nil
    var textColor: Color? = nil
    var isSubscript = false
    var isSuperscript = false
}

// Helper function to convert color names to SwiftUI colors
func getColorFromName(_ colorName: String) -> Color?
{
    let color = AppColors.colorFromName(colorName)
    // Only return the color if it's not the default blue (meaning it was a recognized color)
    return color == .blue && colorName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() != "blue" ? nil : color
}

// Helper function to apply formatting to text and add it to the result
func addFormattedText(
    text: String,
    to result: inout AttributedString,
    using formatting: TextFormatting
)
{
    if text.isEmpty
    {
        return
    }
    
    var formattedText = AttributedString(text)
    let textRange = formattedText.startIndex..<formattedText.endIndex
    
    // Apply bold and italic
    var presentationIntent: InlinePresentationIntent = []
    if formatting.isBold
    {
        presentationIntent.insert(.stronglyEmphasized)
    }
    if formatting.isItalic
    {
        presentationIntent.insert(.emphasized)
    }
    if !presentationIntent.isEmpty
    {
        formattedText[textRange].inlinePresentationIntent = presentationIntent
    }
    
    // Apply underline
    if formatting.isUnderlined
    {
        formattedText[textRange].underlineStyle = .single
    }
    
    // Apply strikethrough
    if formatting.isStrikethrough
    {
        formattedText[textRange].strikethroughStyle = .single
    }
    
    // Apply highlight color
    if let highlightColor = formatting.highlightColor
    {
        formattedText[textRange].backgroundColor = highlightColor
    }
    
    // Apply text color
    if let textColor = formatting.textColor
    {
        formattedText[textRange].foregroundColor = textColor
    }
    
    // Apply subscript
    if formatting.isSubscript
    {
        formattedText[textRange].baselineOffset = -3
    }
    
    // Apply superscript
    if formatting.isSuperscript
    {
        formattedText[textRange].baselineOffset = 3
    }
    
    result.append(formattedText)
}

// Helper function to check if we're at the start of a specific string
func isAtString(
    position: Int,
    in characters: [Character],
    lookingFor: String
) -> Bool
{
    let lookingForCount = lookingFor.count
    if position + lookingForCount > characters.count
    {
        return false
    }
    
    let substring = String(characters[position..<(position + lookingForCount)])
    return substring == lookingFor
}

// Helper function to find the end of an HTML tag
func findTagEnd(
    startPosition: Int,
    in characters: [Character]
) -> Int?
{
    var position = startPosition
    while position < characters.count
    {
        if characters[position] == ">"
        {
            return position
        }
        position += 1
    }
    return nil
}

// Helper function to extract color from HTML style attribute
func extractColorFromStyle(
    tag: String,
    styleAttribute: String
) -> Color?
{
    if let styleRange = tag.range(of: styleAttribute)
    {
        let afterStyle = tag[styleRange.upperBound...]
        if let endQuote = afterStyle.firstIndex(of: "\"")
        {
            let colorName = afterStyle[..<endQuote]
            return getColorFromName(String(colorName))
        }
    }
    return nil
}

// Main function to parse markup and create formatted text
func quizParseSavedMarkup(_ inputString: String) -> AttributedString
{
    var result = AttributedString("")
    var currentFormatting = TextFormatting()
    let characters = Array(inputString)
    var currentPosition = 0
    var textBuffer = ""
    
    while currentPosition < characters.count
    {
        // Handle escaped characters
        if isAtString(position: currentPosition, in: characters, lookingFor: "\\*")
        {
            textBuffer.append("*")
            currentPosition += 2
            continue
        }
        
        if isAtString(position: currentPosition, in: characters, lookingFor: "\\~")
        {
            textBuffer.append("~")
            currentPosition += 2
            continue
        }
        
        // Handle HTML entities
        if isAtString(position: currentPosition, in: characters, lookingFor: "&lt;")
        {
            textBuffer.append("<")
            currentPosition += 4
            continue
        }
        
        if isAtString(position: currentPosition, in: characters, lookingFor: "&gt;")
        {
            textBuffer.append(">")
            currentPosition += 4
            continue
        }
        
        // Handle bold formatting
        if isAtString(position: currentPosition, in: characters, lookingFor: "**")
        {
            addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
            textBuffer = ""
            currentFormatting.isBold.toggle()
            currentPosition += 2
            continue
        }
        
        // Handle strikethrough formatting
        if isAtString(position: currentPosition, in: characters, lookingFor: "~~")
        {
            addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
            textBuffer = ""
            currentFormatting.isStrikethrough.toggle()
            currentPosition += 2
            continue
        }
        
        // Handle italic formatting
        if isAtString(position: currentPosition, in: characters, lookingFor: "*")
        {
            addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
            textBuffer = ""
            currentFormatting.isItalic.toggle()
            currentPosition += 1
            continue
        }
        
        // Handle underline start
        if isAtString(position: currentPosition, in: characters, lookingFor: "<u>")
        {
            addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
            textBuffer = ""
            currentFormatting.isUnderlined = true
            currentPosition += 3
            continue
        }
        
        // Handle underline end
        if isAtString(position: currentPosition, in: characters, lookingFor: "</u>")
        {
            addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
            textBuffer = ""
            currentFormatting.isUnderlined = false
            currentPosition += 4
            continue
        }
        
        // Handle highlight start
        if isAtString(position: currentPosition, in: characters, lookingFor: "<mark")
        {
            if let tagEnd = findTagEnd(startPosition: currentPosition, in: characters)
            {
                let tag = String(characters[currentPosition...tagEnd])
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                
                if let color = extractColorFromStyle(tag: tag, styleAttribute: "style=\"background-color:")
                {
                    currentFormatting.highlightColor = color
                }
                else
                {
                    currentFormatting.highlightColor = .yellow
                }
                
                currentPosition = tagEnd + 1
                continue
            }
        }
        
        // Handle highlight end
        if isAtString(position: currentPosition, in: characters, lookingFor: "</mark>")
        {
            addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
            textBuffer = ""
            currentFormatting.highlightColor = nil
            currentPosition += 7
            continue
        }
        
        // Handle subscript start
        if isAtString(position: currentPosition, in: characters, lookingFor: "<sub>")
        {
            addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
            textBuffer = ""
            currentFormatting.isSubscript = true
            currentFormatting.isSuperscript = false
            currentPosition += 5
            continue
        }
        
        // Handle subscript end
        if isAtString(position: currentPosition, in: characters, lookingFor: "</sub>")
        {
            addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
            textBuffer = ""
            currentFormatting.isSubscript = false
            currentPosition += 6
            continue
        }
        
        // Handle superscript start
        if isAtString(position: currentPosition, in: characters, lookingFor: "<sup>")
        {
            addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
            textBuffer = ""
            currentFormatting.isSuperscript = true
            currentFormatting.isSubscript = false
            currentPosition += 5
            continue
        }
        
        // Handle superscript end
        if isAtString(position: currentPosition, in: characters, lookingFor: "</sup>")
        {
            addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
            textBuffer = ""
            currentFormatting.isSuperscript = false
            currentPosition += 6
            continue
        }
        
        // Handle span tags
        if isAtString(position: currentPosition, in: characters, lookingFor: "<span")
        {
            if let tagEnd = findTagEnd(startPosition: currentPosition, in: characters)
            {
                let tag = String(characters[currentPosition...tagEnd])
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                
                if let color = extractColorFromStyle(tag: tag, styleAttribute: "style=\"color:")
                {
                    currentFormatting.textColor = color
                }
                else if let highlightColor = extractColorFromStyle(tag: tag, styleAttribute: "style=\"background-color:")
                {
                    currentFormatting.highlightColor = highlightColor
                }
                
                currentPosition = tagEnd + 1
                continue
            }
        }
        
        // Handle span end
        if isAtString(position: currentPosition, in: characters, lookingFor: "</span>")
        {
            addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
            textBuffer = ""
            currentFormatting.textColor = nil
            currentFormatting.highlightColor = nil
            currentPosition += 7
            continue
        }
        
        // Add regular character to buffer
        textBuffer.append(characters[currentPosition])
        currentPosition += 1
    }
    
    // Add any remaining text
    addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
    
    // Set default formatting for quiz text
    var finalResult = result
    for run in finalResult.runs
    {
        let range = run.range
        if run.attributes.font == nil
        {
            finalResult[range].font = .system(size: 20, weight: .semibold)
        }
        if run.attributes.foregroundColor == nil
        {
            finalResult[range].foregroundColor = AppColors.primaryText
        }
    }
    
    return finalResult
}

// Helper function to remove all formatting from text
func quizStripped(_ inputString: String) -> String
{
    var result = inputString
    
    // Replace HTML entities
    result = result.replacingOccurrences(of: "&lt;", with: "<")
    result = result.replacingOccurrences(of: "&gt;", with: ">")
    
    // Remove markdown formatting
    result = result.replacingOccurrences(of: "**", with: "")
    result = result.replacingOccurrences(of: "*", with: "")
    result = result.replacingOccurrences(of: "~~", with: "")
    
    // Remove simple HTML tags
    let simpleTags = ["<u>", "</u>", "</mark>", "</sub>", "</sup>", "</span>"]
    for tag in simpleTags
    {
        result = result.replacingOccurrences(of: tag, with: "")
    }
    
    // Remove opening tags with attributes
    result = removeOpeningTag(from: result, tagName: "mark")
    result = removeOpeningTag(from: result, tagName: "span")
    
    return result
}

// Helper function to remove opening HTML tags with attributes
func removeOpeningTag(from text: String, tagName: String) -> String
{
    var result = text
    let openingTag = "<\(tagName)"
    
    while let tagStart = result.range(of: openingTag)
    {
        if let tagEnd = result[tagStart.lowerBound...].firstIndex(of: ">")
        {
            result.removeSubrange(tagStart.lowerBound...tagEnd)
        }
        else
        {
            break
        }
    }
    
    return result
}


// A simple struct representing a flashcard with a term and definition
struct Flashcard
{
    let term: String
    let definition: String

    // Get the term with formatting applied for display
    var formattedTerm: AttributedString
    {
        return quizParseSavedMarkup(term)
    }
    
    // Get the definition with formatting applied for display
    var formattedDefinition: AttributedString
    {
        return quizParseSavedMarkup(definition)
    }

    // Get the term without any formatting for comparisons
    var plainTerm: String
    {
        let stripped = quizStripped(term)
        return stripped.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    // Get the definition without any formatting for comparisons
    var plainDefinition: String
    {
        let stripped = quizStripped(definition)
        return stripped.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// A simple class to hold information about a game session
class GameSession
{
    let deckName: String
    let cards: [Flashcard]

    init(deckName: String, cards: [Flashcard])
    {
        self.deckName = deckName
        self.cards = cards
    }
}

// A class for quiz sessions that extends GameSession
class QuizSession: GameSession
{
    let totalQuestions: Int
    let setName: String
    let userId: Int?

    init(
        deckName: String,
        setName: String,
        userId: Int?,
        cards: [Flashcard],
        totalQuestions: Int
    )
    {
        self.setName = setName
        self.userId = userId
        self.totalQuestions = totalQuestions
        super.init(deckName: deckName, cards: cards)
    }
}

// A struct to hold quiz summary information
struct QuizSummary
{
    let totalReviewed: Int
    let percentCorrect: Double
    let averageDifficulty: Double
    let sessionsCountQuiz: Int
    let avgTimeTakenQuiz: Double
}

// The main view model that controls the quiz
@MainActor
class QuizViewModel: ObservableObject
{
    // Published properties that the view can observe
    @Published var currentQuestionIndex: Int
    @Published var currentQuestion: Flashcard?
    @Published var answerOptions: [String]
    @Published var selectedAnswerIndex: Int?
    @Published var isAnswerCorrect: Bool?
    @Published var score: Int
    @Published var isQuizFinished: Bool

    @Published var showSummary: Bool = false
    @Published var summaryData: QuizSummary? = nil

    let session: QuizSession

    // Private properties for internal use
    private let scheduler = SM2Scheduler()
    private var database: OpaquePointer?
    private var setId: Int64 = 0
    private var userId: Int? 
    {
        return session.userId
    }

    // Arrays to track quiz progress
    private var questionOrder: [Flashcard]
    private var userSelections: [Int?] = []
    private var answerCorrectness: [Bool?] = []
    private var optionsForEachQuestion: [[String]?] = []
    
    private var sessionStartTime: Date = Date()

    init(session: QuizSession)
    {
        self.session = session
        self.currentQuestionIndex = 0
        self.answerOptions = []
        self.selectedAnswerIndex = nil
        self.isAnswerCorrect = nil
        self.score = 0
        self.isQuizFinished = false
        self.questionOrder = []
        self.currentQuestion = nil
        self.sessionStartTime = Date()
        self.startQuiz()
    }

    private func startQuiz()
    {
        self.setupDatabaseAndSession()
        Task 
        { 
            @MainActor in
            var attempts = 0
            while attempts < 20
            {
                let hasCards = !self.session.cards.isEmpty
                if hasCards
                {
                    break
                }
                attempts += 1
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
            self.prepareQuestions()
            self.loadCurrentQuestion()
        }
    }

    private func setupDatabaseAndSession()
    {
        let setName = self.session.setName
        let userId = self.userId
        
        DispatchQueue.global(qos: .userInitiated).async 
        {
            do 
            { 
                _ = try DatabaseManager.ensureDatabaseExists() 
            } 
            catch 
            { 
                return 
            }
            
            var database: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &database) == SQLITE_OK 
            {
                DispatchQueue.main.async 
                {
                    self.database = database
                }
                _ = sqlite3_exec(database, "PRAGMA foreign_keys = ON;", nil, nil, nil)
                
                // Find the set ID in the database
                if let username = UserSession.currentUsername,
                   let userId = userId
                {
                    let root = DatabaseManager.userFolderURL(username: username)
                    if let setURL = AllDecksActions.findSetFileURL(named: setName, under: root) 
                    {
                        var statement: OpaquePointer?
                        let sql = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
                        
                        if sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK 
                        {
                            sqlite3_bind_int64(statement, 1, sqlite3_int64(userId))
                            sqlite3_bind_text(statement, 2, (setURL.path as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                            
                            if sqlite3_step(statement) == SQLITE_ROW 
                            {
                                let setId = sqlite3_column_int64(statement, 0)
                                DispatchQueue.main.async 
                                { 
                                    self.setId = setId 
                                }
                            }
                            sqlite3_finalize(statement)
                        }
                        
                        if self.setId != 0 
                        {
                            DispatchQueue.main.async 
                            {
                                GameSessionTracker.shared.startSession(userId: userId, setId: Int(self.setId), mode: .quiz)
                            }
                        }
                    }
                }
            }
        }
    }

    private func ensureFlashcardId(for question: Flashcard) -> Int64?
    {
        guard let database = self.database else 
        { 
            return nil 
        }
        guard self.setId != 0 else 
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
            sqlite3_bind_int64(statement, 1, setId)
            sqlite3_bind_text(statement, 2, (term as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            sqlite3_bind_text(statement, 3, (definition as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            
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
                sqlite3_bind_int64(statement, 2, setId)
                sqlite3_bind_text(statement, 3, (term as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                sqlite3_bind_text(statement, 4, (definition as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                
                if sqlite3_step(statement) == SQLITE_DONE 
                {
                    flashcardId = sqlite3_int64(nextId)
                }
                sqlite3_finalize(statement)
            }
        }
        
        return flashcardId == 0 ? nil : flashcardId
    }

    // Prepare the list of questions for the quiz
    func prepareQuestions()
    {
        var availableCards = session.cards
        let desiredQuestionCount = session.totalQuestions
        
        if availableCards.isEmpty 
        {
            self.questionOrder = []
            self.userSelections = []
            self.answerCorrectness = []
            self.optionsForEachQuestion = []
            return
        }
        
        let questionsToUse = min(desiredQuestionCount, availableCards.count)
        
        if availableCards.count > questionsToUse 
        {
            availableCards.shuffle()
            availableCards = Array(availableCards.prefix(questionsToUse))
        }
        
        self.questionOrder = availableCards
        self.userSelections = Array(repeating: nil, count: self.questionOrder.count)
        self.answerCorrectness = Array(repeating: nil, count: self.questionOrder.count)
        self.optionsForEachQuestion = Array(repeating: nil, count: self.questionOrder.count)
    }

    // Load the current question and create answer options
    func loadCurrentQuestion()
    {
        if questionOrder.isEmpty
        {
            return
        }

        guard currentQuestionIndex < questionOrder.count else
        {
            self.finishQuiz()
            return
        }

        let question = questionOrder[currentQuestionIndex]
        self.currentQuestion = question

        // Restore previous selection if going back to a question
        if currentQuestionIndex < userSelections.count 
        {
            self.selectedAnswerIndex = userSelections[currentQuestionIndex]
            self.isAnswerCorrect = answerCorrectness[currentQuestionIndex]
        } 
        else 
        {
            self.selectedAnswerIndex = nil
            self.isAnswerCorrect = nil
        }

        // Use cached options or create new ones
        if currentQuestionIndex < optionsForEachQuestion.count, 
           let cachedOptions = optionsForEachQuestion[currentQuestionIndex] 
        {
            self.answerOptions = cachedOptions
        } 
        else 
        {
            var allCards = session.cards
            let correctAnswer = question.plainDefinition
            
            // Get wrong answers (distractors)
            var wrongAnswers = allCards
                .map { $0.definition }
                .filter { quizStripped($0).trimmingCharacters(in: .whitespacesAndNewlines) != correctAnswer }
            
            wrongAnswers.shuffle()
            
            // Create four options: 3 wrong + 1 correct
            var fourOptions = Array(wrongAnswers.prefix(3))
            fourOptions.append(question.definition)
            fourOptions.shuffle()
            
            self.answerOptions = fourOptions
            
            // Cache the options
            if currentQuestionIndex < self.optionsForEachQuestion.count 
            {
                self.optionsForEachQuestion[currentQuestionIndex] = fourOptions
            }
        }
    }
    
    private func performHaptic(correct: Bool)
    {
        let hapticAction = {
            let performer = NSHapticFeedbackManager.defaultPerformer
            performer.perform(correct ? .generic : .levelChange, performanceTime: .now)
        }
        
        if Thread.isMainThread 
        {
            hapticAction()
        } 
        else 
        {
            DispatchQueue.main.async 
            { 
                hapticAction() 
            }
        }
    }

    // Handle when user selects an answer option
    func selectOption(index: Int)
    {
        guard selectedAnswerIndex == nil else
        {
            return
        }
        
        performHaptic(correct: true)

        self.selectedAnswerIndex = index
        
        if let question = currentQuestion
        {
            let chosenAnswer = answerOptions[index]
            let isCorrect = quizStripped(chosenAnswer).trimmingCharacters(in: .whitespacesAndNewlines) == question.plainDefinition
            
            self.isAnswerCorrect = isCorrect
            
            DispatchQueue.main.async 
            { 
                [weak self] in
                self?.performHaptic(correct: isCorrect)
            }
            
            // Save the selection and correctness
            if currentQuestionIndex < userSelections.count 
            {
                userSelections[currentQuestionIndex] = index
                answerCorrectness[currentQuestionIndex] = isCorrect
            }
            
            // Update score if correct
            if isCorrect
            {
                self.score += 1
            }
        }
    }

    // Move to the next question or finish the quiz
    func goForward()
    {
        guard selectedAnswerIndex != nil else
        {
            return
        }
        
        self.currentQuestionIndex += 1
        
        if currentQuestionIndex >= questionOrder.count 
        {
            self.finishQuiz()
            return
        }
        
        self.loadCurrentQuestion()
    }

    // Move to the previous question
    func goBack()
    {
        guard currentQuestionIndex > 0 else 
        { 
            return 
        }
        
        self.currentQuestionIndex -= 1
        self.loadCurrentQuestion()
    }
    
    private func commitSession()
    {
        guard !self.questionOrder.isEmpty else 
        { 
            return 
        }
        guard let userId = self.userId, self.setId != 0 else 
        { 
            return 
        }
        
        for (questionIndex, question) in self.questionOrder.enumerated() 
        {
            guard questionIndex < self.userSelections.count, 
                  let selectedIndex = self.userSelections[questionIndex] else 
            { 
                continue 
            }
            
            let options = (questionIndex < self.optionsForEachQuestion.count ? self.optionsForEachQuestion[questionIndex] : nil)
            let selectedAnswer = (options?.indices.contains(selectedIndex) == true) ? options![selectedIndex] : nil
            let isCorrect = (selectedAnswer != nil) ? (quizStripped(selectedAnswer!).trimmingCharacters(in: .whitespacesAndNewlines) == question.plainDefinition) : false
            
            let score: Score = isCorrect ? .good : .blackout
            
            if let flashcardId = ensureFlashcardId(for: question) 
            {
                let evaluation = Evaluation(score: score)
                self.scheduler.updateProgress(for: Int(flashcardId), userId: userId, evaluation: evaluation)
            }
        }
    }

    // Mark the quiz as finished and show results
    func finishQuiz()
    {
        self.commitSession()
        
        if let userId = self.userId, self.setId != 0 
        {
            GameSessionTracker.shared.endSession(userId: userId, setId: Int(self.setId), mode: .quiz)
        }
        
        self.showSummary = true
        self.loadAndPresentSummary()
    }
    
    private func loadAndPresentSummary()
    {
        guard let userId = self.userId, self.setId != 0 else 
        {
            self.showBasicSummary()
            return
        }
        
        do 
        { 
            _ = try DatabaseManager.ensureDatabaseExists() 
        } 
        catch 
        {
            self.showBasicSummary()
            return
        }
        
        var database: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &database) == SQLITE_OK else 
        {
            self.showBasicSummary()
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

        var totalAttempts: Int = 0
        var correctAttempts: Int = 0
        var avgDifficulty: Double = 0.0
        var sessionsCountQuiz: Int = 0
        var avgTimeTakenQuiz: Double = 0.0

        var statement: OpaquePointer?
        let sql = "SELECT total_attempts, correct_attempts, avg_difficulty, sessions_count_quiz, avg_time_taken_quiz FROM user_set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        
        if sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK 
        {
            sqlite3_bind_int64(statement, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(statement, 2, sqlite3_int64(self.setId))
            
            if sqlite3_step(statement) == SQLITE_ROW 
            {
                totalAttempts = Int(sqlite3_column_int64(statement, 0))
                correctAttempts = Int(sqlite3_column_int64(statement, 1))
                avgDifficulty = sqlite3_column_double(statement, 2)
                sessionsCountQuiz = Int(sqlite3_column_int64(statement, 3))
                avgTimeTakenQuiz = sqlite3_column_double(statement, 4)
            }
            sqlite3_finalize(statement)
        }

        let percentCorrect = totalAttempts > 0 ? (Double(correctAttempts) / Double(totalAttempts)) : 0.0

        DispatchQueue.main.async 
        {
            self.summaryData = QuizSummary(
                totalReviewed: totalAttempts,
                percentCorrect: percentCorrect,
                averageDifficulty: avgDifficulty,
                sessionsCountQuiz: sessionsCountQuiz,
                avgTimeTakenQuiz: avgTimeTakenQuiz
            )
            self.showSummary = true
        }
    }
    
    private func showBasicSummary()
    {
        DispatchQueue.main.async 
        {
            let totalReviewed = min(self.session.totalQuestions, self.currentQuestionIndex)
            let percentCorrect = self.currentQuestionIndex > 0 ? Double(self.score) / Double(totalReviewed) : 0.0
            
            self.summaryData = QuizSummary(
                totalReviewed: totalReviewed, 
                percentCorrect: percentCorrect, 
                averageDifficulty: 0.0, 
                sessionsCountQuiz: 0, 
                avgTimeTakenQuiz: 0.0
            )
            self.showSummary = true
        }
    }
}

// The main quiz view that displays questions and handles user interaction
struct QuizView: View
{
    let session: QuizSession
    var onBack: (() -> Void)? = nil
    let onDone: () -> Void

    @StateObject private var viewModel: QuizViewModel
    @Environment(\.dismiss) private var dismiss

    init(
        session: QuizSession,
        onBack: (() -> Void)? = nil,
        onDone: @escaping () -> Void
    )
    {
        self.session = session
        self.onBack = onBack
        self.onDone = onDone
        self._viewModel = StateObject(wrappedValue: QuizViewModel(session: session))
    }

    var body: some View
    {
        VStack
        {
            headerView()
            Spacer(minLength: 8)
            questionCardView()
            answerOptionsView()
            Spacer(minLength: 8)
            navigationControlsView()
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .sheet(isPresented: $viewModel.showSummary) 
        {
            summarySheetView()
        }
    }

    @ViewBuilder func summarySheetView() -> some View
    {
        let totalReviewed = viewModel.summaryData?.totalReviewed ?? 0
        let percentCorrect = viewModel.summaryData?.percentCorrect ?? 0
        let averageDifficulty = viewModel.summaryData?.averageDifficulty ?? 0
        let scheduledForTomorrow = 0 // This was hardcoded to 0 in the original
        
        VStack(spacing: 12)
        {
            Text("Review Summary")
                .font(.title2.weight(.semibold))
                .foregroundStyle(AppColors.primaryText)
            
            HStack
            { 
                Text("Total cards reviewed").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(totalReviewed)").foregroundStyle(AppColors.primaryText) 
            }
            
            HStack
            { 
                Text("% correct").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text(String(format: "%.0f%%", percentCorrect * 100)).foregroundStyle(AppColors.primaryText) 
            }
            
            HStack
            {
                Text("Average difficulty").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text(DifficultyLabeler.label(forAverage: averageDifficulty))
                    .foregroundStyle(AppColors.primaryText)
            }
            
            HStack
            { 
                Text("Scheduled for tomorrow").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(scheduledForTomorrow)").foregroundStyle(AppColors.primaryText) 
            }
            
            Button("Done")
            {
                viewModel.showSummary = false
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
                .stroke(AppColors.strongBorderColor, lineWidth: 1)
        )
        .padding()
        .background(
            AppColors.background
                .ignoresSafeArea()
        )
    }

    @ViewBuilder func headerView() -> some View {
        HStack(spacing: 12) {
            Button(action: { if let onBack { onBack() } else { dismiss() } }) {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                Text(session.deckName)
                    .font(.title)
                    .bold()
                    .foregroundStyle(AppColors.primaryText)
                    .accessibilityLabel("Deck: \(session.deckName)")
                Text("Multiple Choice")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            let currentQuestion = min(viewModel.currentQuestionIndex + 1, min(viewModel.session.totalQuestions, viewModel.session.cards.count))
            let totalQuestions = min(viewModel.session.totalQuestions, viewModel.session.cards.count)
            Text("\(currentQuestion) / \(totalQuestions)")
                .monospacedDigit()
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppColors.secondaryText)
                .padding(.vertical, 6)
                .padding(.horizontal, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.clear)
                        .glassEffect(.regular, in: .rect(cornerRadius: 10))
                )
        }
    }

    @ViewBuilder func questionCardView() -> some View 
    {
        if let question = viewModel.currentQuestion 
        {
            ZStack 
            {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
                VStack(spacing: 12) 
                {
                    Spacer(minLength: 0)
                    Text(question.formattedTerm)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .minimumScaleFactor(0.7)
                        .accessibilityLabel("Term: \(question.term)")
                    Spacer(minLength: 0)
                }
                .padding(20)
            }
            .frame(maxWidth: .infinity)
            .frame(maxWidth: 820)
            .frame(minHeight: 240, maxHeight: 320)
            .animation(.default, value: viewModel.currentQuestionIndex)
        } 
        else 
        {
            ProgressView()
                .animation(.default, value: viewModel.currentQuestionIndex)
        }
    }

    @ViewBuilder func answerOptionsView() -> some View 
    {
        let columns = [
            GridItem(.flexible(minimum: 140), spacing: 14),
            GridItem(.flexible(minimum: 140), spacing: 14)
        ]
        
        LazyVGrid(columns: columns, spacing: 14) 
        {
            ForEach(viewModel.answerOptions.indices, id: \.self) 
            { optionIndex in
                let optionText = viewModel.answerOptions[optionIndex]
                
                Button(action: {
                    viewModel.selectOption(index: optionIndex)
                }) 
                {
                    ZStack(alignment: .leading) 
                    {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(optionBackgroundColor(index: optionIndex))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(AppColors.strongBorderColor, lineWidth: 1)
                            )
                        HStack(alignment: .top, spacing: 8) 
                        {
                            Text(quizParseSavedMarkup(optionText))
                                .font(.body.weight(.semibold))
                                .foregroundStyle(AppColors.primaryText)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                    .opacity(optionOpacity(index: optionIndex))
                }
                .buttonStyle(.plain)
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityLabel("Option \(optionIndex + 1): \(optionText)")
                .accessibilityAddTraits(viewModel.selectedAnswerIndex == optionIndex ? .isSelected : [])
                .disabled(viewModel.selectedAnswerIndex != nil)
            }
        }
        .frame(maxWidth: 820)
    }

    func optionBackgroundColor(index: Int) -> Color
    {
        if let selectedIndex = viewModel.selectedAnswerIndex 
        {
            if selectedIndex == index 
            {
                if viewModel.isAnswerCorrect == true 
                {
                    return AppColors.correctAnswerBackground
                } 
                else 
                {
                    return AppColors.incorrectAnswerBackground
                }
            } 
            else 
            {
                if viewModel.isAnswerCorrect == false, 
                   let question = viewModel.currentQuestion 
                {
                    let isCorrectOption = viewModel.answerOptions.indices.contains(index) && 
                                        quizStripped(viewModel.answerOptions[index]).trimmingCharacters(in: .whitespacesAndNewlines) == question.plainDefinition
                    if isCorrectOption 
                    {
                        return AppColors.correctAnswerBackground
                    }
                }
                return AppColors.defaultAnswerBackground
            }
        }
        return AppColors.selectedAnswerBackground
    }
    
    func optionOpacity(index: Int) -> Double
    {
        if let selectedIndex = viewModel.selectedAnswerIndex 
        {
            if selectedIndex == index 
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

    @ViewBuilder func navigationControlsView() -> some View 
    {
        HStack(spacing: 18) 
        {
            // Back button
            Button(action: { viewModel.goBack() }) 
            {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.currentQuestionIndex == 0)
            .opacity(viewModel.currentQuestionIndex == 0 ? 0.5 : 1.0)
            .keyboardShortcut(.leftArrow, modifiers: [])

            // Forward button
            Button(action: { viewModel.goForward() }) 
            {
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.selectedAnswerIndex == nil)
            .opacity(viewModel.selectedAnswerIndex == nil ? 0.5 : 1.0)
            .keyboardShortcut(.rightArrow, modifiers: [])
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 14))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
        .padding(.top, 8)
        .frame(maxWidth: 420)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Navigation controls")
    }
}

#Preview 
{
    let sampleCards: [Flashcard] = [
        Flashcard(term: "Apple", definition: "A fruit that grows on trees"),
        Flashcard(term: "Banana", definition: "A long yellow fruit"),
        Flashcard(term: "Car", definition: "A vehicle with four wheels"),
        Flashcard(term: "Dog", definition: "A domesticated canine"),
        Flashcard(term: "Earth", definition: "The third planet from the sun")
    ]

    let sampleSession = QuizSession(
        deckName: "Sample Deck",
        setName: "Sample Deck",
        userId: nil,
        cards: sampleCards,
        totalQuestions: min(10, sampleCards.count)
    )

    return QuizView(
        session: sampleSession,
        onBack: nil,
        onDone: {}
    )
}

