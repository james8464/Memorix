import Foundation
import SwiftUI

func quizParseSavedMarkup(_ inputString: String) -> AttributedString //OBJECTIVE GM-2.1
{
    return MarkupParser.parseSavedMarkup(inputString, defaultFontSize: 20, defaultFontWeight: .regular, defaultTextColor: AppColours.primaryText)
}

func quizStripped(_ inputString: String) -> String
{
    return MarkupParser.stripMarkup(inputString)
}


// game session info
class GameSession
{
    let deckName: String
    let cards: [Flashcard]

    // constructor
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


    // constructor
    init(deckName: String, setName: String, userId: Int?, cards: [Flashcard], totalQuestions: Int, allowTypedAnswers: Bool = true, allowMultipleChoice: Bool = true)
    {
        self.setName = setName
        self.userId = userId
        self.totalQuestions = totalQuestions
        self.allowTypedAnswers = allowTypedAnswers
        self.allowMultipleChoice = allowMultipleChoice
        // constructor
        super.init(deckName: deckName, cards: cards)
    }
}

// quiz entry point
func startQuiz(session: QuizSession, onBack: (() -> Void)? = nil, onDone: @escaping () -> Void) -> some SwiftUI.View
{
    QuizView(session: session, onBack: onBack, onDone: onDone)
}


// holds the quiz summary values for the results sheet at the end
struct QuizSummary
{
    let totalReviewed: Int
    let percentCorrect: Double
    let averageDifficulty: Double
    let sessionsCountQuiz: Int
    let avgTimeTakenQuiz: Double
}
