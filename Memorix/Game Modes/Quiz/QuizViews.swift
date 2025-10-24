//
//  QuizViews.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation

// MARK: - QuizView

// The main quiz view that displays questions and handles user interaction
struct QuizView: View
{
    let session: QuizSession
    var onBack: (() -> Void)? = nil
    let onDone: () -> Void

    @StateObject private var viewModel: QuizViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var hoveringCard: Bool = false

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
        VStack(spacing: 0)
        {
            headerView()
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 8)
            
            Spacer()
            
            VStack(spacing: 32)
            {
                questionCardView()
                answerOptionsView()
            }
            .padding(.horizontal, 20)
            
            Spacer()
            
            navigationControlsView()
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
        .sheet(isPresented: $viewModel.showSummary) 
        {
            summarySheetView()
                .presentationBackground(.clear)
        }
        .overlay(
            Group {
                if viewModel.isAnswerCorrect == nil && viewModel.matchResult?.decision == .almost {
                    almostModalView
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
        )
    }

    // MARK: - Summary Sheet
    
    @ViewBuilder func summarySheetView() -> some View
    {
        let totalReviewed = viewModel.summaryData?.totalReviewed ?? 0
        let percentCorrect = viewModel.summaryData?.percentCorrect ?? 0
        let averageDifficulty = viewModel.summaryData?.averageDifficulty ?? 0
        let scheduledForTomorrow = viewModel.summaryData?.sessionsCountQuiz ?? 0
        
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
                onDone()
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
    }

    // MARK: - Header View
    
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
                Text(viewModel.isTypedAnswerMode ? "Typed Answer" : "Multiple Choice")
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

    // MARK: - Question Card
    
    @ViewBuilder func questionCardView() -> some View 
    {
        if let question = viewModel.currentQuestion 
        {
            ZStack 
            {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(
                        .regular.interactive(),
                        in: .rect(cornerRadius: 22)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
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
                .padding(.vertical, 40)
                .padding(.horizontal, 20)
            }
            .frame(maxWidth: 820)
            .frame(height: 420)
            .shadow(
                color: AppColors.textShadowColor,
                radius: 20,
                x: 0,
                y: 12
            )
            .scaleEffect(hoveringCard ? 1.02 : 1.0)
            .onHover
            { _inside in
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85))
                {
                    hoveringCard = _inside
                }
            }
            .animation(.default, value: viewModel.currentQuestionIndex)
        } 
        else 
        {
            ProgressView()
                .animation(.default, value: viewModel.currentQuestionIndex)
        }
    }

    // MARK: - Answer Options
    
    @ViewBuilder func answerOptionsView() -> some View 
    {
        if viewModel.isTypedAnswerMode {
            typedAnswerView()
        } else {
            multipleChoiceView()
        }
    }
    
    @ViewBuilder func typedAnswerView() -> some View 
    {
        VStack(spacing: 16) 
        {
            TextField("Type your answer here...", text: $viewModel.typedAnswer)
                .textFieldStyle(.plain)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(AppColors.primaryText)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(typedAnswerBackgroundColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(typedAnswerBorderColor, lineWidth: 1)
                )
                .onSubmit {
                    if viewModel.isAnswerCorrect == nil {
                        viewModel.submitTypedAnswer()
                    } else {
                        // Answer already submitted, move to next question
                        viewModel.goForward()
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: viewModel.isAnswerCorrect)
            
            if viewModel.isAnswerCorrect != nil {
                HStack {
                    Image(systemName: viewModel.isAnswerCorrect == true ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(viewModel.isAnswerCorrect == true ? AppColors.successColor : AppColors.errorColor)
                    Text(viewModel.isAnswerCorrect == true ? "Correct!" : "Incorrect")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(viewModel.isAnswerCorrect == true ? AppColors.successColor : AppColors.errorColor)
                    Spacer()
                }
                .padding(.horizontal, 4)
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .frame(maxWidth: 820)
    }
    
    @ViewBuilder func multipleChoiceView() -> some View 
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

    // MARK: - Navigation Controls
    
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
            .disabled(viewModel.isTypedAnswerMode ? (viewModel.typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isAnswerCorrect == nil) : viewModel.selectedAnswerIndex == nil)
            .opacity((viewModel.isTypedAnswerMode ? (viewModel.typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isAnswerCorrect == nil) : viewModel.selectedAnswerIndex == nil) ? 0.5 : 1.0)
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
    
    // MARK: - Helper Methods
    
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
    
    // MARK: - Typed Answer Color Properties
    
    private var typedAnswerBackgroundColor: Color {
        if let isCorrect = viewModel.isAnswerCorrect {
            return isCorrect ? AppColors.successBackground : AppColors.errorBackground
        }
        return Color.clear
    }
    
    private var typedAnswerBorderColor: Color {
        if let isCorrect = viewModel.isAnswerCorrect {
            return isCorrect ? AppColors.successColor : AppColors.errorColor
        }
        return AppColors.strongBorderColor
    }
    
    // MARK: - Almost Correct Modal
    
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

// MARK: - Preview

#Preview
{
    let sampleCards = [
        Flashcard(term: "Sample Term 1", definition: "Sample Definition 1"),
        Flashcard(term: "Sample Term 2", definition: "Sample Definition 2"),
        Flashcard(term: "Sample Term 3", definition: "Sample Definition 3")
    ]
    
    let session = QuizSession(
        deckName: "Sample Deck",
        setName: "Sample Set",
        userId: 1,
        cards: sampleCards,
        totalQuestions: 3,
        allowTypedAnswers: true,
        allowMultipleChoice: true
    )
    
    return QuizView(session: session, onDone: {})
        .frame(width: 800, height: 600)
}
