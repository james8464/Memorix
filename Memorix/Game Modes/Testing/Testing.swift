import SwiftUI
import Foundation
import SQLite3

// MARK: - Testing Game Mode

/// A simple struct representing a flashcard with a term and definition for testing
public struct TestingFlashcard
{
    let term: String
    let definition: String
    let flashcardId: Int?

    // Get the term with formatting applied for display
    var formattedTerm: AttributedString
    {
        return MarkupParser.parseSavedMarkup(
            term,
            defaultFontSize: 24,
            defaultFontWeight: .bold,
            defaultTextColor: AppColors.primaryText
        )
    }
    
    // Get the definition with formatting applied for display
    var formattedDefinition: AttributedString
    {
        return MarkupParser.parseSavedMarkup(
            definition,
            defaultFontSize: 18,
            defaultFontWeight: .regular,
            defaultTextColor: AppColors.primaryText
        )
    }

    // Get the term without any formatting for comparisons
    var plainTerm: String
    {
        let stripped = MarkupParser.stripMarkup(term)
        return stripped.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    // Get the definition without any formatting for comparisons
    var plainDefinition: String
    {
        let stripped = MarkupParser.stripMarkup(definition)
        return stripped.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// A class to hold information about a testing session
class TestingSession
{
    let deckName: String
    let cards: [TestingFlashcard]
    let setName: String
    let userId: Int?

    init(
        deckName: String,
        setName: String,
        userId: Int?,
        cards: [TestingFlashcard]
    )
    {
        self.deckName = deckName
        self.setName = setName
        self.userId = userId
        self.cards = cards
    }
}

// The main view model that controls the testing mode
@MainActor
class TestingViewModel: ObservableObject
{
    // Published properties that the view can observe
    @Published var currentQuestionIndex: Int = 0
    @Published var currentQuestion: TestingFlashcard?
    @Published var userAnswer: String = ""
    @Published var isAnswerCorrect: Bool?
    @Published var isAnswerAlmost: Bool = false
    @Published var showResult: Bool = false
    @Published var resultMessage: String = ""
    @Published var correctAnswer: String = ""
    @Published var isTestingFinished: Bool = false
    @Published var showAlmostModal: Bool = false
    @Published var matchResult: EvaluationResult?
    @Published var showDebugScores: Bool = false

    let session: TestingSession

    // Private properties for internal use
    private var questionOrder: [TestingFlashcard] = []
    private var almostModalProcessed: Bool = false

    init(session: TestingSession)
    {
        self.session = session
        #if DEBUG
        self.showDebugScores = true
        #else
        self.showDebugScores = false
        #endif
        self.startTesting()
    }

    private func startTesting()
    {
        self.questionOrder = session.cards
        self.loadCurrentQuestion()
    }

    // Load the current question
    func loadCurrentQuestion()
    {
        if questionOrder.isEmpty
        {
            self.isTestingFinished = true
            return
        }

        guard currentQuestionIndex < questionOrder.count else
        {
            self.isTestingFinished = true
            return
        }

        let question = questionOrder[currentQuestionIndex]
        self.currentQuestion = question
        self.correctAnswer = question.plainDefinition
        self.userAnswer = ""
        self.isAnswerCorrect = nil
        self.isAnswerAlmost = false
        self.showResult = false
        self.resultMessage = ""
        self.showAlmostModal = false
        self.almostModalProcessed = false
        self.matchResult = nil
    }

    // Check the user's answer using Smart Answer Matcher
    func checkAnswer()
    {
        guard let question = currentQuestion else { return }
        
        let userAnswerTrimmed = userAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        let correctAnswerTrimmed = question.plainDefinition.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Use only the canonical answer for evaluation
        let canonicals = [correctAnswerTrimmed]
        
        // Evaluate using AnswerEvaluator
        let result = AnswerEvaluator.evaluate(
            userAnswer: userAnswerTrimmed,
            canonicalAnswers: canonicals,
            config: EvaluationConfig()
        )
        self.matchResult = result
        
        #if DEBUG
        print("[TestingMatcher] decision=\(result.decision.rawValue) score=\(String(format: "%.3f", result.score)) reasons=\(result.reasons.joined(separator: ", "))")
        #endif
        
        // Handle decision
        switch result.decision {
        case .correct:
            self.isAnswerCorrect = true
            self.isAnswerAlmost = false
            self.showResult = true
            self.resultMessage = "Correct! ✅"
            Sound.correctAnswerQuiz()
            
            // Automatically advance to next question after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                self.nextQuestion()
            }
            
        case .almost:
            // Show blocking modal for user to Accept/Reject
            self.isAnswerCorrect = nil
            self.isAnswerAlmost = true
            self.almostModalProcessed = false
            self.showAlmostModal = true
            
        case .incorrect:
            self.isAnswerCorrect = false
            self.isAnswerAlmost = false
            self.showResult = true
            self.resultMessage = "Incorrect ❌"
            Sound.wrongAnswerQuiz()
            
            // Automatically advance to next question after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                self.nextQuestion()
            }
        }
    }
    
    // Handle user accepting "Almost" answer
    func acceptAlmostAnswer()
    {
        guard almostModalProcessed == false else { return }
        
        
        // Treat as correct
        self.isAnswerCorrect = true
        self.isAnswerAlmost = true
        self.almostModalProcessed = true
        self.showAlmostModal = false
        self.showResult = true
        self.resultMessage = "Close enough! ✅"
        Sound.correctAnswerQuiz()
        
        // Automatically advance to next question after a short delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            self.nextQuestion()
        }
    }
    
