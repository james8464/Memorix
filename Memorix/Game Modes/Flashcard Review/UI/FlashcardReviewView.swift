import SwiftUI
import Foundation

struct FlashcardReview: SwiftUI.View //OBJECTIVE GM-1.1
{
    let set: FlashcardSet
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    @State private var cards: [(term: AttributedString, definition: AttributedString)] = []
    @State private var cardMedia: [(termPath: String?, defPath: String?)] = []
    @State private var currentIndex: Int = 0
    @State private var showingFront: Bool = true
    @State private var isLoading: Bool = true
    @State private var hoveringCard: Bool = false
    @GestureState private var dragOffset: CGFloat = 0
    @State private var isReviewMode: Bool = true
    @State private var sessionStarted: Bool = false
    @State private var sessionUserId: Int? = nil
    @State private var sessionSetId: Int? = nil
    @State private var sessionEnded: Bool = false


    @State private var selections: [Score?] = []
    @State private var sessionCommitted: Bool = false

    @State private var sessionStartTime: Date? = nil
    @State private var questionStartTime: Date? = nil

    @State private var sessionScores: [Score] = []
    @State private var sessionReviewedFlashcardIds: [Int] = []
    @State private var showSummary: Bool = false
    @State private var showQuitConfirmation: Bool = false

    private struct SessionSummary
    {
        let totalReviewed: Int
        let percentCorrect: Double
        let averageDifficulty: Double
        let scheduledTomorrow: Int
    }
    @State private var summaryData: SessionSummary? = nil

    private var hasCards: Bool { !cards.isEmpty }
    private var currentCard: (AttributedString, AttributedString)?
    {
        return cards[currentIndex]
    }
    private var currentCardMedia: (termPath: String?, defPath: String?)?
    {
        return cardMedia[currentIndex]
    }
    private var isCurrentCardSelected: Bool
    {
        selections.indices.contains(currentIndex) && selections[currentIndex] != nil
    }

    var body: some SwiftUI.View
    {
        VStack(spacing: 18)
        {
            topBar
            Spacer(minLength: 8)
            cardArea
            controls
            progressButtons
            Spacer(minLength: 8)
        }
        .padding(20)
        .onAppear { loadCards() }
        .onChange(of: set.id) { _, _ in loadCards() }
        .sheet(isPresented: $showSummary)
        {
            summarySheetView
        }
        .overlay
        {
            if showQuitConfirmation
            {
                quitConfirmationPopup
            }
        }
        .onDisappear
        {
            // only end and record the session if it was actually committed
            if sessionCommitted, sessionStarted, !sessionEnded, let _userID = sessionUserId, let _sid = sessionSetId
            {
                print("[FlashcardReview] onDisappear (committed) ending session user=\(_userID) set=\(_sid)")
                GameSessionTracker.shared.endSession(userId: _userID, setId: _sid, mode: GameMode.flashcard)
                sessionEnded = true
            }
        }
    }

    // MARK: - Top Bar
    private var topBar: some SwiftUI.View
    {
        HStack(spacing: 12)
        {
            Button(action: {
                // check if there's uncommitted progress
                let _hasProgress = selections.contains { $0 != nil } && !sessionCommitted
                if _hasProgress
                {
                    showQuitConfirmation = true
                }
                else
                {
                    if let onBack { onBack() } else { dismiss() }
                }
            })
            {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppColours.primaryText)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            Text(set.name)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(AppColours.primaryText)
            Spacer()
            if hasCards
            {
                Text("\(currentIndex + 1) / \(cards.count)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppColours.secondaryText)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 10)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .fill(Color.clear)
                            .glassEffect(.regular, in: .rect(cornerRadius: 20))
                    )
            }
        }
    }


