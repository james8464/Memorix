import Foundation
import SwiftUI
import SQLite


@MainActor
class QuizViewModel: ObservableObject //OBJECTIVE GM-2.1
{
    @Published var currentQuestionIndex: Int
    @Published var currentQuestion: Flashcard?
    @Published var answerOptions: [String]
    @Published var selectedAnswerIndex: Int?
    @Published var isAnswerCorrect: Bool?
    @Published var score: Int
    @Published var isQuizFinished: Bool
    @Published var typedAnswer: String = ""
    @Published var isTypedAnswerMode: Bool = false

    @Published var showSummary: Bool = false
    @Published var summaryData: QuizSummary? = nil

    @Published var matchResult: EvaluationResult?
    @Published var userAnswer: String = ""
    @Published var correctAnswer: String = ""

    @Published var aiVerificationResult: AIVerificationResult?
    @Published var isVerifyingWithAI: Bool = false
    @Published var aiDownloadProgress: Double = 0.0
    @Published var isDownloadingAI: Bool = false

    let session: QuizSession

    let scheduler = SM2Scheduler()
    var database: Connection?
    var setId: Int64 = 0
    var userId: Int?
    {
        return session.userId
    }

    // quiz progress arrays
    var questionOrder: [Flashcard]
    var userSelections: [Int?] = []
    var answerCorrectness: [Bool?] = []
    var optionsForEachQuestion: [[String]?] = []
    var typedAnswers: [String] = []
    var almostModalProcessed: Bool = false

    var sessionStartTime: Date = Date()

    // session tracking flags
    var sessionStarted: Bool = false
    var sessionEnded: Bool = false

    // check for any answers
    var hasAnyAnswers: Bool
    {
        return userSelections.contains { $0 != nil } || typedAnswers.contains { !$0.isEmpty }
    }

    // initialisation

    init(session: QuizSession)
    {
        self.session = session
        currentQuestionIndex = 0
        answerOptions = []
        selectedAnswerIndex = nil
        isAnswerCorrect = nil
        score = 0
        isQuizFinished = false
        questionOrder = []
        currentQuestion = nil
        sessionStartTime = Date()
        startQuiz()
    }

}
