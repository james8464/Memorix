// humanised

import SwiftUI
import Foundation

func quizParseSavedMarkup(_ inputString: String) -> AttributedString
{
    return MarkupParser.parseSavedMarkup(
        inputString,
        defaultFontSize: 20,
        defaultFontWeight: .regular,
        defaultTextColor: AppColors.primaryText
    )
}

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
    
    // get the definition with formatting applied for display
    var formattedDefinition: AttributedString
    {
        return quizParseSavedMarkup(definition)
    }

    // get the term without any formatting for comparisons
    var plainTerm: String
    {
        let _stripped = quizStripped(term)
        return _stripped.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    // get the definition without any formatting for comparisons
    var plainDefinition: String
    {
        let _stripped = quizStripped(definition)
        return _stripped.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// simple class to hold information about a game session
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

// class for quiz sessions that extends GameSession
class QuizSession: GameSession
{
    let totalQuestions: Int
    let setName: String
    let userId: Int?
    let allowTypedAnswers: Bool
    let allowMultipleChoice: Bool

    init(
        deckName: String,
        setName: String,
        userId: Int?,
        cards: [Flashcard],
        totalQuestions: Int,
        allowTypedAnswers: Bool = true,
        allowMultipleChoice: Bool = true
    )
    {
        self.setName = setName
        self.userId = userId
        self.totalQuestions = totalQuestions
        self.allowTypedAnswers = allowTypedAnswers
        self.allowMultipleChoice = allowMultipleChoice
        super.init(deckName: deckName, cards: cards)
    }
}

// struct to hold quiz summary information
struct QuizSummary
{
    let totalReviewed: Int
    let percentCorrect: Double
    let averageDifficulty: Double
    let sessionsCountQuiz: Int
    let avgTimeTakenQuiz: Double
}