    // Handle user rejecting "Almost" answer
    func rejectAlmostAnswer()
    {
        guard almostModalProcessed == false else { return }
        
        // Treat as incorrect
        self.isAnswerCorrect = false
        self.isAnswerAlmost = false
        self.almostModalProcessed = true
        self.showAlmostModal = false
        self.showResult = true
        self.resultMessage = "Incorrect ❌"
        Sound.wrongAnswerQuiz()
        
        // Automatically advance to next question after a short delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            self.nextQuestion()
        }
    }

    // Move to the next question
    func nextQuestion()
    {
        guard showResult else { return }
        
        self.currentQuestionIndex += 1
        
        if currentQuestionIndex >= questionOrder.count
        {
            self.isTestingFinished = true
            return
        }
        
        self.loadCurrentQuestion()
    }

    // Move to the previous question
    func previousQuestion()
    {
        guard currentQuestionIndex > 0 else { return }
        
        self.currentQuestionIndex -= 1
        self.loadCurrentQuestion()
    }
}

// The main testing view that displays questions and handles user interaction
struct TestingView: View
{
    let session: TestingSession
    var onBack: (() -> Void)? = nil
    let onDone: () -> Void

    @StateObject private var viewModel: TestingViewModel
    @Environment(\.dismiss) private var dismiss

    init(
        session: TestingSession,
        onBack: (() -> Void)? = nil,
        onDone: @escaping () -> Void
    )
    {
        self.session = session
        self.onBack = onBack
        self.onDone = onDone
        self._viewModel = StateObject(wrappedValue: TestingViewModel(session: session))
    }