    // MARK: - Card Area
    private var cardArea: some SwiftUI.View
    {
        ZStack
        {
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .stroke(AppColours.borderColor, lineWidth: 1)
                )
            Group
            {
                if isLoading
                {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(AppColours.primaryText)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
                else if let _card = currentCard
                {
                    VStack(spacing: 12)
                    {
                        // media display for current side
                        if let media = currentCardMedia //OBJECTIVE GM-1.2
                        {
                            if showingFront, let _termPath = media.termPath, !_termPath.isEmpty
                            {
                                MediaDisplayView(mediaPath: _termPath, context: .term)
                                    .padding(.horizontal, 20)
                                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                            }
                            else if !showingFront, let _defPath = media.defPath, !_defPath.isEmpty
                            {
                                MediaDisplayView(mediaPath: _defPath, context: .definition)
                                    .padding(.horizontal, 20)
                                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                            }
                        }

                        // Text content
                    ZStack
                    {
                        Text(_card.0)
                            .lineLimit(6)
                            .minimumScaleFactor(0.7)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .opacity(showingFront ? 1 : 0)
                            .rotation3DEffect(.degrees(showingFront ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                        Text(_card.1)
                            .lineLimit(6)
                            .minimumScaleFactor(0.7)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .opacity(showingFront ? 0 : 1)
                            .rotation3DEffect(.degrees(showingFront ? -180 : 0), axis: (x: 0, y: 1, z: 0))
                        }
                    }
                    .padding(.vertical, 40)
                    .scaleEffect(showingFront ? 1.0 : 0.985)
                    .id("\(currentIndex)-\(showingFront)")
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.2), value: showingFront)
                    .animation(.easeInOut(duration: 0.2), value: currentIndex)
                }
                else
                {
                    VStack(spacing: 8)
                    {
                        Image(systemName: "rectangle.stack")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(AppColours.secondaryText)
                        Text("No cards in this set")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(AppColours.tertiaryText)
                    }
                }
            }
        }
        .overlay(alignment: .topLeading)
        {
            if hasCards
            {
                Text(showingFront ? "Term" : "Definition")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppColours.tertiaryText)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 8)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                            .fill(AppColours.inputBackground)
                            .glassEffect(.regular, in: .rect(cornerRadius: 14))
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                            .stroke(AppColours.scoreBorder, lineWidth: 1)
                    )
                    .padding(12)
                    .accessibilityLabel(showingFront ? "Term side" : "Definition side")
            }
        }
        .frame(maxWidth: 820)
        .frame(height: 420)
        .shadow(color: AppColours.textShadowColor, radius: 20, x: 0, y: 12)
        .scaleEffect(hoveringCard ? 1.02 : 1.0)
        .onHover
        { _inside in
            withAnimation(.easeInOut(duration: 0.2))
            {
                hoveringCard = _inside
            }
        }
        .offset(x: dragOffset)
        .rotationEffect(.degrees(Double(dragOffset) / 30))
        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: dragOffset)
        .gesture(
            DragGesture(minimumDistance: 8)
                .updating($dragOffset)
                { _value, _state, _ in
                    _state = _value.translation.width
                }
                .onEnded
                { _value in
                    if _value.translation.width > 120
                    {
                        prevCard()
                    }
                    else if _value.translation.width < -120
                    {
                        if isCurrentCardSelected { nextCard() }
                    }
                }
        )
        .contentShape(Rectangle())
        .onTapGesture { flip() }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Flashcard. Tap to flip.")
        .accessibilityHint("Press space to flip. Use left and right arrows or swipe to navigate.")
    }

    // MARK: - Controls
    private var controls: some SwiftUI.View
    {
        HStack(spacing: 18)
        {
            Button(action: prevCard)
            {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColours.primaryText)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!canNavigateToPrevious(currentIndex: currentIndex, cardCount: cards.count))
            .opacity(!canNavigateToPrevious(currentIndex: currentIndex, cardCount: cards.count) ? 0.5 : 1.0)

            Button(action: flip)
            {
                Image(systemName: "arrow.2.circlepath")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColours.primaryText)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards)
            .opacity(!hasCards ? 0.5 : 1.0)

            Button(action: nextCard)
            {
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColours.primaryText)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!canNavigateToNext(currentIndex: currentIndex, cardCount: cards.count, isCurrentCardSelected: isCurrentCardSelected))
            .opacity(!canNavigateToNext(currentIndex: currentIndex, cardCount: cards.count, isCurrentCardSelected: isCurrentCardSelected) ? 0.5 : 1.0)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
        .padding(.top, 8)
    }


    // MARK: - Progress Controls (SM-2 Ratings)
    private var progressButtons: some SwiftUI.View
    {
        let _anySelected = selections.indices.contains(currentIndex) && selections[currentIndex] != nil
        let _selectedScore = selections.indices.contains(currentIndex) ? selections[currentIndex] : nil

        return HStack(spacing: 12)
        {
            Button(action: { selectScore(.perfect) })
            {
                HStack(spacing: 8)
                {
                    Image(systemName: "hand.thumbsup.fill")
                    Text("Easy")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppColours.primaryText)
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .fill(Color.clear)
                    .glassEffect(
                        .regular.tint(
                            (_selectedScore == .perfect)
                                ? AppColours.perfectScoreColor
                                : (_anySelected ? AppColours.successBackground : AppColours.successBorder)
                        ),
                        in: .rect(cornerRadius: 20)
                    )
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .opacity((_anySelected && _selectedScore != .perfect) ? 0.6 : 1.0)

            Button(action: { selectScore(.good) })
            {
                HStack(spacing: 8)
                {
                    Image(systemName: "checkmark.circle.fill")
                    Text("Medium")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppColours.primaryText)
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .fill(Color.clear)
                    .glassEffect(
                        .regular.tint(
                            (_selectedScore == .good)
                                ? AppColours.goodScoreColor
                                : (_anySelected ? AppColours.buttonBackground : AppColours.buttonBackground)
                        ),
                        in: .rect(cornerRadius: 20)
                    )
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .opacity((_anySelected && _selectedScore != .good) ? 0.6 : 1.0)

            Button(action: { selectScore(.hard) })
            {
                HStack(spacing: 8)
                {
                    Image(systemName: "exclamationmark.circle.fill")
                    Text("Hard")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppColours.primaryText)
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .fill(Color.clear)
                    .glassEffect(
                        .regular.tint(
                            (_selectedScore == .hard)
                                ? AppColours.hardScoreColor
                                : (_anySelected ? AppColours.hardScoreColor : AppColours.hardScoreColor)
                        ),
                        in: .rect(cornerRadius: 20)
                    )
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .opacity((_anySelected && _selectedScore != .hard) ? 0.6 : 1.0)

            Button(action: { selectScore(.blackout) })
            {
                HStack(spacing: 8)
                {
                    Image(systemName: "xmark.circle.fill")
                    Text("Forgot")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppColours.primaryText)
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .fill(Color.clear)
                    .glassEffect(
                        .regular.tint(
                            (_selectedScore == .blackout)
                                ? AppColours.blackoutScoreColor
                                : (_anySelected ? AppColours.errorBackground : AppColours.errorBorder)
                        ),
                        in: .rect(cornerRadius: 20)
                    )
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .opacity((_anySelected && _selectedScore != .blackout) ? AppColours.disabledButtonOpacity : 1.0)
        }
        .padding(.top, 4)
    }

    // MARK: - Summary Sheet
    @ViewBuilder
    private var summarySheetView: some SwiftUI.View
    {
        let _total = summaryData?.totalReviewed ?? sessionScores.count
        let _percent = summaryData?.percentCorrect ?? 0
        let _avg = summaryData?.averageDifficulty ?? 0
        let _tomorrow = summaryData?.scheduledTomorrow ?? 0
        VStack(spacing: 12)
        {
            Text("Review Summary")
                .font(.title2.weight(.semibold))
                .foregroundStyle(AppColours.primaryText)
            HStack
            {
                Text("Total cards reviewed").foregroundStyle(AppColours.secondaryText)
                Spacer()
                Text("\(_total)").foregroundStyle(AppColours.primaryText)
            }
            HStack
            {
                Text("% correct").foregroundStyle(AppColours.secondaryText)
                Spacer()
                Text(String(format: "%.0f%%", _percent * 100)).foregroundStyle(AppColours.primaryText)
            }
            HStack
            {
                Text("Average difficulty").foregroundStyle(AppColours.secondaryText)
                Spacer()
                Text(DifficultyLabeler.label(forAverage: _avg))
                    .foregroundStyle(AppColours.primaryText)
            }
            HStack
            {
                Text("Scheduled for tomorrow").foregroundStyle(AppColours.secondaryText)
                Spacer()
                Text("\(_tomorrow)").foregroundStyle(AppColours.primaryText)
            }
            Button("Done")
            {
                showSummary = false
                if let onBack
                {
                    onBack()
                }
                else
                {
                    dismiss()
                }
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
        }
        .padding(20)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .stroke(AppColours.borderColor, lineWidth: 1)
        )
    }


    // MARK: - Quit Confirmation Popup
    @ViewBuilder
    private var quitConfirmationPopup: some SwiftUI.View
    {
        ZStack
        {
            Color.clear
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { showQuitConfirmation = false }

            VStack(spacing: 0)
            {
                VStack(spacing: 12)
                {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(AppColours.tertiaryText)
                        .padding(.top, 4)

                    Text("Leave Review?")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(AppColours.primaryText)

                    Text("This session will end and unsaved progress will be lost.")
                        .font(.body)
                        .foregroundStyle(AppColours.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 18)

                HStack(spacing: 12)
                {
                    Button(action: { showQuitConfirmation = false })
                    {
                        Text("Cancel")
                            .font(.body.weight(.medium))
                            .foregroundStyle(AppColours.primaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                            .fill(AppColours.cardBackgroundLight)
                            .overlay(
                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                    .stroke(AppColours.borderColor, lineWidth: 1)
                            )
                    )
                    .keyboardShortcut(.escape)

                    Button(action:
                    {
                        showQuitConfirmation = false
                        if let onBack
                        {
                            onBack()
                        }
                        else
                        {
                            dismiss()
                        }
                    })
                    {
                        Text("Leave")
                            .font(.body.weight(.medium))
                            .foregroundStyle(AppColours.primaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.tint(AppColours.accentColor), in: .rect(cornerRadius: 14))
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .frame(width: 420)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .fill(AppColours.popupBackground)
                    .shadow(color: AppColours.textShadowColor, radius: 24, x: 0, y: 16)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .stroke(AppColours.borderColor, lineWidth: 1)
            )
        }
        .transition(.opacity.combined(with: .scale(scale: 0.98)))
    }

    // MARK: - Actions
    // flips the current card
    private func flip()
    {
        showingFront.toggle()
    }

    // moves to the previous card if possible
    private func prevCard()
    {
        if let newIndex = calculatePreviousCardIndex(currentIndex: currentIndex)
        {
            currentIndex = newIndex
            showingFront = true
            questionStartTime = Date()
        }
    }


    // moves to the next card if possible
    private func nextCard()
    {

        // check if we're trying to advance from the last card
        if isLastCard(currentIndex: currentIndex, cardCount: cards.count)
        {
            // if all cards are scored, commit session and show results
            if !sessionCommitted && areAllCardsScored(selections: selections)
            {
                commitSession()
            }
            return
        }

        // otherwise, advance to next card
        if let newIndex = calculateNextCardIndex(currentIndex: currentIndex, cardCount: cards.count)
        {
            currentIndex = newIndex
            showingFront = true
            questionStartTime = Date()
        }
    }


    // MARK: - Progress Update
    // updates quick counters for a flashcard after a basic correct/incorrect rating
    private func updateProgress(for flashcard: (term: String, definition: String), quality: Int)
    {
        updateFlashcardProgress(flashcard: flashcard, quality: quality, setName: set.name)
    }

    // MARK: - SM-2 Rating Flow
    // assigns a score to the current card and triggers downstream updates
    private func rateCurrentCard(score: Score)
    {
        selectScore(score)
    }


    // selects a score for the current card and auto-commits when all are chosen
    private func selectScore(_ score: Score)
    {
        selectScoreForCard(score: score, at: currentIndex, selections: &selections, cardCount: cards.count)
    }


    // commits the session results to the database using SM-2 scheduling
    private func commitSession()
    {
        sessionCommitted = true
        commitFlashcardReviewSession(cards: cards, selections: selections, sessionStartTime: sessionStartTime, setName: set.name, onComplete: { chosenScores in
                self.sessionScores = chosenScores
                self.sessionEnded = true
                Sound.flashcardReviewComplete()
                self.showBasicSummary()
            }
        )
    }


    // MARK: - Summary Computation
    // shows basic summary using current session data
    private func showBasicSummary()
    {
        let summary = calculateSessionSummary(scores: sessionScores)
        summaryData = SessionSummary(totalReviewed: summary.totalReviewed, percentCorrect: summary.percentCorrect, averageDifficulty: summary.averageDifficulty, scheduledTomorrow: summary.scheduledTomorrow)
        showSummary = true
    }

    //  and presents the session summary values from the database
    private func computeAndPresentSummary(userId: Int, setId: Int)
    {
        computeSessionSummaryFromDatabase(userId: userId, setId: setId) { total, percent, avg, tomorrow in
            self.summaryData = SessionSummary(totalReviewed: total, percentCorrect: percent, averageDifficulty: avg, scheduledTomorrow: tomorrow)
            self.showSummary = true
        }
    }

    // MARK: - Data Loading
    // loads cards from the selected set and prepares the review session state
    private func loadCards()
    {
        isLoading = true
        cards = []
        currentIndex = 0
        showingFront = true

        sessionScores = []
        sessionReviewedFlashcardIds = []
        showSummary = false
        summaryData = nil

        loadFlashcardReviewCards(setName: set.name, sessionUserId: sessionUserId, sessionSetId: sessionSetId, isReviewMode: isReviewMode) { loadedCards, loadedMedia, userId, setId, started in
            self.cards = loadedCards
            self.cardMedia = loadedMedia
            self.selections = Array(repeating: nil, count: loadedCards.count)
            self.sessionCommitted = false
            self.sessionScores = []
            self.sessionReviewedFlashcardIds = []
            self.showSummary = false
            self.summaryData = nil
            self.isLoading = false

            if started
            {
                self.sessionStarted = true
                self.sessionUserId = userId
                self.sessionSetId = setId
                self.sessionEnded = false
            }
            else if let userId = userId, let setId = setId
            {
                self.sessionUserId = userId
                self.sessionSetId = setId
            }

            self.sessionStartTime = Date()
            self.questionStartTime = Date()
        }
    }

}
