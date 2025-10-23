//
//  QuizModels.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation

// MARK: - Quiz-specific formatting helpers

/// Parse saved markup for quiz display with quiz-specific defaults
func quizParseSavedMarkup(_ inputString: String) -> AttributedString
{
    return MarkupParser.parseSavedMarkup(
        inputString,
        defaultFontSize: 20,
        defaultFontWeight: .regular,
        defaultTextColor: AppColors.primaryText
    )
}

/// Strip all formatting from text for quiz comparisons
func quizStripped(_ inputString: String) -> String
{
    return MarkupParser.stripMarkup(inputString)
}

// MARK: - Data Structures

// A simple struct representing a flashcard with a term and definition
public struct Flashcard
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

// A struct to hold quiz summary information
struct QuizSummary
{
    let totalReviewed: Int
    let percentCorrect: Double
    let averageDifficulty: Double
    let sessionsCountQuiz: Int
    let avgTimeTakenQuiz: Double
}
