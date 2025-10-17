import SwiftUI
import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct FlashcardReview: View
{
    let set: FlashcardSet
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    @State private var cards: [(term: AttributedString, definition: AttributedString)] = []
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

    @State private var sessionScores: [Score] = []
    @State private var sessionReviewedFlashcardIds: [Int] = []
    @State private var showSummary: Bool = false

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
    private var isCurrentCardSelected: Bool
    {
        selections.indices.contains(currentIndex) && selections[currentIndex] != nil
    }

    var body: some View
    {
        ZStack
        {
            AppColors.background
                .ignoresSafeArea()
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
        }
        .onAppear { loadCards() }
        .onChange(of: set.id) { _, _ in loadCards() }
        .sheet(isPresented: $showSummary)
        {
            summarySheetView
        }
        .onDisappear
        {
            if sessionStarted, !sessionEnded, let _uid = sessionUserId, let _sid = sessionSetId
            {
                GameSessionTracker.shared.endSession(
                    userId: _uid,
                    setId: _sid,
                    mode: .flashcard
                )
                sessionEnded = true
            }
        }
    }

    // MARK: - Top Bar
    private var topBar: some View
    {
        HStack(spacing: 12)
        {
            Button(action: { if let onBack { onBack() } else { dismiss() } })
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
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.clear)
                            .glassEffect(.regular, in: .rect(cornerRadius: 10))
                    )
            }
        }
    }

    // MARK: - Card Area
    private var cardArea: some View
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
            Group
            {
                if isLoading
                {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(AppColors.primaryText)
                }
                else if let _card = currentCard
                {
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
                    .padding(.vertical, 40)
                    .scaleEffect(showingFront ? 1.0 : 0.985)
                    .animation(
                        .spring(response: 0.35, dampingFraction: 0.85),
                        value: showingFront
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
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(AppColors.inputBackground)
                            .glassEffect(.regular, in: .rect(cornerRadius: 8))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(AppColors.scoreButtonBorder, lineWidth: 1)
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
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85))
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
    private var controls: some View
    {
        HStack(spacing: 18)
        {
            Button(action: prevCard)
            {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards || currentIndex == 0)
            .opacity(!hasCards || currentIndex == 0 ? 0.5 : 1.0)
            .keyboardShortcut(.leftArrow, modifiers: [])

            Button(action: flip)
            {
                Image(systemName: "arrow.2.circlepath")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards)
            .opacity(!hasCards ? 0.5 : 1.0)
            .keyboardShortcut(.space, modifiers: [])

            Button(action: nextCard)
            {
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(
                !hasCards || currentIndex >= cards.count - 1 || !isCurrentCardSelected
            )
            .opacity(
                !hasCards || currentIndex >= cards.count - 1 || !isCurrentCardSelected
                ? 0.5
                : 1.0
            )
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
    }
    
    // MARK: - Progress Controls (SM-2 Ratings)
    private var progressButtons: some View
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
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.clear)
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
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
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
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.clear)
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
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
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
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.clear)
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
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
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
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.clear)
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
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .opacity((_anySelected && _selectedScore != .blackout) ? AppColors.disabledButtonOpacity : 1.0)
        }
        .padding(.top, 4)
    }

    // MARK: - Summary Sheet
    @ViewBuilder
    private var summarySheetView: some View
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
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppColors.strongBorderColor, lineWidth: 1)
        )
        .padding()
        .background(
            AppColors.background
                .ignoresSafeArea()
        )
    }

    // MARK: - Actions
    // flips the current card
    private func flip()
    {
        guard hasCards else { return }
        showingFront.toggle()
    }

    // moves to the previous card if possible
    private func prevCard()
    {
        guard hasCards else { return }
        if currentIndex > 0
        {
            currentIndex -= 1
            showingFront = true
        }
    }

    // moves to the next card if possible
    private func nextCard()
    {
        guard hasCards else { return }
        if currentIndex < cards.count - 1
        {
            currentIndex += 1
            showingFront = true
        }
    }

    // MARK: - Progress Update
    // updates quick counters for a flashcard after a basic correct/incorrect rating
    private func updateProgress(
        for flashcard: (term: String, definition: String),
        quality: Int
    )
    {
        guard hasCards else { return }
        guard let _username = UserSession.currentUsername else { return }
        let _plainTerm = stripped(flashcard.term)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let _plainDef = stripped(flashcard.definition)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !_plainTerm.isEmpty, !_plainDef.isEmpty else { return }
        let _root = DatabaseManager.userFolderURL(username: _username)
        guard let _setURL = AllDecksActions.findSetFileURL(named: set.name, under: _root) else { return }

        DispatchQueue.global(qos: .userInitiated).async
        {
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
            var _db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return }
            defer { if let _db { sqlite3_close(_db) } }
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

            // resolve user id
            guard let _userId = dbUserId(for: _username, db: _db) else { return }
            var _setId: Int64 = 0
            var _stmt: OpaquePointer?
            let _setSQL = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
            if sqlite3_prepare_v2(_db, _setSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_userId))
                sqlite3_bind_text(_stmt, 2, (_setURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _setId = sqlite3_column_int64(_stmt, 0)
                }
                sqlite3_finalize(_stmt)
            }
            guard _setId != 0 else { return }

            var _flashcardId: Int64 = 0
            let _findFlashSQL = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
            if sqlite3_prepare_v2(_db, _findFlashSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _setId)
                sqlite3_bind_text(_stmt, 2, (_plainTerm as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(_stmt, 3, (_plainDef as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _flashcardId = sqlite3_column_int64(_stmt, 0)
                }
                sqlite3_finalize(_stmt)
            }
            if _flashcardId == 0
            {
                let _nextFlashId = DatabaseManager.nextAvailableId(db: _db, table: "flashcards") ?? 1
                let _insFlash = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
                if sqlite3_prepare_v2(_db, _insFlash, -1, &_stmt, nil) == SQLITE_OK
                {
                    sqlite3_bind_int64(_stmt, 1, _nextFlashId)
                    sqlite3_bind_int64(_stmt, 2, _setId)
                    sqlite3_bind_text(_stmt, 3, (_plainTerm as NSString).utf8String, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(_stmt, 4, (_plainDef as NSString).utf8String, -1, SQLITE_TRANSIENT)
                    if sqlite3_step(_stmt) == SQLITE_DONE
                    {
                        _flashcardId = _nextFlashId
                    }
                    sqlite3_finalize(_stmt)
                }
            }
            guard _flashcardId != 0 else { return }

            var _progressId: Int64 = 0
            var _totalAttempts: Int64 = 0
            var _correctAttempts: Int64 = 0
            var _streak: Int64 = 0
            let _findProg = "SELECT id, total_attempts, correct_attempts, streak FROM user_flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
            if sqlite3_prepare_v2(_db, _findProg, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_userId))
                sqlite3_bind_int64(_stmt, 2, _flashcardId)
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _progressId = sqlite3_column_int64(_stmt, 0)
                    _totalAttempts = sqlite3_column_int64(_stmt, 1)
                    _correctAttempts = sqlite3_column_int64(_stmt, 2)
                    _streak = sqlite3_column_int64(_stmt, 3)
                }
                sqlite3_finalize(_stmt)
            }
            if _progressId == 0
            {
                let _nextProgId = DatabaseManager.nextAvailableId(db: _db, table: "user_flashcard_progress") ?? 1
                let _insProg = "INSERT INTO user_flashcard_progress (id, user_id, flashcard_id, total_attempts, correct_attempts, streak, last_reviewed_at) VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'));"
                if sqlite3_prepare_v2(_db, _insProg, -1, &_stmt, nil) == SQLITE_OK
                {
                    sqlite3_bind_int64(_stmt, 1, _nextProgId)
                    sqlite3_bind_int64(_stmt, 2, sqlite3_int64(_userId))
                    sqlite3_bind_int64(_stmt, 3, _flashcardId)
                    sqlite3_bind_int64(_stmt, 4, 0)
                    sqlite3_bind_int64(_stmt, 5, 0)
                    sqlite3_bind_int64(_stmt, 6, 0)
                    _ = sqlite3_step(_stmt)
                    sqlite3_finalize(_stmt)
                    if sqlite3_prepare_v2(_db, _findProg, -1, &_stmt, nil) == SQLITE_OK
                    {
                        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_userId))
                        sqlite3_bind_int64(_stmt, 2, _flashcardId)
                        if sqlite3_step(_stmt) == SQLITE_ROW
                        {
                            _progressId = sqlite3_column_int64(_stmt, 0)
                            _totalAttempts = sqlite3_column_int64(_stmt, 1)
                            _correctAttempts = sqlite3_column_int64(_stmt, 2)
                            _streak = sqlite3_column_int64(_stmt, 3)
                        }
                        sqlite3_finalize(_stmt)
                    }
                }
            }
            guard _progressId != 0 else { return }

            let _newTotal = _totalAttempts + 1
            let _newCorrect = _correctAttempts + (quality == 1 ? 1 : 0)
            let _newStreak = (quality == 1) ? (_streak + 1) : 0

            let _upd = "UPDATE user_flashcard_progress SET total_attempts=?, correct_attempts=?, streak=?, last_reviewed_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
            if sqlite3_prepare_v2(_db, _upd, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _newTotal)
                sqlite3_bind_int64(_stmt, 2, _newCorrect)
                sqlite3_bind_int64(_stmt, 3, _newStreak)
                sqlite3_bind_int64(_stmt, 4, _progressId)
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }

            let _sel = "SELECT user_id, flashcard_id, total_attempts, correct_attempts, streak, last_reviewed_at FROM user_flashcard_progress WHERE id=?;"
            if sqlite3_prepare_v2(_db, _sel, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _progressId)
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    let _uid = sqlite3_column_int64(_stmt, 0)
                    let _fid = sqlite3_column_int64(_stmt, 1)
                    let _ta = sqlite3_column_int64(_stmt, 2)
                    let _ca = sqlite3_column_int64(_stmt, 3)
                    let _st = sqlite3_column_int64(_stmt, 4)
                    let _lra = sqlite3_column_text(_stmt, 5).flatMap { String(cString: $0) } ?? ""
                    print(
                        "[FlashcardReview] Progress updated — user_id=\(_uid), flashcard_id=\(_fid), total_attempts=\(_ta), correct_attempts=\(_ca), streak=\(_st), last_reviewed_at=\(_lra)"
                    )
                }
                sqlite3_finalize(_stmt)
            }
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
        guard hasCards else { return }
        if selections.count != cards.count 
        { 
            selections = Array(repeating: nil, count: cards.count) 
        }
        guard selections.indices.contains(currentIndex) else { return }
        selections[currentIndex] = score
        if !sessionCommitted && selections.allSatisfy({ $0 != nil })
        {
            commitSession()
        }
    }

    // commits the session results to the database using SM-2 scheduling
    private func commitSession()
    {
        guard hasCards else { return }
        guard let _username = UserSession.currentUsername else { return }
        let _root = DatabaseManager.userFolderURL(username: _username)
        guard let _setURL = AllDecksActions.findSetFileURL(named: set.name, under: _root) else { return }
        sessionCommitted = true
        let _chosenScores: [Score] = selections.compactMap { $0 }
        DispatchQueue.global(qos: .userInitiated).async
        {
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
            var _db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return }
            defer { if let _db { sqlite3_close(_db) } }
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

            func _dbUserId(for _username: String, db: OpaquePointer?) -> Int?
            {
                let _sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
                var _stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else { return nil }
                defer { sqlite3_finalize(_stmt) }
                sqlite3_bind_text(_stmt, 1, (_username as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(_stmt) == SQLITE_ROW { return Int(sqlite3_column_int64(_stmt, 0)) }
                return nil
            }
            guard let _userId = _dbUserId(for: _username, db: _db) else { return }

            var _setId: Int64 = 0
            var _stmt: OpaquePointer?
            let _setSQL = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
            if sqlite3_prepare_v2(_db, _setSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_userId))
                sqlite3_bind_text(_stmt, 2, (_setURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(_stmt) == SQLITE_ROW { _setId = sqlite3_column_int64(_stmt, 0) }
                sqlite3_finalize(_stmt)
            }
            guard _setId != 0 else { return }

            let _scheduler = SM2Scheduler()
            for (_index, _pair) in cards.enumerated()
            {
                guard _index < selections.count, let _score = selections[_index] else { continue }
                let _plainTerm = String(_pair.term.characters)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let _plainDef = String(_pair.definition.characters)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if _plainTerm.isEmpty || _plainDef.isEmpty { continue }
                var _flashcardId: Int64 = 0
                let _findFlashSQL = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
                if sqlite3_prepare_v2(_db, _findFlashSQL, -1, &_stmt, nil) == SQLITE_OK
                {
                    sqlite3_bind_int64(_stmt, 1, _setId)
                    sqlite3_bind_text(_stmt, 2, (_plainTerm as NSString).utf8String, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(_stmt, 3, (_plainDef as NSString).utf8String, -1, SQLITE_TRANSIENT)
                    if sqlite3_step(_stmt) == SQLITE_ROW { _flashcardId = sqlite3_column_int64(_stmt, 0) }
                    sqlite3_finalize(_stmt)
                }
                if _flashcardId == 0
                {
                    let _nextFlashId = DatabaseManager.nextAvailableId(db: _db, table: "flashcards") ?? 1
                    let _insFlash = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
                    if sqlite3_prepare_v2(_db, _insFlash, -1, &_stmt, nil) == SQLITE_OK
                    {
                        sqlite3_bind_int64(_stmt, 1, _nextFlashId)
                        sqlite3_bind_int64(_stmt, 2, _setId)
                        sqlite3_bind_text(_stmt, 3, (_plainTerm as NSString).utf8String, -1, SQLITE_TRANSIENT)
                        sqlite3_bind_text(_stmt, 4, (_plainDef as NSString).utf8String, -1, SQLITE_TRANSIENT)
                        if sqlite3_step(_stmt) == SQLITE_DONE { _flashcardId = _nextFlashId }
                        sqlite3_finalize(_stmt)
                    }
                }
                if _flashcardId != 0
                {
                    _scheduler.updateProgress(
                        for: Int(_flashcardId),
                        userId: _userId,
                        evaluation: Evaluation(score: _score)
                    )
                }
            }

            GameSessionTracker.shared.endSession(
                userId: _userId,
                setId: Int(_setId),
                mode: .flashcard
            )

            DispatchQueue.main.async
            {
                self.sessionScores = _chosenScores
                self.sessionEnded = true
            }
            self.computeAndPresentSummary(userId: _userId, setId: Int(_setId))
        }
    }

    // MARK: - Summary Computation
    // computes and presents the session summary values from the database
    private func computeAndPresentSummary(userId: Int, setId: Int)
    {
        var _totalReviewed: Int = 0
        var _correctReviewed: Int = 0
        var _avgDifficulty: Double = 0.0
        var _tomorrowCount: Int = 0

        do { _ = try DatabaseManager.ensureDatabaseExists() }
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
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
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
        defer { if let _db { sqlite3_close(_db) } }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        var _stmt: OpaquePointer?
        let _aggSQL = "SELECT total_attempts, correct_attempts, avg_difficulty FROM user_set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        if sqlite3_prepare_v2(_db, _aggSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _totalReviewed = Int(sqlite3_column_int64(_stmt, 0))
                _correctReviewed = Int(sqlite3_column_int64(_stmt, 1))
                _avgDifficulty = sqlite3_column_double(_stmt, 2)
            }
            sqlite3_finalize(_stmt)
        }

        let _tomorrowSQL =
        """
        SELECT COUNT(*)
        FROM user_flashcard_progress p
        JOIN flashcards f ON f.id = p.flashcard_id
        WHERE p.user_id=? AND f.set_id=? AND date(p.next_due_at) = date('now','+1 day');
        """
        if sqlite3_prepare_v2(_db, _tomorrowSQL, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _tomorrowCount = Int(sqlite3_column_int64(_stmt, 0))
            }
            sqlite3_finalize(_stmt)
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

    // helper: get user id
    private func dbUserId(for username: String, db: OpaquePointer?) -> Int?
    {
        let _sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(_stmt) }
        sqlite3_bind_text(_stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            return Int(sqlite3_column_int64(_stmt, 0))
        }
        return nil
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

        guard let _username = UserSession.currentUsername else
        {
            isLoading = false
            return
        }
        let _root = DatabaseManager.userFolderURL(username: _username)
        guard let _setURL = AllDecksActions.findSetFileURL(named: set.name, under: _root) else
        {
            isLoading = false
            return
        }
        DispatchQueue.global(qos: .userInitiated).async
        {
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch { }
            var _db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
            {
                defer { if let _db { sqlite3_close(_db) } }
                _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
                if let _uid = dbUserId(for: _username, db: _db)
                {
                    var _setId: Int64 = 0
                    var _stmt: OpaquePointer?
                    let _setSQL = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
                    if sqlite3_prepare_v2(_db, _setSQL, -1, &_stmt, nil) == SQLITE_OK
                    {
                        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_uid))
                        sqlite3_bind_text(_stmt, 2, (_setURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
                        if sqlite3_step(_stmt) == SQLITE_ROW
                        {
                            _setId = sqlite3_column_int64(_stmt, 0)
                        }
                        sqlite3_finalize(_stmt)
                    }
                    if _setId != 0 && self.isReviewMode && !self.sessionStarted
                    {
                        GameSessionTracker.shared.startSession(
                            userId: _uid,
                            setId: Int(_setId),
                            mode: .flashcard
                        )
                        DispatchQueue.main.async
                        {
                            self.sessionStarted = true
                            self.sessionUserId = _uid
                            self.sessionSetId = Int(_setId)
                            self.sessionEnded = false
                        }
                    }
                }
            }

            var _loaded: [(AttributedString, AttributedString)] = []
            if let _data = try? Data(contentsOf: _setURL),
               let _obj = try? JSONSerialization.jsonObject(with: _data, options: []),
               let _dict = _obj as? [String: Any],
               let _arr = _dict["cards"] as? [[String: Any]]
            {
                for _c in _arr
                {
                    let _rawT = (_c["term"] as? String) ?? ""
                    let _rawD = (_c["definition"] as? String) ?? ""
                    let _tAttr = self.parseSavedMarkup(_rawT)
                    let _dAttr = self.parseSavedMarkup(_rawD)
                    let _tPlain = String(_tAttr.characters)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    let _dPlain = String(_dAttr.characters)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if !_tPlain.isEmpty, !_dPlain.isEmpty
                    {
                        _loaded.append((_tAttr, _dAttr))
                    }
                }
            }
            DispatchQueue.main.async
            {
                self.cards = _loaded
                self.selections = Array(repeating: nil, count: _loaded.count)
                self.sessionCommitted = false
                self.sessionScores = []
                self.sessionReviewedFlashcardIds = []
                self.showSummary = false
                self.summaryData = nil
                self.isLoading = false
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

#Preview
{
    FlashcardReview(set: FlashcardSet(name: "Sample Set"))
}