    var body: some View
    {
        VStack(spacing: 0)
        {
            headerView()
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 8)
            
            if viewModel.isTestingFinished
            {
                finishedView()
                    .padding(.horizontal, 20)
            }
            else
            {
                ScrollView
                {
                    VStack(spacing: 20)
                    {
                        questionCardView()
                        answerInputView()
                        if viewModel.showResult
                        {
                            resultView()
                        }
                    }
                    .padding(.horizontal, 20)
                }
                
                navigationControlsView()
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                    .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity)
        .overlay(
            Group {
                if viewModel.showAlmostModal {
                    almostModalView
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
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
                Text("Testing Mode")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if !viewModel.isTestingFinished
            {
                Text("\(viewModel.currentQuestionIndex + 1) / \(session.cards.count)")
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
            .frame(minHeight: 200, maxHeight: 300)
            .animation(.default, value: viewModel.currentQuestionIndex)
        } 
        else 
        {
            ProgressView()
                .animation(.default, value: viewModel.currentQuestionIndex)
        }
    }

    @ViewBuilder func answerInputView() -> some View 
    {
        VStack(alignment: .leading, spacing: 12)
        {
            Text("Enter your answer:")
                .font(.headline)
                .foregroundStyle(AppColors.primaryText)
            
            TextField("Type your answer here...", text: $viewModel.userAnswer, axis: .vertical)
                .textFieldStyle(.plain)
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.clear)
                        .glassEffect(.regular, in: .rect(cornerRadius: 16))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .lineLimit(3...6)
                .disabled(viewModel.showResult)
            
            // Always show the correct answer
            VStack(alignment: .leading, spacing: 8)
            {
                Text("Correct answer:")
                    .font(.headline)
                    .foregroundStyle(AppColors.primaryText)
                
                Text(viewModel.correctAnswer)
                    .font(.body)
                    .foregroundStyle(AppColors.secondaryText)
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.clear)
                            .glassEffect(.regular, in: .rect(cornerRadius: 12))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
            }
        }
        .frame(maxWidth: 820)
    }

    @ViewBuilder func resultView() -> some View 
    {
        VStack(spacing: 16)
        {
            Text(viewModel.resultMessage)
                .font(.title2.weight(.semibold))
                .foregroundStyle(viewModel.isAnswerCorrect == true ? AppColors.correctAnswerBackground : AppColors.incorrectAnswerBackground)
        }
        .frame(maxWidth: 820)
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

    @ViewBuilder func finishedView() -> some View 
    {
        VStack(spacing: 20)
        {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 60))
                .foregroundStyle(AppColors.correctAnswerBackground)
            
            Text("Testing Complete!")
                .font(.title.weight(.bold))
                .foregroundStyle(AppColors.primaryText)
            
            Text("You've completed all questions in testing mode.")
                .font(.body)
                .foregroundStyle(AppColors.secondaryText)
                .multilineTextAlignment(.center)
            
            Button("Done")
            {
                onDone()
            }
            .buttonStyle(.plain)
            .padding(.vertical, 12)
            .padding(.horizontal, 24)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 16))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
        }
        .frame(maxWidth: .infinity)
        .padding(40)
    }

    @ViewBuilder func navigationControlsView() -> some View 
    {
        HStack(spacing: 18) 
        {
            // Back button
            Button(action: { viewModel.previousQuestion() }) 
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

            // Check button (only show when not showing result)
            if !viewModel.showResult
            {
                Button(action: { viewModel.checkAnswer() }) 
                {
                    Image(systemName: "checkmark")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(AppColors.primaryText)
                        .frame(width: 44, height: 38)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.userAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(viewModel.userAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1.0)
                .keyboardShortcut(.return, modifiers: [])
            }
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
    
    // MARK: - Almost Modal View
    
    /// Blocking modal for "Almost" decision (user must Accept or Reject)
    @ViewBuilder var almostModalView: some View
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
                            .foregroundStyle(AppColors.primaryText)
                    }
                    
                    // Explanation
                    VStack(spacing: 12)
                    {
                        Text("Your answer is close to the expected answer.")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppColors.tertiaryText)
                            .multilineTextAlignment(.center)
                        
                        // Show user answer
                        VStack(spacing: 8)
                        {
                            Text("Your answer:")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppColors.tertiaryText)
                            Text(viewModel.userAnswer)
                                .font(.body.weight(.medium))
                                .foregroundStyle(AppColors.primaryText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(Color.orange.opacity(0.15))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(Color.orange.opacity(0.3), lineWidth: 1)
                                )
                        }
                        
                        // Show expected answer
                        VStack(spacing: 8)
                        {
                            Text("Expected answer:")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppColors.tertiaryText)
                            Text(viewModel.correctAnswer)
                                .font(.body.weight(.medium))
                                .foregroundStyle(AppColors.primaryText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(AppColors.successBackground)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(AppColors.successColor.opacity(0.3), lineWidth: 1)
                                )
                        }
                        
                        // Show similarity score
                        if let result = viewModel.matchResult
                        {
                            VStack(spacing: 8) {
                                // User-friendly similarity display
                                let similarityPercent = Int(result.score * 100)
                                let thresholdCrossed = result.score >= 0.72 ? "Correct" : result.score >= 0.62 ? "Almost" : "Incorrect"
                                Text("Similarity: \(similarityPercent)% (\(thresholdCrossed))")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(AppColors.tertiaryText)
                                
                                // Debug scores section
                                if viewModel.showDebugScores {
                                    DisclosureGroup("Debug Scores", isExpanded: .constant(true)) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            ForEach(result.reasons, id: \.self) { reason in
                                                Text(reason)
                                                    .font(.system(.caption, design: .monospaced))
                                                    .foregroundStyle(AppColors.tertiaryText)
                                            }
                                        }
                                        .padding(.top, 8)
                                    }
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(AppColors.tertiaryText)
                                }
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
                    Button(action: { viewModel.acceptAlmostAnswer() })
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
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(AppColors.successColor)
                        )
                    }
                    .buttonStyle(.plain)
                    
                    // Reject button
                    Button(action: { viewModel.rejectAlmostAnswer() })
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
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(AppColors.errorColor)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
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
            .frame(maxWidth: 440)
            .shadow(color: AppColors.shadowColor, radius: 20, x: 0, y: 10)
        }
    }
}

