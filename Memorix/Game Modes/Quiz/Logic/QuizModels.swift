import SwiftUI
import Foundation

// handles
func quizParseSavedMarkup(_ inputString: String) -> AttributedString
{
    return MarkupParser.parseSavedMarkup(inputString, defaultFontSize: 20, defaultFontWeight: .regular, defaultTextColor: AppColors.primaryText)
}

// handles
func quizStripped(_ inputString: String) -> String
{
    return MarkupParser.stripMarkup(inputString)
}

public struct Flashcard
{
    let term: String
    let definition: String
    let termMediaPath: String?
    let definitionMediaPath: String?

    // sets up instance
    init(term: String, definition: String, termMediaPath: String? = nil, definitionMediaPath: String? = nil)
    {
        self.term = term
        self.definition = definition
        self.termMediaPath = termMediaPath
        self.definitionMediaPath = definitionMediaPath
    }

    var formattedTerm: AttributedString
    {
        return quizParseSavedMarkup(term)
    }

    // formatted definition for display
    var formattedDefinition: AttributedString
    {
        return quizParseSavedMarkup(definition)
    }

    // plain term for comparisons
    var plainTerm: String
    {
        let _stripped = quizStripped(term)
        return _stripped.trimmingCharacters(in: .whitespacesAndNewlines)
    }


    // plain definition for comparisons
    var plainDefinition: String
    {
        let _stripped = quizStripped(definition)
        return _stripped.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}


// game session info
class GameSession
{
    let deckName: String
    let cards: [Flashcard]

    // sets up instance
    init(deckName: String, cards: [Flashcard])
    {
        self.deckName = deckName
        self.cards = cards
    }
}


// quiz session extends GameSession
class QuizSession: GameSession
{
    let totalQuestions: Int
    let setName: String
    let userId: Int?
    let allowTypedAnswers: Bool
    let allowMultipleChoice: Bool


    // sets up instance
    init(deckName: String, setName: String, userId: Int?, cards: [Flashcard], totalQuestions: Int, allowTypedAnswers: Bool = true, allowMultipleChoice: Bool = true)
    {
        self.setName = setName
        self.userId = userId
        self.totalQuestions = totalQuestions
        self.allowTypedAnswers = allowTypedAnswers
        self.allowMultipleChoice = allowMultipleChoice
        // sets up instance
        super.init(deckName: deckName, cards: cards)
    }
}


// quiz summary values for the results sheet at the end
struct QuizSummary
{
    let totalReviewed: Int
    let percentCorrect: Double
    let averageDifficulty: Double
    let sessionsCountQuiz: Int
    let avgTimeTakenQuiz: Double
}
