import SwiftUI
import Foundation
import SQLite

struct FlashcardReview: SwiftUI.View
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
        guard hasCards, cards.indices.contains(currentIndex) else { return nil }
        return cards[currentIndex]
    }
    private var currentCardMedia: (termPath: String?, defPath: String?)?
    {
        guard hasCards, cardMedia.indices.contains(currentIndex) else { return nil }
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
            if sessionCommitted, sessionStarted, !sessionEnded, let _uid = sessionUserId, let _sid = sessionSetId
            {
                print("[FlashcardReview] onDisappear (committed) ending session user=\(_uid) set=\(_sid)")
                GameSessionTracker.shared.endSession(
                    userId: _uid,
                    setId: _sid,
                    mode: GameMode.flashcard
                )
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
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            Text(set.name)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(AppColors.primaryText)
            Spacer()
            if hasCards
            {
                Text("\(currentIndex + 1) / \(cards.count)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppColors.secondaryText)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 10)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .fill(Color.clear)
                            .glassEffect(.regular, in: .rect(cornerRadius: 10))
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
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
            Group
            {
                if isLoading
                {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(AppColors.primaryText)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
                else if let _card = currentCard
                {
                    VStack(spacing: 12)
                    {
                        // Media display - show term media on front, definition media on back
                        if let media = currentCardMedia
                        {
                            if showingFront, let termPath = media.termPath, !termPath.isEmpty
                            {
                                let _ = print("[FlashcardReview] Rendering MediaDisplayView for term, path: \(termPath), showingFront: \(showingFront)")
                                MediaDisplayView(mediaPath: termPath, context: .term)
                                    .padding(.horizontal, 20)
                                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                            }
                            else if !showingFront, let defPath = media.defPath, !defPath.isEmpty
                            {
                                let _ = print("[FlashcardReview] Rendering MediaDisplayView for definition, path: \(defPath), showingFront: \(showingFront)")
                                MediaDisplayView(mediaPath: defPath, context: .definition)
                                    .padding(.horizontal, 20)
                                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                            }
                            else
                            {
                                let _ = print("[FlashcardReview] Media exists but path is empty or wrong side. termPath: \(media.termPath ?? "nil"), defPath: \(media.defPath ?? "nil"), showingFront: \(showingFront)")
                            }
                        }
                        else
                        {
                            let _ = print("[FlashcardReview] No currentCardMedia available")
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
                            .rotation3DEffect(
                                .degrees(showingFront ? 0 : 180),
                                axis: (x: 0, y: 1, z: 0)
                            )
                        Text(_card.1)
                            .lineLimit(6)
                            .minimumScaleFactor(0.7)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .opacity(showingFront ? 0 : 1)
                            .rotation3DEffect(
                                .degrees(showingFront ? -180 : 0),
                                axis: (x: 0, y: 1, z: 0)
                            )
                        }
                    }
                    .padding(.vertical, 40)
                    .scaleEffect(showingFront ? 1.0 : 0.985)
                    .id("\(currentIndex)-\(showingFront)")
                    .transition(.opacity)
                    .animation(
                        .easeInOut(duration: 0.2),
                        value: showingFront
                    )
                    .animation(
                        .easeInOut(duration: 0.2),
                        value: currentIndex
                    )
                }
                else
                {
                    VStack(spacing: 8)
                    {
                        Image(systemName: "rectangle.stack")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(AppColors.secondaryText)
                        Text("No cards in this set")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(AppColors.tertiaryText)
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
                    .foregroundStyle(AppColors.tertiaryText)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 8)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                            .fill(AppColors.inputBackground)
                            .glassEffect(.regular, in: .rect(cornerRadius: 8))
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                            .stroke(AppColors.scoreBorder, lineWidth: 1)
                    )
                    .padding(12)
                    .accessibilityLabel(showingFront ? "Term side" : "Definition side")
            }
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
            withAnimation(.easeInOut(duration: 0.2))
            {
                hoveringCard = _inside
            }
        }
        .offset(x: dragOffset)
        .rotationEffect(.degrees(Double(dragOffset) / 30))
        .animation(
            .spring(response: 0.32, dampingFraction: 0.85),
            value: dragOffset
        )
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
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards || currentIndex == 0)
            .opacity(!hasCards || currentIndex == 0 ? 0.5 : 1.0)

            Button(action: flip)
            {
                Image(systemName: "arrow.2.circlepath")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards)
            .opacity(!hasCards ? 0.5 : 1.0)

            Button(action: nextCard)
            {
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(
                !hasCards || !isCurrentCardSelected
            )
            .opacity(
                !hasCards || !isCurrentCardSelected
                ? 0.5
                : 1.0
            )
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
                .foregroundStyle(AppColors.primaryText)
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
                                ? AppColors.perfectScoreColor
                                : (_anySelected ? AppColors.successBackground : AppColors.successBorder)
                        ),
                        in: .rect(cornerRadius: 14)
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
                .foregroundStyle(AppColors.primaryText)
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
                                ? AppColors.goodScoreColor
                                : (_anySelected ? AppColors.buttonBackground : AppColors.buttonBackground)
                        ),
                        in: .rect(cornerRadius: 14)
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
                .foregroundStyle(AppColors.primaryText)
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
                                ? AppColors.hardScoreColor
                                : (_anySelected ? AppColors.hardScoreColor : AppColors.hardScoreColor)
                        ),
                        in: .rect(cornerRadius: 14)
                    )
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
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
                .foregroundStyle(AppColors.primaryText)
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
                                ? AppColors.blackoutScoreColor
                                : (_anySelected ? AppColors.errorBackground : AppColors.errorBorder)
                        ),
                        in: .rect(cornerRadius: 14)
                    )
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .opacity((_anySelected && _selectedScore != .blackout) ? AppColors.disabledButtonOpacity : 1.0)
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
                Text(DifficultyLabeler.label(forAverage: _avg))
                    .foregroundStyle(AppColors.primaryText)
            }
            HStack
            { 
                Text("Scheduled for tomorrow").foregroundStyle(AppColors.secondaryText)
                Spacer()
                Text("\(_tomorrow)").foregroundStyle(AppColors.primaryText) 
            }
            Button("Done")
            {
                showSummary = false
                if let onBack { onBack() } else { dismiss() }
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
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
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
                Text("Leave Review?")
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

    // MARK: - Actions
    // flips the current card
    private func flip()
    {
        guard hasCards else
        {
            return
        }
        showingFront.toggle()
    }

    // moves to the previous card if possible
    private func prevCard()
    {
        guard hasCards else
        {
            return
        }
        if currentIndex > 0
        {
            currentIndex -= 1
            showingFront = true
            questionStartTime = Date()
        }
    }

    // moves to the next card if possible
    private func nextCard()
    {
        guard hasCards else
        {
            return
        }
        
        // record per-card response time start for averaging
        // (we only need aggregate average, so we will compute duration from questionStartTime)
        
        // check if we're trying to advance from the last card
        if currentIndex == cards.count - 1
        {
            // if all cards are scored, commit session and show results
            if !sessionCommitted && selections.allSatisfy({ $0 != nil })
            {
                commitSession()
            }
            return
        }
        
        // otherwise, advance to next card
        if currentIndex < cards.count - 1
        {
            currentIndex += 1
            showingFront = true
            questionStartTime = Date()
        }
    }

    // MARK: - Progress Update
    // updates quick counters for a flashcard after a basic correct/incorrect rating
    private func updateProgress(
        for flashcard: (term: String, definition: String),
        quality: Int
    )
    {
        guard hasCards else
        {
            return
        }
        guard let _root = UserSession.getCurrentUserRoot() else
        {
            return
        }
        let _plainTerm = stripped(flashcard.term)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let _plainDef = stripped(flashcard.definition)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !_plainTerm.isEmpty, !_plainDef.isEmpty else
        {
            return
        }
        guard let _setURL = AllSetsActions.findSetFileURL(named: set.name, under: _root) else
        {
            return
        }

        DispatchQueue.global(qos: .userInitiated).async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                return
            }
            // SQLite.swift: Create connection (replaces sqlite3_open)
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return
            }
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            _ = try? _db.run("PRAGMA foreign_keys = ON;")

            // resolve user id
            guard let _username = UserSession.currentUsername,
                  let _userId = SetPersistence.dbUserId(for: _username, db: _db) else
            {
                return
            }
            
            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            var _setId: Int64 = 0
            let _setSQL = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
            let _setStmt = try? _db.prepare(_setSQL, _userId, _setURL.path)
            if let _row = _setStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                if let _id = _row[0] as? Int64
                {
                    _setId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _setId = Int64(_id)
                }
            }
            guard _setId != 0 else
            {
                return
            }

            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            var _flashcardId: Int64 = 0
            let _findFlashSQL = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
            let _findStmt = try? _db.prepare(_findFlashSQL, _setId, _plainTerm, _plainDef)
            if let _row = _findStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                if let _id = _row[0] as? Int64
                {
                    _flashcardId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _flashcardId = Int64(_id)
                }
            }
            
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            if _flashcardId == 0
            {
                let _nextFlashId = DatabaseManager.nextAvailableId(db: _db, table: "flashcards") ?? 1
                let _insFlash = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
                do
                {
                    try _db.run(_insFlash, _nextFlashId, _setId, _plainTerm, _plainDef)
                    _flashcardId = Int64(_nextFlashId)
                }
                catch
                {
                    return
                }
            }
            guard _flashcardId != 0 else
            {
                return
            }

            // use centralised progress update function
            DatabaseOperations.updateFlashcardProgress(
                userId: Int64(_userId),
                flashcardId: _flashcardId,
                quality: quality
            )
        }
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
        guard hasCards else
        {
            return
        }
        if selections.count != cards.count
        {
            selections = Array(repeating: nil, count: cards.count)
        }
        guard selections.indices.contains(currentIndex) else
        {
            return
        }
        selections[currentIndex] = score
        // removed auto-commit - will commit when user advances from last card
    }

    // commits the session results to the database using SM-2 scheduling
    private func commitSession()
    {
        guard hasCards else
        {
            return
        }
        guard let _setURL = UserSession.getSetURL(for: set.name) else
        {
            return
        }
        sessionCommitted = true
        let _chosenScores: [Score] = selections.compactMap
        {
            $0
        }
        DispatchQueue.global(qos: .userInitiated).async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                return
            }
            // SQLite.swift: Create connection (replaces sqlite3_open)
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                return
            }
            // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
            _ = try? _db.run("PRAGMA foreign_keys = ON;")

            func _dbUserId(for _username: String, db: Connection?) -> Int?
            {
                return SetPersistence.dbUserId(for: _username, db: db)
            }
            guard let _username = UserSession.currentUsername,
                  let _userId = _dbUserId(for: _username, db: _db) else
            {
                return
            }

            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            var _setId: Int64 = 0
            let _setSQL = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
            let _setStmt = try? _db.prepare(_setSQL, _userId, _setURL.path)
            if let _row = _setStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                if let _id = _row[0] as? Int64
                {
                    _setId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _setId = Int64(_id)
                }
            }
            guard _setId != 0 else
            {
                return
            }

            if let _start = self.sessionStartTime
            {
                let _dur = Date().timeIntervalSince(_start)
                print("[FlashcardReview] Committing session. user=\(_userId) set=\(Int(_setId)) duration=\(String(format: "%.2f", _dur))s")
            }
            else
            {
                print("[FlashcardReview] Committing session. user=\(_userId) set=\(Int(_setId)) duration=unknown (no sessionStartTime)")
            }

            let _scheduler = SM2Scheduler()
        for (_index, _pair) in cards.enumerated()
        {
            guard _index < selections.count, let _score = selections[_index] else
            {
                continue
            }
            let _rawTerm = String(_pair.term.characters)
            let _rawDef = String(_pair.definition.characters)
            let _plainTerm = MarkupParser.stripMarkup(_rawTerm).trimmingCharacters(in: .whitespacesAndNewlines)
            let _plainDef = MarkupParser.stripMarkup(_rawDef).trimmingCharacters(in: .whitespacesAndNewlines)
            if _plainTerm.isEmpty || _plainDef.isEmpty
            {
                continue
            }

            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            var _flashcardId: Int64 = 0

            // try to find existing flashcard
            let _findFlashSQL = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
            let _findStmt = try? _db.prepare(_findFlashSQL, _setId, _plainTerm, _plainDef)
            if let _row = _findStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                if let _id = _row[0] as? Int64
                {
                    _flashcardId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _flashcardId = Int64(_id)
                }
            }

            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            // if not found, create new flashcard
            if _flashcardId == 0
            {
                let _nextFlashId = DatabaseManager.nextAvailableId(db: _db, table: "flashcards") ?? 1
                let _insFlash = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
                do
                {
                    try _db.run(_insFlash, _nextFlashId, _setId, _plainTerm, _plainDef)
                    _flashcardId = Int64(_nextFlashId)
                }
                catch
                {
                    // continue without flashcard ID
                }
            }

            // update progress if we have a valid flashcard ID
            if _flashcardId != 0
            {
                _scheduler.updateProgressWithConnection(
                    db: _db,
                    for: Int(_flashcardId),
                    userId: _userId,
                    evaluation: Evaluation(score: _score)
                )
            }
        }

            // removed the entire set_progress update block here (per instructions)

            // persist session summary in flashcard_review_sessions
            let _startedISO = self.sessionStartTime.map
            {
                ISO8601DateFormatter().string(from: $0)
            } ?? ISO8601DateFormatter().string(from: Date())
            let _endedISO = ISO8601DateFormatter().string(from: Date())
            let _durationSec = self.sessionStartTime.map
            {
                Int(Date().timeIntervalSince($0))
            }
            let _reviewed = _chosenScores.count
            let _correct = _chosenScores.filter
            {
                $0 == .perfect || $0 == .good || $0 == .hard
            }
            .count
            let _incorrect = _reviewed - _correct
            // average difficulty as used in summary mapping
            let _avgDifficulty: Double =
            {
                guard _reviewed > 0 else
                {
                    return 0.0
                }
                let _sum = _chosenScores.reduce(0.0)
                {
                    _acc, _s in
                    switch _s
                    {
                    case .perfect:
                        return _acc + 5.0
                    case .good:
                        return _acc + 4.0
                    case .hard:
                        return _acc + 3.0
                    case .nearMiss:
                        return _acc + 2.0
                    case .blackout:
                        return _acc + 1.0
                    }
                }
                return _sum / Double(_reviewed)
            }()
            let _scheduledTomorrow = _reviewed // per summary assumptions
            FRSessionDAO.shared.insertSessionWithConnection(
                db: _db,
                userId: _userId,
                setId: Int(_setId),
                startedAtISO: _startedISO,
                endedAtISO: _endedISO,
                durationSec: _durationSec,
                cardsReviewed: _reviewed,
                correct: _correct,
                incorrect: _incorrect,
                avgDifficulty: _avgDifficulty,
                scheduledTomorrow: _scheduledTomorrow
            )

            // end session tracking AFTER all SM2Scheduler updates are complete
            // use the same database connection to avoid locking conflicts
            GameSessionTracker.shared.endSessionWithConnection(
                db: _db,
                userId: _userId,
                setId: Int(_setId),
                mode: GameMode.flashcard
            )

            DispatchQueue.main.async
            {
                self.sessionScores = _chosenScores
                self.sessionEnded = true
                Sound.flashcardReviewComplete()
                self.showBasicSummary()
            }
        }
    }

    // MARK: - Summary Computation
    // shows basic summary using current session data
    private func showBasicSummary()
    {
        let _totalReviewed = sessionScores.count
        let _correctCount = sessionScores.filter
        {
            $0 == .good || $0 == .perfect || $0 == .hard
        }
        .count
        let _percentCorrect = _totalReviewed > 0 ? Double(_correctCount) / Double(_totalReviewed) : 0.0
        
        // calculate average difficulty from scores
        let _avgDiff: Double
        if _totalReviewed > 0
        {
            let _diffSum = sessionScores.reduce(0.0)
            {
                _sum, _score in
                switch _score
                {
                case .perfect:
                    return _sum + 5.0
                case .good:
                    return _sum + 4.0
                case .hard:
                    return _sum + 3.0
                case .blackout:
                    return _sum + 1.0
                case .nearMiss:
                    return _sum + 2.0
                }
            }
            _avgDiff = _diffSum / Double(_totalReviewed)
        }
        else
        {
            _avgDiff = 0.0
        }
        
        // count scheduled for tomorrow - SM-2 reschedules ALL cards, including failures (interval=1)
        let _tomorrowCount = _totalReviewed  // all reviewed cards are scheduled
        
        DispatchQueue.main.async
        {
            self.summaryData = SessionSummary(
                totalReviewed: _totalReviewed,
                percentCorrect: _percentCorrect,
                averageDifficulty: _avgDiff,
                scheduledTomorrow: _tomorrowCount
            )
            self.showSummary = true
        }
    }
    
    // computes and presents the session summary values from the database
    private func computeAndPresentSummary(userId: Int, setId: Int)
    {
        var _totalReviewed: Int = 0
        var _correctReviewed: Int = 0
        var _avgDifficulty: Double = 0.0
        var _tomorrowCount: Int = 0

        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            DispatchQueue.main.async
            {
                self.summaryData = SessionSummary(
                    totalReviewed: 0,
                    percentCorrect: 0.0,
                    averageDifficulty: 0.0,
                    scheduledTomorrow: 0
                )
                self.showSummary = true
            }
            return
        }
        // SQLite.swift: Create connection (replaces sqlite3_open)
        guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            DispatchQueue.main.async
            {
                self.summaryData = SessionSummary(
                    totalReviewed: 0,
                    percentCorrect: 0.0,
                    averageDifficulty: 0.0,
                    scheduledTomorrow: 0
                )
                self.showSummary = true
            }
            return
        }
        // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
        _ = try? _db.run("PRAGMA foreign_keys = ON;")

        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let _aggSQL = "SELECT total_attempts, correct_attempts, avg_difficulty FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        let _aggStmt = try? _db.prepare(_aggSQL, userId, setId)
        if let _row = _aggStmt?.makeIterator().next()
        {
            // SQLite.swift: Read column values using row index (replaces sqlite3_column_int64/sqlite3_column_double)
            if let _total = _row[0] as? Int64
            {
                _totalReviewed = Int(_total)
            }
            else if let _total = _row[0] as? Int
            {
                _totalReviewed = _total
            }
            
            if let _correct = _row[1] as? Int64
            {
                _correctReviewed = Int(_correct)
            }
            else if let _correct = _row[1] as? Int
            {
                _correctReviewed = _correct
            }
            
            if let _avg = _row[2] as? Double
            {
                _avgDifficulty = _avg
            }
            else if let _avg = _row[2] as? Int64
            {
                _avgDifficulty = Double(_avg)
            }
            else if let _avg = _row[2] as? Int
            {
                _avgDifficulty = Double(_avg)
            }
        }

        // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
        // get all flashcard IDs for this set
        var _flashcardIds: [Int64] = []
        let _getFlashcardIdsSQL = "SELECT id FROM flashcards WHERE set_id=?;"
        if let _stmt = try? _db.prepare(_getFlashcardIdsSQL, setId)
        {
            for _row in _stmt
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                if let _id = _row[0] as? Int64
                {
                    _flashcardIds.append(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _flashcardIds.append(Int64(_id))
                }
            }
        }
        
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        // count cards due tomorrow
        let _tomorrowDate = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        let _tomorrowStr = ISO8601DateFormatter().string(from: _tomorrowDate)
        let _tomorrowDateOnly = String(_tomorrowStr.prefix(10))
        
        for _flashcardId in _flashcardIds
        {
            let _getDueSQL = "SELECT next_due_at FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
            let _dueStmt = try? _db.prepare(_getDueSQL, userId, _flashcardId)
            if let _row = _dueStmt?.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_text)
                if let _dueAt = _row[0] as? String
                {
                    let _dueDateOnly = String(_dueAt.prefix(10))
                    if _dueDateOnly == _tomorrowDateOnly
                    {
                        _tomorrowCount += 1
                    }
                }
            }
        }

        let _percent = _totalReviewed > 0
            ? (Double(_correctReviewed) / Double(_totalReviewed))
            : 0.0

        DispatchQueue.main.async
        {
            self.summaryData = SessionSummary(
                totalReviewed: _totalReviewed,
                percentCorrect: _percent,
                averageDifficulty: _avgDifficulty,
                scheduledTomorrow: _tomorrowCount
            )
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

        guard let _setURL = UserSession.getSetURL(for: set.name) else
        {
            isLoading = false
            return
        }
        DispatchQueue.global(qos: .userInitiated).async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                DispatchQueue.main.async
                {
                    self.isLoading = false
                }
                return
            }
            // SQLite.swift: Create connection (replaces sqlite3_open)
            if let _db = try? Connection(DatabaseManager.databaseURL.path)
            {
                // SQLite.swift: Execute PRAGMA using db.run() (replaces sqlite3_exec)
                _ = try? _db.run("PRAGMA foreign_keys = ON;")
                guard let _username = UserSession.currentUsername else { return }
                if let _uid = SetPersistence.dbUserId(for: _username, db: _db)
                {
                    // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
                    var _setId: Int64 = 0
                    let _setSQL = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
                    let _setStmt = try? _db.prepare(_setSQL, _uid, _setURL.path)
                    if let _row = _setStmt?.makeIterator().next()
                    {
                        // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                        if let _id = _row[0] as? Int64
                        {
                            _setId = _id
                        }
                        else if let _id = _row[0] as? Int
                        {
                            _setId = Int64(_id)
                        }
                    }
                    if _setId != 0 && self.isReviewMode && !self.sessionStarted
                    {
                        GameSessionTracker.shared.startSession(
                            userId: _uid,
                            setId: Int(_setId),
                            mode: GameMode.flashcard
                        )
                        DispatchQueue.main.async
                        {
                            self.sessionStarted = true
                            self.sessionUserId = _uid
                            self.sessionSetId = Int(_setId)
                            self.sessionEnded = false
                            print("[FlashcardReview] Session started for user=\(_uid) set=\(Int(_setId)) at \(ISO8601DateFormatter().string(from: Date()))")
                        }
                    }
                }
            }

            let _loaded = MarkupParser.loadFlashcardsWithMarkupAndMedia(fileURL: _setURL)
            
            // convert tuples to Flashcard objects for adaptive selection
            // Note: We convert AttributedString to plain String since AdaptiveCardSelector
            // uses plainTerm/plainDefinition for matching (which strip markup anyway)
            let _flashcardsForSelection = _loaded.map { tuple in
                Flashcard(
                    term: String(tuple.term.characters),
                    definition: String(tuple.definition.characters),
                    termMediaPath: tuple.termMediaPath,
                    definitionMediaPath: tuple.definitionMediaPath
                )
            }
            
            // use adaptive selection to order cards if we have user/set data
            var _orderedCards = _loaded
            if let _uid = self.sessionUserId, let _setId = self.sessionSetId, _setId != 0
            {
                let _flashcardIdMapping = AdaptiveCardSelector.createFlashcardIdMapping(
                    userId: _uid,
                    setId: _setId,
                    flashcards: _flashcardsForSelection
                )
                let _sm2Snapshots = AdaptiveCardSelector.prefetchSM2Data(
                    userId: _uid,
                    setId: _setId
                )
                
                // select all cards but in adaptive order (most urgent first)
                let _selectedFlashcards = AdaptiveCardSelector.selectCards(
                    flashcards: _flashcardsForSelection,
                    flashcardIdMapping: _flashcardIdMapping,
                    sm2Snapshots: _sm2Snapshots,
                    count: _flashcardsForSelection.count,
                    targetDifficulty: 0.7
                )
                
                // create a mapping from Flashcard to original tuple for preserving formatting
                var _originalTuplesByContent: [String: (term: AttributedString, definition: AttributedString, termMediaPath: String?, definitionMediaPath: String?)] = [:]
                for _tuple in _loaded
                {
                    let _key = "\(String(_tuple.term.characters))|\(String(_tuple.definition.characters))"
                    _originalTuplesByContent[_key] = _tuple
                }
                
                // convert selected Flashcard objects back to tuples, preserving original formatting
                _orderedCards = _selectedFlashcards.compactMap { flashcard in
                    let _key = "\(flashcard.plainTerm)|\(flashcard.plainDefinition)"
                    if let _original = _originalTuplesByContent[_key]
                    {
                        return _original
                    }
                    // fallback: create new AttributedString from plain text (no formatting)
                    return (
                        term: AttributedString(flashcard.term),
                        definition: AttributedString(flashcard.definition),
                        termMediaPath: flashcard.termMediaPath,
                        definitionMediaPath: flashcard.definitionMediaPath
                    )
                }
            }
            
            // collect all media paths for preloading
            var _allMediaPaths: [String] = []
            for _card in _orderedCards
            {
                if let _termPath = _card.termMediaPath, !_termPath.isEmpty
                {
                    _allMediaPaths.append(_termPath)
                }
                if let _defPath = _card.definitionMediaPath, !_defPath.isEmpty
                {
                    _allMediaPaths.append(_defPath)
                }
            }
            
            // preload all media
            MediaCache.shared.preloadMedia(paths: _allMediaPaths)
            
            DispatchQueue.main.async
            {
                self.cards = _orderedCards.map { ($0.term, $0.definition) }
                self.cardMedia = _orderedCards.map { ($0.termMediaPath, $0.definitionMediaPath) }
                
                self.selections = Array(repeating: nil, count: _loaded.count)
                self.sessionCommitted = false
                self.sessionScores = []
                self.sessionReviewedFlashcardIds = []
                self.showSummary = false
                self.summaryData = nil
                self.isLoading = false
                
                self.sessionStartTime = Date()
                self.questionStartTime = Date()
            }
        }
    }

    // MARK: - Markup parsing (for rendering)
    // parses saved lightweight markup into an attributed string for display
    private func parseSavedMarkup(_ s: String) -> AttributedString
    {
        return MarkupParser.parseSavedMarkup(
            s,
            defaultFontSize: 28,
            defaultFontWeight: .regular,
            defaultTextColor: AppColors.primaryText
        )
    }

    // MARK: - Markup stripping
    // strips markup tags from text used for database lookups and equality
    private func stripped(_ s: String) -> String
    {
        return MarkupParser.stripMarkup(s)
    }

}
