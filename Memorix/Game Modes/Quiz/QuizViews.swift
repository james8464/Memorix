//
//  QuizViews.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation

// MARK: - QuizView

struct QuizView: View
{
    let session: QuizSession
    var onBack: (() -> Void)?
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
                .padding(.top, 20)
                .padding(.horizontal, 20)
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
                .padding(.top, 8)
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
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
        let total = viewModel.summaryData?.totalReviewed ?? 0
        let percent = viewModel.summaryData?.percentCorrect ?? 0
        let avg = viewModel.summaryData?.averageDifficulty ?? 0
        let tomorrow = viewModel.summaryData?.sessionsCountQuiz ?? 0
        
        VStack(spacing: 12)
        {
            Text("Review Summary")
                .font(.title2.weight(.semibold))
                .foregroundStyle(AppColors.primaryText)
            
            HStack {
                Text("Total cards reviewed").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(total)").foregroundStyle(AppColors.primaryText)
            }
            HStack {
                Text("% correct").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text(String(format: "%.0f%%", percent * 100)).foregroundStyle(AppColors.primaryText)
            }
            HStack {
                Text("Average difficulty").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text(DifficultyLabeler.label(forAverage: avg)).foregroundStyle(AppColors.primaryText)
            }
            HStack {
                Text("Scheduled for tomorrow").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(tomorrow)").foregroundStyle(AppColors.primaryText)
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
            Button(action: onBackAction) {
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
            progressBarView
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
                    Spacer()
                    Text(question.formattedTerm)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .minimumScaleFactor(0.7)
                        .accessibilityLabel("Term: \(question.term)")
                    Spacer()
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
            .onHover { inside in
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85))
                {
                    hoveringCard = inside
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
            // TEMPORARY: Display correct answer for testing
            if let question = viewModel.currentQuestion
            {
                VStack(alignment: .leading, spacing: 4)
                {
                    Text("Expected Answer (for testing):")
                        .font(.caption)
                        .foregroundStyle(AppColors.secondaryText)
                    Text(question.plainDefinition)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(AppColors.accentColor)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(AppColors.accentColor.opacity(0.1))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(AppColors.accentColor.opacity(0.3), lineWidth: 1)
                        )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            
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
                .disabled(viewModel.isAnswerCorrect != nil) // Disable editing after answer is submitted
                .onSubmit {
                    if viewModel.isAnswerCorrect == nil {
                        viewModel.submitTypedAnswer()
                    } else {
                        viewModel.goForward()
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: viewModel.isAnswerCorrect)
            
            if let isCorrect = viewModel.isAnswerCorrect {
                VStack(spacing: 12) {
                    HStack {
                        Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(isCorrect ? AppColors.successColor : AppColors.errorColor)
                        Text(isCorrect ? "Correct!" : "Incorrect")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(isCorrect ? AppColors.successColor : AppColors.errorColor)
                        Spacer()
                    }
                    
                    // Show "Verify with AI" button only when answer is incorrect
                    if !isCorrect {
                        VStack(spacing: 12) {
                            Button(action: {
                                viewModel.verifyWithAI()
                            }) {
                                HStack {
                                    if viewModel.isVerifyingWithAI {
                                        ProgressView()
                                            .scaleEffect(0.8)
                                            .progressViewStyle(CircularProgressViewStyle(tint: AppColors.accentColor))
                                    } else {
                                        Image(systemName: "sparkles")
                                    }
                                    Text(viewModel.isVerifyingWithAI ? "Verifying..." : "Verify with AI")
                                        .font(.system(size: 14, weight: .medium))
                                }
                                .foregroundStyle(AppColors.accentColor)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Color.clear)
                                        .glassEffect(.regular, in: .rect(cornerRadius: 10))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(AppColors.accentColor.opacity(0.4), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.isVerifyingWithAI)
                            
                            // Show download progress when downloading
                            if viewModel.isDownloadingAI && viewModel.aiDownloadProgress < 1.0 {
                                VStack(spacing: 8) {
                                    HStack {
                                        Text("Downloading AI model...")
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(AppColors.secondaryText)
                                        Spacer()
                                        Text("\(Int(viewModel.aiDownloadProgress * 100))%")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(AppColors.accentColor)
                                    }
                                    
                                    GeometryReader { geometry in
                                        ZStack(alignment: .leading) {
                                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                                .fill(Color.clear)
                                                .glassEffect(.regular, in: .rect(cornerRadius: 4))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                                        .stroke(AppColors.borderColor, lineWidth: 1)
                                                )
                                            
                                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                                .fill(AppColors.accentColor)
                                                .frame(width: geometry.size.width * viewModel.aiDownloadProgress)
                                        }
                                    }
                                    .frame(height: 6)
                                    .animation(.easeInOut(duration: 0.2), value: viewModel.aiDownloadProgress)
                                }
                                .padding(.horizontal, 4)
                                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                            }
                        }
                        
                        // Show AI verification result if available
                        if let aiResult = viewModel.aiVerificationResult {
                            HStack {
                                Image(systemName: aiResult.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                                    .foregroundStyle(aiResult.isCorrect ? AppColors.successColor : AppColors.errorColor)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(aiResult.isCorrect ? "AI Verification: Correct" : "AI Verification: Incorrect")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(aiResult.isCorrect ? AppColors.successColor : AppColors.errorColor)
                                    Text(aiResult.explanation)
                                        .font(.system(size: 12))
                                        .foregroundStyle(AppColors.secondaryText)
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(aiResult.isCorrect ? AppColors.successColor.opacity(0.1) : AppColors.errorColor.opacity(0.1))
                            )
                            .transition(.opacity.combined(with: .scale(scale: 0.9)))
                        }
                    }
                }
                .padding(.horizontal, 4)
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .frame(maxWidth: 820)
    }
    
    @ViewBuilder func multipleChoiceView() -> some View
    {
        let cols = [
            GridItem(.flexible(minimum: 140), spacing: 14),
            GridItem(.flexible(minimum: 140), spacing: 14)
        ]
        
        LazyVGrid(columns: cols, spacing: 14)
        {
            ForEach(viewModel.answerOptions.indices, id: \.self) { idx in
                let text = viewModel.answerOptions[idx]
                
                Button(action: { viewModel.selectOption(index: idx) })
                {
                    ZStack(alignment: .leading)
                    {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(optionBackgroundColor(index: idx))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(AppColors.strongBorderColor, lineWidth: 1)
                            )
                        HStack(alignment: .top, spacing: 8)
                        {
                            Text(quizParseSavedMarkup(text))
                                .font(.body.weight(.semibold))
                                .foregroundStyle(AppColors.primaryText)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                    .opacity(optionOpacity(index: idx))
                }
                .buttonStyle(.plain)
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityLabel("Option \(idx + 1): \(text)")
                .accessibilityAddTraits(viewModel.selectedAnswerIndex == idx ? .isSelected : [])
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
            Button(action: { viewModel.goBack() })
            {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(isBackDisabled)
            .opacity(isBackDisabled ? 0.5 : 1.0)
            .keyboardShortcut(.leftArrow, modifiers: [])

            Button(action: { viewModel.goForward() })
            {
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(isForwardDisabled)
            .opacity(isForwardDisabled ? 0.5 : 1.0)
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
    
    private var progressBarView: some View {
        let prog = totalQuestionsDisplay > 0 ? Double(viewModel.currentQuestionIndex) / Double(totalQuestionsDisplay) : 0.0
        
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
                
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(AppColors.accentColor)
                    .frame(width: geo.size.width * prog)
            }
        }
        .frame(width: 120, height: 8)
        .animation(.spring(response: 0.5, dampingFraction: 0.8, blendDuration: 0.2), value: viewModel.currentQuestionIndex)
    }
    
    private func onBackAction() {
        if let onBack { onBack() } else { dismiss() }
    }
    
    private var currentQuestionDisplay: Int {
        min(viewModel.currentQuestionIndex + 1, min(viewModel.session.totalQuestions, viewModel.session.cards.count))
    }
    
    private var totalQuestionsDisplay: Int {
        min(viewModel.session.totalQuestions, viewModel.session.cards.count)
    }
    
    private var isBackDisabled: Bool { viewModel.currentQuestionIndex == 0 }
    private var isForwardDisabled: Bool {
        if viewModel.isTypedAnswerMode {
            return viewModel.typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isAnswerCorrect == nil
        } else {
            return viewModel.selectedAnswerIndex == nil
        }
    }
    
    private func optionBackgroundColor(index: Int) -> Color
    {
        guard let selected = viewModel.selectedAnswerIndex else {
            return AppColors.selectedAnswerBackground
        }
        
        if selected == index {
            return (viewModel.isAnswerCorrect == true) ? AppColors.correctAnswerBackground : AppColors.incorrectAnswerBackground
        }
        
        if viewModel.isAnswerCorrect == false, let question = viewModel.currentQuestion {
            let isCorrect = viewModel.answerOptions.indices.contains(index) && quizStripped(viewModel.answerOptions[index]).trimmingCharacters(in: .whitespacesAndNewlines) == question.plainDefinition
            if isCorrect { return AppColors.correctAnswerBackground }
        }
        
        return AppColors.defaultAnswerBackground
    }
    
    private func optionOpacity(index: Int) -> Double
    {
        guard let selected = viewModel.selectedAnswerIndex else { return 1.0 }
        return selected == index ? 1.0 : 0.55
    }
    
    private var typedAnswerBackgroundColor: Color {
        switch viewModel.isAnswerCorrect {
        case .some(true): return AppColors.successBackground
        case .some(false): return AppColors.errorBackground
        case .none: return Color.clear
        }
    }
    
    private var typedAnswerBorderColor: Color {
        switch viewModel.isAnswerCorrect {
        case .some(true): return AppColors.successColor
        case .some(false): return AppColors.errorColor
        case .none: return AppColors.strongBorderColor
        }
    }
    
    // MARK: - Almost Correct Modal
    
    @ViewBuilder var almostModalView: some View
    {
        ZStack
        {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture { /* Prevent dismissal by tapping outside */ }
            
            VStack(spacing: 0)
            {
                VStack(spacing: 16)
                {
                    VStack(spacing: 8)
                    {
                        Image(systemName: "questionmark.circle")
                            .font(.system(size: 36, weight: .medium))
                            .foregroundStyle(Color.orange)
                        Text("Almost Correct")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(AppColors.primaryText)
                    }
                    
                    VStack(spacing: 12)
                    {
                        Text("Your answer is close to the expected answer.")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppColors.tertiaryText)
                            .multilineTextAlignment(.center)
                        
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
                        
                        if let result = viewModel.matchResult
                        {
                            let pct = Int(result.score * 100)
                            let threshold = (result.score >= 0.72) ? "Correct" : (result.score >= 0.62 ? "Almost" : "Incorrect")
                            Text("Similarity: \(pct)% (\(threshold))")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(AppColors.tertiaryText)
                        }
                    }
                }
                .padding(.top, 24)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
                
                VStack(spacing: 12)
                {
                    Button(action: { viewModel.acceptAlmostAnswer() })
                    {
                        HStack(spacing: 8)
                        {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 16, weight: .semibold))
                            Text("Accept as Correct")
                                .font(.body.weight(.semibold))
                        }
                        .foregroundStyle(AppColors.successColor)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.clear)
                                .glassEffect(.regular, in: .rect(cornerRadius: 14))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(AppColors.successColor.opacity(0.4), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    
                    Button(action: { viewModel.rejectAlmostAnswer() })
                    {
                        HStack(spacing: 8)
                        {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 16, weight: .semibold))
                            Text("This is Wrong")
                                .font(.body.weight(.semibold))
                        }
                        .foregroundStyle(AppColors.errorColor)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.clear)
                                .glassEffect(.regular, in: .rect(cornerRadius: 14))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(AppColors.errorColor.opacity(0.4), lineWidth: 1)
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

