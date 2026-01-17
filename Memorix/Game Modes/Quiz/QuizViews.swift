// humanised

import SwiftUI
import Foundation

struct QuizView: SwiftUI.View
{
    let session: QuizSession
    var onBack: (() -> Void)?
    let onDone: () -> Void

    @StateObject private var viewModel: QuizViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var hoveringCard: Bool = false
    @State private var showQuitConfirmation: Bool = false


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

    var body: some SwiftUI.View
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
        .overlay
        {
            if showQuitConfirmation
            {
                quitConfirmationPopup
            }
        }
    }
    
    // MARK: - Quit Confirmation Popup
    @ViewBuilder
    private var quitConfirmationPopup: some SwiftUI.View
    {
        ZStack
        {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture { showQuitConfirmation = false }
            
            VStack(spacing: 16)
            {
                Text("Leave Quiz?")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)
                
                Text("You'll lose all progress in this session.")
                    .font(.body)
                    .foregroundStyle(AppColors.secondaryText)
                    .multilineTextAlignment(.center)
                
                HStack(spacing: 12)
                {
                    Button(action: { showQuitConfirmation = false })
                    {
                        Text("Cancel")
                            .font(.body.weight(.medium))
                            .foregroundStyle(AppColors.primaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 10), isUniform: true)
                            .fill(AppColors.buttonBackground)
                    )
                    
                    Button(action: {
                        showQuitConfirmation = false
                        if let onBack { onBack() } else { dismiss() }
                    })
                    {
                        Text("Leave")
                            .font(.body.weight(.medium))
                            .foregroundStyle(AppColors.primaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 10), isUniform: true)
                            .fill(AppColors.errorBackground)
                    )
                }
            }
            .padding(20)
            .frame(width: 320)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                    .fill(AppColors.popupBackground)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
        }
    }

    // MARK: - Summary Sheet
    
    @ViewBuilder func summarySheetView() -> some SwiftUI.View
    {
        let _total = viewModel.summaryData?.totalReviewed ?? 0
        let _percent = viewModel.summaryData?.percentCorrect ?? 0
        let _avg = viewModel.summaryData?.averageDifficulty ?? 0
        let _tomorrow = viewModel.summaryData?.sessionsCountQuiz ?? 0
        
        VStack(spacing: 12)
        {
            Text("Review Summary")
                .font(.title2.weight(.semibold))
                .foregroundStyle(AppColors.primaryText)
            
            HStack
            {
                Text("Total cards reviewed").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(_total)").foregroundStyle(AppColors.primaryText)
            }
            HStack
            {
                Text("% correct").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text(String(format: "%.0f%%", _percent * 100)).foregroundStyle(AppColors.primaryText)
            }
            HStack
            {
                Text("Average difficulty").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text(DifficultyLabeler.label(forAverage: _avg)).foregroundStyle(AppColors.primaryText)
            }
            HStack
            {
                Text("Scheduled for tomorrow").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(_tomorrow)").foregroundStyle(AppColors.primaryText)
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
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
        )
    }

    // MARK: - Header View
    
    @ViewBuilder func headerView() -> some SwiftUI.View
    {
        HStack(spacing: 12)
        {
            Button(action: onBackAction)
            {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4)
            {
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
    
    @ViewBuilder func questionCardView() -> some SwiftUI.View
    {
        if let question = viewModel.currentQuestion
        {
            ZStack
            {
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
                VStack(spacing: 12)
                {
                    Spacer()
                    
                    // Display media if available
                    if let termMediaPath = question.termMediaPath, !termMediaPath.isEmpty
                    {
                        let _ = print("[Quiz] Rendering MediaDisplayView for question, path: \(termMediaPath)")
                        MediaDisplayView(mediaPath: termMediaPath, context: .term)
                            .padding(.horizontal, 20)
                    }
                    else
                    {
                        let _ = print("[Quiz] No media to display for question. termMediaPath: \(question.termMediaPath ?? "nil")")
                    }
                    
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
                withAnimation(.easeInOut(duration: 0.2))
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
    
    @ViewBuilder func answerOptionsView() -> some SwiftUI.View
    {
        if viewModel.isTypedAnswerMode {
            typedAnswerView()
        } else {
            multipleChoiceView()
        }
    }
    
    @ViewBuilder func typedAnswerView() -> some SwiftUI.View
    {
        VStack(spacing: 16)
        {
            // temporary: show correct answer for testing
            if let _question = viewModel.currentQuestion
            {
                VStack(alignment: .leading, spacing: 4)
                {
                    Text("Expected Answer (for testing):")
                        .font(.caption)
                        .foregroundStyle(AppColors.secondaryText)
                    Text(_question.plainDefinition)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(AppColors.accentColor)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                .fill(AppColors.accentColor.opacity(0.1))
                        )
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                                .stroke(AppColors.accentColor.opacity(0.3), lineWidth: 1)
                        )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            
            TextField("Type the definition", text: $viewModel.typedAnswer)
                .textFieldStyle(.plain)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(AppColors.primaryText)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                        .fill(typedAnswerBackgroundColor)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                        .stroke(typedAnswerBorderColor, lineWidth: 1)
                )
                .disabled(viewModel.isAnswerCorrect != nil) // disable editing after answer is submitted
                .onSubmit
                {
                    if viewModel.isAnswerCorrect == nil
                    {
                        viewModel.submitTypedAnswer()
                    }
                    else
                    {
                        viewModel.goForward()
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: viewModel.isAnswerCorrect)
            
            if let _isCorrect = viewModel.isAnswerCorrect
            {
                VStack(spacing: 12)
                {
                    HStack
                    {
                        Image(systemName: _isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(_isCorrect ? AppColors.successColor : AppColors.errorColor)
                        Text(_isCorrect ? "Correct!" : "Incorrect")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(_isCorrect ? AppColors.successColor : AppColors.errorColor)
                        Spacer()
                    }
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.8).combined(with: .opacity),
                        removal: .opacity
                    ))
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: viewModel.isAnswerCorrect)
                    
                    // show "Verify with AI" button only when answer is incorrect
                    if !_isCorrect
                    {
                        VStack(spacing: 12)
                        {
                            Button(action:
                            {
                                viewModel.verifyWithAI()
                            })
                            {
                                HStack
                                {
                                    if viewModel.isVerifyingWithAI
                                    {
                                        ProgressView()
                                            .scaleEffect(0.8)
                                            .progressViewStyle(CircularProgressViewStyle(tint: AppColors.accentColor))
                                    }
                                    else
                                    {
                                        Image(systemName: "sparkles")
                                    }
                                    Text(viewModel.isVerifyingWithAI ? "Verifying..." : "Verify with AI")
                                        .font(.system(size: 14, weight: .medium))
                                }
                                .foregroundStyle(AppColors.accentColor)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .fill(Color.clear)
                                        .glassEffect(.regular, in: .rect(cornerRadius: 10))
                                )
                                .overlay(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .stroke(AppColors.accentColor.opacity(0.4), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.isVerifyingWithAI)
                            
                            // show download progress only when actually downloading
                            if viewModel.isDownloadingAI && viewModel.aiDownloadProgress < 1.0
                            {
                                VStack(spacing: 12)
                                {
                                    ProgressView(value: viewModel.aiDownloadProgress)
                                        .progressViewStyle(.linear)
                                        .tint(AppColors.accentColor)
                                    
                                    HStack
                                    {
                                        Text("Downloading AI model")
                                            .font(.subheadline)
                                            .foregroundStyle(AppColors.secondaryText)
                                        Spacer()
                                        Text("\(Int(viewModel.aiDownloadProgress * 100))%")
                                            .font(.subheadline.monospacedDigit())
                                            .foregroundStyle(AppColors.textOpacity80)
                                    }
                                }
                                .padding(.horizontal, 4)
                                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                            }
                        }
                        
                        // show AI verification result if available
                        if let _aiResult = viewModel.aiVerificationResult
                        {
                            HStack
                            {
                                Image(systemName: _aiResult.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                                    .foregroundStyle(_aiResult.isCorrect ? AppColors.successColor : AppColors.errorColor)
                                VStack(alignment: .leading, spacing: 4)
                                {
                                    Text(_aiResult.isCorrect ? "AI Verification: Correct" : "AI Verification: Incorrect")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(_aiResult.isCorrect ? AppColors.successColor : AppColors.errorColor)
                                    Text(_aiResult.explanation)
                                        .font(.system(size: 12))
                                        .foregroundStyle(AppColors.secondaryText)
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                    .fill(_aiResult.isCorrect ? AppColors.successColor.opacity(0.1) : AppColors.errorColor.opacity(0.1))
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
        let _cols =
            [
                GridItem(.flexible(minimum: 140), spacing: 14),
                GridItem(.flexible(minimum: 140), spacing: 14)
            ]
        
        LazyVGrid(columns: _cols, spacing: 14)
        {
            ForEach(viewModel.answerOptions.indices, id: \.self)
            {
                _idx in
                let _text = viewModel.answerOptions[_idx]
                
                Button(action:
                {
                    viewModel.selectOption(index: _idx)
                })
                {
                    ZStack(alignment: .leading)
                    {
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .fill(optionBackgroundColor(index: _idx))
                            .overlay(
                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                    .stroke(AppColors.strongBorderColor, lineWidth: 1)
                            )
                        HStack(alignment: .top, spacing: 8)
                        {
                            Text(quizParseSavedMarkup(_text))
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
                    .opacity(optionOpacity(index: _idx))
                }
                .buttonStyle(.plain)
                .contentShape(ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true))
                .accessibilityLabel("Option \(_idx + 1): \(_text)")
                .accessibilityAddTraits(viewModel.selectedAnswerIndex == _idx ? .isSelected : [])
                .disabled(viewModel.selectedAnswerIndex != nil)
            }
        }
        .frame(maxWidth: 820)
    }

    // MARK: - Navigation Controls
    
    @ViewBuilder func navigationControlsView() -> some SwiftUI.View
    {
        HStack(spacing: 18)
        {
            Button(action: { viewModel.goBack() })
            {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 44, height: 44)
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
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(isForwardDisabled)
            .opacity(isForwardDisabled ? 0.5 : 1.0)
            .keyboardShortcut(.rightArrow, modifiers: [])
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 14))
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
        .padding(.top, 8)
        .frame(maxWidth: 420)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Navigation controls")
    }
    
    // MARK: - Helper Methods
    
    private var progressBarView: some SwiftUI.View
    {
        let _prog = totalQuestionsDisplay > 0 ? Double(viewModel.currentQuestionIndex) / Double(totalQuestionsDisplay) : 0.0
        
        return GeometryReader
        {
            _geo in
            ZStack(alignment: .leading)
            {
                ConcentricRectangle(corners: .concentric(minimum: 6), isUniform: true)                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 6))
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
                
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                    .fill(AppColors.accentColor)
                    .frame(width: _geo.size.width * _prog)
            }
        }
        .frame(width: 120, height: 8)
        .animation(.spring(response: 0.5, dampingFraction: 0.8, blendDuration: 0.2), value: viewModel.currentQuestionIndex)
    }
    
    private func onBackAction()
    {
        // check if user has made any progress (answered at least one question)
        let _hasProgress = viewModel.hasAnyAnswers && !viewModel.isQuizFinished
        if _hasProgress
        {
            showQuitConfirmation = true
        }
        else
        {
            if let onBack
            {
                onBack()
            }
            else
            {
                dismiss()
            }
        }
    }
    
    private var currentQuestionDisplay: Int {
        min(viewModel.currentQuestionIndex + 1, min(viewModel.session.totalQuestions, viewModel.session.cards.count))
    }
    
    private var totalQuestionsDisplay: Int {
        min(viewModel.session.totalQuestions, viewModel.session.cards.count)
    }
    
    private var isBackDisabled: Bool
    {
        viewModel.currentQuestionIndex == 0
    }
    
    private var isForwardDisabled: Bool
    {
        if viewModel.isTypedAnswerMode
        {
            return viewModel.typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isAnswerCorrect == nil
        }
        else
        {
            return viewModel.selectedAnswerIndex == nil
        }
    }
    
    private func optionBackgroundColor(index: Int) -> Color
    {
        guard let _selected = viewModel.selectedAnswerIndex else
        {
            return AppColors.selectedAnswerBackground
        }
        
        if _selected == index
        {
            return (viewModel.isAnswerCorrect == true) ? AppColors.correctAnswerBackground : AppColors.incorrectAnswerBackground
        }
        
        if viewModel.isAnswerCorrect == false, let _question = viewModel.currentQuestion
        {
            let _isCorrect = viewModel.answerOptions.indices.contains(index) && quizStripped(viewModel.answerOptions[index]).trimmingCharacters(in: .whitespacesAndNewlines) == _question.plainDefinition
            if _isCorrect
            {
                return AppColors.correctAnswerBackground
            }
        }
        
        return AppColors.defaultAnswerBackground
    }
    
    private func optionOpacity(index: Int) -> Double
    {
        guard let _selected = viewModel.selectedAnswerIndex else
        {
            return 1.0
        }
        return _selected == index ? 1.0 : 0.55
    }
    
    private var typedAnswerBackgroundColor: Color
    {
        switch viewModel.isAnswerCorrect
        {
        case .some(true):
            return AppColors.successBackground
        case .some(false):
            return AppColors.errorBackground
        case .none:
            return Color.clear
        }
    }
    
    private var typedAnswerBorderColor: Color
    {
        switch viewModel.isAnswerCorrect
        {
        case .some(true):
            return AppColors.successColor
        case .some(false):
            return AppColors.errorColor
        case .none:
            return AppColors.strongBorderColor
        }
    }
    
    // MARK: - Almost Correct Modal
    
    @ViewBuilder var almostModalView: some SwiftUI.View
    {
        ZStack
        {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture
                {
                    // prevent dismissal by tapping outside
                }
            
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
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .fill(Color.orange.opacity(0.15))
                                )
                                .overlay(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .stroke(Color.orange.opacity(0.3), lineWidth: 1)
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
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .fill(AppColors.successBackground)
                                )
                                .overlay(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .stroke(AppColors.successColor.opacity(0.3), lineWidth: 1)
                                )
                        }
                        
                        if let _result = viewModel.matchResult
                        {
                            let _pct = Int(_result.score * 100)
                            let _threshold = (_result.score >= 0.72) ? "Correct" : (_result.score >= 0.62 ? "Almost" : "Incorrect")
                            Text("Similarity: \(_pct)% (\(_threshold))")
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
                    Button(action:
                    {
                        viewModel.acceptAlmostAnswer()
                    })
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
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                .fill(Color.clear)
                                .glassEffect(.regular, in: .rect(cornerRadius: 14))
                        )
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                .stroke(AppColors.successColor.opacity(0.4), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    
                    Button(action:
                    {
                        viewModel.rejectAlmostAnswer()
                    })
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
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                .fill(Color.clear)
                                .glassEffect(.regular, in: .rect(cornerRadius: 14))
                        )
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                                .stroke(AppColors.errorColor.opacity(0.4), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .fill(.ultraThinMaterial)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .stroke(AppColors.strongBorderColor, lineWidth: 1)
            )
            .frame(maxWidth: 440)
            .shadow(color: AppColors.shadowColor, radius: 20, x: 0, y: 10)
        }
    }
}

