import SwiftUI
import Foundation
import SQLite3
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct FlashcardReview: View {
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

    private struct SessionSummary {
        let totalReviewed: Int
        let percentCorrect: Double
        let averageDifficulty: Double
        let scheduledTomorrow: Int
    }
    @State private var summaryData: SessionSummary? = nil

    private var hasCards: Bool { !cards.isEmpty }
    private var currentCard: (AttributedString, AttributedString)? {
        guard hasCards, cards.indices.contains(currentIndex) else { return nil }
        return cards[currentIndex]
    }
    private var isCurrentCardSelected: Bool {
        selections.indices.contains(currentIndex) && selections[currentIndex] != nil
    }

    var body: some View {
        ZStack {
            (AppColors.background as Color? ?? Color.black.opacity(0.95)).ignoresSafeArea()
            VStack(spacing: 18) {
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
        .sheet(isPresented: $showSummary) {
            summarySheetView
        }
        .onDisappear {
            if sessionStarted, !sessionEnded, let uid = sessionUserId, let sid = sessionSetId {
                GameSessionTracker.shared.endSession(userId: uid, setId: sid, mode: .flashcard)
                sessionEnded = true
            }
        }
    }

    // MARK: - Top Bar
    private var topBar: some View {
        HStack(spacing: 12) {
            Button(action: { if let onBack { onBack() } else { dismiss() } }) {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            Text(set.name)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(.white)
            Spacer()
            if hasCards {
                Text("\(currentIndex + 1) / \(cards.count)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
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
    private var cardArea: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.white.opacity(0.10), lineWidth: 1)
                )
            Group {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(.white)
                } else if let card = currentCard {
                    ZStack {
                        // Front side
                        Text(card.0)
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
                        // Back side
                        Text(card.1)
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
                    .animation(.spring(response: 0.35, dampingFraction: 0.85), value: showingFront)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "rectangle.stack")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(Color.white.opacity(0.85))
                        Text("No cards in this set")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.9))
                    }
                }
            }
        }
        .overlay(alignment: .topLeading) {
            if hasCards {
                Text(showingFront ? "Term" : "Definition")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.9))
                    .padding(.vertical, 4)
                    .padding(.horizontal, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.white.opacity(0.08))
                            .glassEffect(.regular, in: .rect(cornerRadius: 8))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.white.opacity(0.15), lineWidth: 1)
                    )
                    .padding(12)
                    .accessibilityLabel(showingFront ? "Term side" : "Definition side")
            }
        }
        .frame(maxWidth: 820)
        .frame(height: 420)
        .shadow(color: Color.black.opacity(0.25), radius: 20, x: 0, y: 12)
        .scaleEffect(hoveringCard ? 1.02 : 1.0)
        .onHover { inside in
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                hoveringCard = inside
            }
        }
        .offset(x: dragOffset)
        .rotationEffect(.degrees(Double(dragOffset) / 30))
        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: dragOffset)
        .gesture(
            DragGesture(minimumDistance: 8)
                .updating($dragOffset) { value, state, _ in
                    state = value.translation.width
                }
                .onEnded { value in
                    if value.translation.width > 120 {
                        prevCard()
                    } else if value.translation.width < -120 {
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
    private var controls: some View {
        HStack(spacing: 18) {
            Button(action: prevCard) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards || currentIndex == 0)
            .opacity(!hasCards || currentIndex == 0 ? 0.5 : 1.0)
            .keyboardShortcut(.leftArrow, modifiers: [])

            Button(action: flip) {
                Image(systemName: "arrow.2.circlepath")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards)
            .opacity(!hasCards ? 0.5 : 1.0)
            .keyboardShortcut(.space, modifiers: [])

            Button(action: nextCard) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards || currentIndex >= cards.count - 1 || !isCurrentCardSelected)
            .opacity(!hasCards || currentIndex >= cards.count - 1 || !isCurrentCardSelected ? 0.5 : 1.0)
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
    private var progressButtons: some View {
        let anySelected = selections.indices.contains(currentIndex) && selections[currentIndex] != nil
        let selectedScore = selections.indices.contains(currentIndex) ? selections[currentIndex] : nil

        return HStack(spacing: 12) {
            // Easy → .perfect
            Button(action: { selectScore(.perfect) }) {
                HStack(spacing: 8) {
                    Image(systemName: "hand.thumbsup.fill")
                    Text("Easy")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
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
                            Color.green.opacity(
                                (selectedScore == .perfect) ? 0.95 : (anySelected ? 0.25 : 0.55)
                            )
                        ),
                        in: .rect(cornerRadius: 14)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .opacity((anySelected && selectedScore != .perfect) ? 0.6 : 1.0)

            // Medium → .good
            Button(action: { selectScore(.good) }) {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                    Text("Medium")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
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
                            Color.blue.opacity(
                                (selectedScore == .good) ? 0.95 : (anySelected ? 0.25 : 0.55)
                            )
                        ),
                        in: .rect(cornerRadius: 14)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .opacity((anySelected && selectedScore != .good) ? 0.6 : 1.0)

            // Hard → .hard
            Button(action: { selectScore(.hard) }) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.circle.fill")
                    Text("Hard")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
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
                            Color.orange.opacity(
                                (selectedScore == .hard) ? 0.95 : (anySelected ? 0.25 : 0.55)
                            )
                        ),
                        in: .rect(cornerRadius: 14)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .opacity((anySelected && selectedScore != .hard) ? 0.6 : 1.0)

            // Forgot → .blackout
            Button(action: { selectScore(.blackout) }) {
                HStack(spacing: 8) {
                    Image(systemName: "xmark.circle.fill")
                    Text("Forgot")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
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
                            Color.red.opacity(
                                (selectedScore == .blackout) ? 0.95 : (anySelected ? 0.25 : 0.55)
                            )
                        ),
                        in: .rect(cornerRadius: 14)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .opacity((anySelected && selectedScore != .blackout) ? 0.6 : 1.0)
        }
        .padding(.top, 4)
    }

    // MARK: - Summary Sheet
    @ViewBuilder
    private var summarySheetView: some View {
        let total = summaryData?.totalReviewed ?? sessionScores.count
        let percent = summaryData?.percentCorrect ?? 0
        let avg = summaryData?.averageDifficulty ?? 0
        let tomorrow = summaryData?.scheduledTomorrow ?? 0
        VStack(spacing: 12) {
            Text("Review Summary")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
            HStack { Text("Total cards reviewed").foregroundStyle(.white.opacity(0.85)); Spacer(); Text("\(total)").foregroundStyle(.white) }
            HStack { Text("% correct").foregroundStyle(.white.opacity(0.85)); Spacer(); Text(String(format: "%.0f%%", percent * 100)).foregroundStyle(.white) }
            HStack {
                Text("Average difficulty").foregroundStyle(.white.opacity(0.85))
                Spacer()
                Text(DifficultyLabeler.label(forAverage: avg))
                    .foregroundStyle(.white)
            }
            HStack { Text("Scheduled for tomorrow").foregroundStyle(.white.opacity(0.85)); Spacer(); Text("\(tomorrow)").foregroundStyle(.white) }
            Button("Done") {
                showSummary = false
                // Navigate back to AllDecksView after closing the summary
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
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .padding()
        .background((AppColors.background as Color? ?? Color.black.opacity(0.95)).ignoresSafeArea())
    }

    // MARK: - Actions
    private func flip() {
        guard hasCards else { return }
        showingFront.toggle()
    }

    private func prevCard() {
        guard hasCards else { return }
        if currentIndex > 0 {
            currentIndex -= 1
            showingFront = true
        }
    }

    private func nextCard() {
        guard hasCards else { return }
        if currentIndex < cards.count - 1 {
            currentIndex += 1
            showingFront = true
        }
    }

    // MARK: - Progress Update
    private func updateProgress(for flashcard: (term: String, definition: String), quality: Int) {
        guard hasCards else { return }
        guard let username = UserSession.currentUsername else { return }
        let plainTerm = stripped(flashcard.term).trimmingCharacters(in: .whitespacesAndNewlines)
        let plainDef = stripped(flashcard.definition).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !plainTerm.isEmpty, !plainDef.isEmpty else { return }
        let root = DatabaseManager.userFolderURL(username: username)
        guard let setURL = AllDecksActions.findSetFileURL(named: set.name, under: root) else { return }

        DispatchQueue.global(qos: .userInitiated).async {
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
            defer { if let db { sqlite3_close(db) } }
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

            // Resolve user id
            guard let userId = dbUserId(for: username, db: db) else { return }
            // Resolve set id by file path and user
            var setId: Int64 = 0
            var stmt: OpaquePointer?
            let setSQL = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
            if sqlite3_prepare_v2(db, setSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_text(stmt, 2, (setURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(stmt) == SQLITE_ROW {
                    setId = sqlite3_column_int64(stmt, 0)
                }
                sqlite3_finalize(stmt)
            }
            guard setId != 0 else { return }

            // Resolve or insert flashcard id by plain term/definition under set
            var flashcardId: Int64 = 0
            let findFlashSQL = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
            if sqlite3_prepare_v2(db, findFlashSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, setId)
                sqlite3_bind_text(stmt, 2, (plainTerm as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 3, (plainDef as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(stmt) == SQLITE_ROW {
                    flashcardId = sqlite3_column_int64(stmt, 0)
                }
                sqlite3_finalize(stmt)
            }
            if flashcardId == 0 {
                let nextFlashId = DatabaseManager.nextAvailableId(db: db, table: "flashcards") ?? 1
                let insFlash = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
                if sqlite3_prepare_v2(db, insFlash, -1, &stmt, nil) == SQLITE_OK {
                    sqlite3_bind_int64(stmt, 1, nextFlashId)
                    sqlite3_bind_int64(stmt, 2, setId)
                    sqlite3_bind_text(stmt, 3, (plainTerm as NSString).utf8String, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(stmt, 4, (plainDef as NSString).utf8String, -1, SQLITE_TRANSIENT)
                    if sqlite3_step(stmt) == SQLITE_DONE {
                        flashcardId = nextFlashId
                    }
                    sqlite3_finalize(stmt)
                }
            }
            guard flashcardId != 0 else { return }

            // Fetch or create progress row
            var progressId: Int64 = 0
            var totalAttempts: Int64 = 0
            var correctAttempts: Int64 = 0
            var streak: Int64 = 0
            let findProg = "SELECT id, total_attempts, correct_attempts, streak FROM user_flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
            if sqlite3_prepare_v2(db, findProg, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(stmt, 2, flashcardId)
                if sqlite3_step(stmt) == SQLITE_ROW {
                    progressId = sqlite3_column_int64(stmt, 0)
                    totalAttempts = sqlite3_column_int64(stmt, 1)
                    correctAttempts = sqlite3_column_int64(stmt, 2)
                    streak = sqlite3_column_int64(stmt, 3)
                }
                sqlite3_finalize(stmt)
            }
            if progressId == 0 {
                let nextProgId = DatabaseManager.nextAvailableId(db: db, table: "user_flashcard_progress") ?? 1
                let insProg = "INSERT INTO user_flashcard_progress (id, user_id, flashcard_id, total_attempts, correct_attempts, streak, last_reviewed_at) VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'));"
                if sqlite3_prepare_v2(db, insProg, -1, &stmt, nil) == SQLITE_OK {
                    sqlite3_bind_int64(stmt, 1, nextProgId)
                    sqlite3_bind_int64(stmt, 2, sqlite3_int64(userId))
                    sqlite3_bind_int64(stmt, 3, flashcardId)
                    sqlite3_bind_int64(stmt, 4, 0)
                    sqlite3_bind_int64(stmt, 5, 0)
                    sqlite3_bind_int64(stmt, 6, 0)
                    _ = sqlite3_step(stmt)
                    sqlite3_finalize(stmt)
                    // Re-fetch to get current counters
                    if sqlite3_prepare_v2(db, findProg, -1, &stmt, nil) == SQLITE_OK {
                        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
                        sqlite3_bind_int64(stmt, 2, flashcardId)
                        if sqlite3_step(stmt) == SQLITE_ROW {
                            progressId = sqlite3_column_int64(stmt, 0)
                            totalAttempts = sqlite3_column_int64(stmt, 1)
                            correctAttempts = sqlite3_column_int64(stmt, 2)
                            streak = sqlite3_column_int64(stmt, 3)
                        }
                        sqlite3_finalize(stmt)
                    }
                }
            }
            guard progressId != 0 else { return }

            // Compute new counters
            let newTotal = totalAttempts + 1
            let newCorrect = correctAttempts + (quality == 1 ? 1 : 0)
            let newStreak = (quality == 1) ? (streak + 1) : 0

            // Update row
            let upd = "UPDATE user_flashcard_progress SET total_attempts=?, correct_attempts=?, streak=?, last_reviewed_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
            if sqlite3_prepare_v2(db, upd, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, newTotal)
                sqlite3_bind_int64(stmt, 2, newCorrect)
                sqlite3_bind_int64(stmt, 3, newStreak)
                sqlite3_bind_int64(stmt, 4, progressId)
                _ = sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }

            // Print updated row for debug
            let sel = "SELECT user_id, flashcard_id, total_attempts, correct_attempts, streak, last_reviewed_at FROM user_flashcard_progress WHERE id=?;"
            if sqlite3_prepare_v2(db, sel, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, progressId)
                if sqlite3_step(stmt) == SQLITE_ROW {
                    let uid = sqlite3_column_int64(stmt, 0)
                    let fid = sqlite3_column_int64(stmt, 1)
                    let ta = sqlite3_column_int64(stmt, 2)
                    let ca = sqlite3_column_int64(stmt, 3)
                    let st = sqlite3_column_int64(stmt, 4)
                    let lra = sqlite3_column_text(stmt, 5).flatMap { String(cString: $0) } ?? ""
                    print("[FlashcardReview] Progress updated — user_id=\(uid), flashcard_id=\(fid), total_attempts=\(ta), correct_attempts=\(ca), streak=\(st), last_reviewed_at=\(lra)")
                }
                sqlite3_finalize(stmt)
            }
        }
    }

    // MARK: - SM-2 Rating Flow
    private func rateCurrentCard(score: Score) {
        selectScore(score)
    }

    private func selectScore(_ score: Score) {
        guard hasCards else { return }
        if selections.count != cards.count { selections = Array(repeating: nil, count: cards.count) }
        guard selections.indices.contains(currentIndex) else { return }
        selections[currentIndex] = score
        // If every card has a selection and we haven't committed yet, commit now
        if !sessionCommitted && selections.allSatisfy({ $0 != nil }) {
            commitSession()
        }
    }

    private func commitSession() {
        guard hasCards else { return }
        guard let username = UserSession.currentUsername else { return }
        let root = DatabaseManager.userFolderURL(username: username)
        guard let setURL = AllDecksActions.findSetFileURL(named: set.name, under: root) else { return }
        sessionCommitted = true
        let chosenScores: [Score] = selections.compactMap { $0 }
        DispatchQueue.global(qos: .userInitiated).async {
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
            defer { if let db { sqlite3_close(db) } }
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

            // Resolve user id
            func dbUserId(for username: String, db: OpaquePointer?) -> Int? {
                let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
                defer { sqlite3_finalize(stmt) }
                sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(stmt) == SQLITE_ROW { return Int(sqlite3_column_int64(stmt, 0)) }
                return nil
            }
            guard let userId = dbUserId(for: username, db: db) else { return }

            // Resolve set id
            var setId: Int64 = 0
            var stmt: OpaquePointer?
            let setSQL = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
            if sqlite3_prepare_v2(db, setSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_text(stmt, 2, (setURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(stmt) == SQLITE_ROW { setId = sqlite3_column_int64(stmt, 0) }
                sqlite3_finalize(stmt)
            }
            guard setId != 0 else { return }

            // For each card, resolve/insert flashcard id and apply SM-2 update using selected score
            let scheduler = SM2Scheduler()
            for (index, pair) in cards.enumerated() {
                guard index < selections.count, let score = selections[index] else { continue }
                let plainTerm = String(pair.term.characters).trimmingCharacters(in: .whitespacesAndNewlines)
                let plainDef = String(pair.definition.characters).trimmingCharacters(in: .whitespacesAndNewlines)
                if plainTerm.isEmpty || plainDef.isEmpty { continue }
                var flashcardId: Int64 = 0
                let findFlashSQL = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
                if sqlite3_prepare_v2(db, findFlashSQL, -1, &stmt, nil) == SQLITE_OK {
                    sqlite3_bind_int64(stmt, 1, setId)
                    sqlite3_bind_text(stmt, 2, (plainTerm as NSString).utf8String, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(stmt, 3, (plainDef as NSString).utf8String, -1, SQLITE_TRANSIENT)
                    if sqlite3_step(stmt) == SQLITE_ROW { flashcardId = sqlite3_column_int64(stmt, 0) }
                    sqlite3_finalize(stmt)
                }
                if flashcardId == 0 {
                    let nextFlashId = DatabaseManager.nextAvailableId(db: db, table: "flashcards") ?? 1
                    let insFlash = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
                    if sqlite3_prepare_v2(db, insFlash, -1, &stmt, nil) == SQLITE_OK {
                        sqlite3_bind_int64(stmt, 1, nextFlashId)
                        sqlite3_bind_int64(stmt, 2, setId)
                        sqlite3_bind_text(stmt, 3, (plainTerm as NSString).utf8String, -1, SQLITE_TRANSIENT)
                        sqlite3_bind_text(stmt, 4, (plainDef as NSString).utf8String, -1, SQLITE_TRANSIENT)
                        if sqlite3_step(stmt) == SQLITE_DONE { flashcardId = nextFlashId }
                        sqlite3_finalize(stmt)
                    }
                }
                if flashcardId != 0 {
                    scheduler.updateProgress(for: Int(flashcardId), userId: userId, evaluation: Evaluation(score: score))
                }
            }

            // End the flashcard session now so time/count stats update alongside other fields
            GameSessionTracker.shared.endSession(userId: userId, setId: Int(setId), mode: .flashcard)

            // Update session scores and present summary
            DispatchQueue.main.async {
                self.sessionScores = chosenScores
                self.sessionEnded = true
            }
            self.computeAndPresentSummary(userId: userId, setId: Int(setId))
        }
    }

    // MARK: - Summary Computation
    private func computeAndPresentSummary(userId: Int, setId: Int) {
        // Pull aggregated values from user_set_progress after the session was committed
        var totalReviewed: Int = 0
        var correctReviewed: Int = 0
        var avgDifficulty: Double = 0.0
        var tomorrowCount: Int = 0

        do { _ = try DatabaseManager.ensureDatabaseExists() } catch {
            DispatchQueue.main.async {
                self.summaryData = SessionSummary(totalReviewed: 0, percentCorrect: 0.0, averageDifficulty: 0.0, scheduledTomorrow: 0)
                self.showSummary = true
            }
            return
        }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
            DispatchQueue.main.async {
                self.summaryData = SessionSummary(totalReviewed: 0, percentCorrect: 0.0, averageDifficulty: 0.0, scheduledTomorrow: 0)
                self.showSummary = true
            }
            return
        }
        defer { if let db { sqlite3_close(db) } }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        // Read set-level aggregates
        var stmt: OpaquePointer?
        let aggSQL = "SELECT total_attempts, correct_attempts, avg_difficulty FROM user_set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        if sqlite3_prepare_v2(db, aggSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(stmt) == SQLITE_ROW {
                totalReviewed = Int(sqlite3_column_int64(stmt, 0))
                correctReviewed = Int(sqlite3_column_int64(stmt, 1))
                avgDifficulty = sqlite3_column_double(stmt, 2)
            }
            sqlite3_finalize(stmt)
        }

        // How many are scheduled for tomorrow?
        let tomorrowSQL = """
        SELECT COUNT(*)
        FROM user_flashcard_progress p
        JOIN flashcards f ON f.id = p.flashcard_id
        WHERE p.user_id=? AND f.set_id=? AND date(p.next_due_at) = date('now','+1 day');
        """
        if sqlite3_prepare_v2(db, tomorrowSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            if sqlite3_step(stmt) == SQLITE_ROW {
                tomorrowCount = Int(sqlite3_column_int64(stmt, 0))
            }
            sqlite3_finalize(stmt)
        }

        let percent = totalReviewed > 0 ? (Double(correctReviewed) / Double(totalReviewed)) : 0.0


        DispatchQueue.main.async {
            self.summaryData = SessionSummary(totalReviewed: totalReviewed, percentCorrect: percent, averageDifficulty: avgDifficulty, scheduledTomorrow: tomorrowCount)
            self.showSummary = true
        }
    }

    // helper: get user id
    private func dbUserId(for username: String, db: OpaquePointer?) -> Int? {
        let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if sqlite3_step(stmt) == SQLITE_ROW {
            return Int(sqlite3_column_int64(stmt, 0))
        }
        return nil
    }

    // MARK: - Data Loading
    private func loadCards() {
        isLoading = true
        cards = []
        currentIndex = 0
        showingFront = true

        // Reset session state for a new review round
        sessionScores = []
        sessionReviewedFlashcardIds = []
        showSummary = false
        summaryData = nil

        guard let username = UserSession.currentUsername else {
            isLoading = false
            return
        }
        let root = DatabaseManager.userFolderURL(username: username)
        guard let setURL = AllDecksActions.findSetFileURL(named: set.name, under: root) else {
            isLoading = false
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            // Resolve user/set ids and start a session timer for Flashcard mode
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch { /* ignore */ }
            var db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK {
                defer { if let db { sqlite3_close(db) } }
                _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
                if let uid = dbUserId(for: username, db: db) {
                    var setId: Int64 = 0
                    var stmt: OpaquePointer?
                    let setSQL = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
                    if sqlite3_prepare_v2(db, setSQL, -1, &stmt, nil) == SQLITE_OK {
                        sqlite3_bind_int64(stmt, 1, sqlite3_int64(uid))
                        sqlite3_bind_text(stmt, 2, (setURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
                        if sqlite3_step(stmt) == SQLITE_ROW {
                            setId = sqlite3_column_int64(stmt, 0)
                        }
                        sqlite3_finalize(stmt)
                    }
                    if setId != 0 && self.isReviewMode && !self.sessionStarted {
                        GameSessionTracker.shared.startSession(userId: uid, setId: Int(setId), mode: .flashcard)
                        DispatchQueue.main.async {
                            self.sessionStarted = true
                            self.sessionUserId = uid
                            self.sessionSetId = Int(setId)
                            self.sessionEnded = false
                        }
                    }
                }
            }

            var loaded: [(AttributedString, AttributedString)] = []
            if let data = try? Data(contentsOf: setURL),
               let obj = try? JSONSerialization.jsonObject(with: data, options: []),
               let dict = obj as? [String: Any],
               let arr = dict["cards"] as? [[String: Any]] {
                for c in arr {
                    let rawT = (c["term"] as? String) ?? ""
                    let rawD = (c["definition"] as? String) ?? ""
                    let tAttr = self.parseSavedMarkup(rawT)
                    let dAttr = self.parseSavedMarkup(rawD)
                    let tPlain = String(tAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)
                    let dPlain = String(dAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !tPlain.isEmpty, !dPlain.isEmpty {
                        loaded.append((tAttr, dAttr))
                    }
                }
            }
            DispatchQueue.main.async {
                self.cards = loaded
                self.selections = Array(repeating: nil, count: loaded.count)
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
    private func parseSavedMarkup(_ s: String) -> AttributedString {
        struct FormatState {
            var bold = false
            var italic = false
            var underline = false
            var strike = false
            var highlight: Color? = nil
            var textColor: Color? = nil
            var sub = false
            var sup = false
        }
        func flush(_ buffer: inout String, into out: inout AttributedString, using state: FormatState) {
            guard !buffer.isEmpty else { return }
            var chunk = AttributedString(buffer)
            let range = chunk.startIndex..<chunk.endIndex
            var intent: InlinePresentationIntent = []
            if state.bold { intent.insert(.stronglyEmphasized) }
            if state.italic { intent.insert(.emphasized) }
            if !intent.isEmpty { chunk[range].inlinePresentationIntent = intent }
            if state.underline { chunk[range].underlineStyle = .single }
            if state.strike { chunk[range].strikethroughStyle = .single }
            if let h = state.highlight { chunk[range].backgroundColor = h }
            if let c = state.textColor { chunk[range].foregroundColor = c }
            if state.sub { chunk[range].baselineOffset = -3 }
            if state.sup { chunk[range].baselineOffset = 3 }
            out.append(chunk)
            buffer.removeAll(keepingCapacity: true)
        }
        func parseCSSColorName(_ name: Substring) -> Color? {
            switch name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "yellow": return .yellow
            case "green": return .green
            case "pink": return .pink
            case "blue": return .blue
            case "red": return .red
            case "orange": return .orange
            default: return nil
            }
        }
        var out = AttributedString("")
        var state = FormatState()
        let chars = Array(s)
        var i = 0
        var buffer = ""
        func hasPrefix(_ literal: String) -> Bool {
            guard i + literal.count <= chars.count else { return false }
            return String(chars[i..<(i + literal.count)]) == literal
        }
        func advance(_ n: Int) { i += n }
        while i < chars.count {
            if hasPrefix("\\*") { buffer.append("*"); advance(2); continue }
            if hasPrefix("\\~") { buffer.append("~"); advance(2); continue }
            if hasPrefix("&lt;") { buffer.append("<"); advance(4); continue }
            if hasPrefix("&gt;") { buffer.append(">"); advance(4); continue }
            if hasPrefix("**") { flush(&buffer, into: &out, using: state); state.bold.toggle(); advance(2); continue }
            if hasPrefix("~~") { flush(&buffer, into: &out, using: state); state.strike.toggle(); advance(2); continue }
            if hasPrefix("*") { flush(&buffer, into: &out, using: state); state.italic.toggle(); advance(1); continue }
            if hasPrefix("<u>") { flush(&buffer, into: &out, using: state); state.underline = true; advance(3); continue }
            if hasPrefix("</u>") { flush(&buffer, into: &out, using: state); state.underline = false; advance(4); continue }
            if hasPrefix("<mark") {
                let start = i
                var j = i
                while j < chars.count && chars[j] != ">" { j += 1 }
                if j < chars.count {
                    let tag = String(chars[start...j])
                    flush(&buffer, into: &out, using: state)
                    if let styleRange = tag.range(of: "style=\"background-color:") {
                        let after = tag[styleRange.upperBound...]
                        if let endQuote = after.firstIndex(of: "\"") {
                            let colorName = after[..<endQuote]
                            state.highlight = parseCSSColorName(colorName) ?? .yellow
                        } else {
                            state.highlight = .yellow
                        }
                    } else {
                        state.highlight = .yellow
                    }
                    i = j + 1
                    continue
                }
            }
            if hasPrefix("</mark>") { flush(&buffer, into: &out, using: state); state.highlight = nil; advance(7); continue }
            if hasPrefix("<sub>") { flush(&buffer, into: &out, using: state); state.sub = true; state.sup = false; advance(5); continue }
            if hasPrefix("</sub>") { flush(&buffer, into: &out, using: state); state.sub = false; advance(6); continue }
            if hasPrefix("<sup>") { flush(&buffer, into: &out, using: state); state.sup = true; state.sub = false; advance(5); continue }
            if hasPrefix("</sup>") { flush(&buffer, into: &out, using: state); state.sup = false; advance(6); continue }
            if hasPrefix("<span") {
                let start = i
                var j = i
                while j < chars.count && chars[j] != ">" { j += 1 }
                if j < chars.count {
                    let tag = String(chars[start...j])
                    if let styleRange = tag.range(of: "style=\"color:") {
                        let after = tag[styleRange.upperBound...]
                        if let endQuote = after.firstIndex(of: "\"") {
                            let colorName = after[..<endQuote]
                            flush(&buffer, into: &out, using: state)
                            state.textColor = parseCSSColorName(colorName)
                            i = j + 1
                            continue
                        }
                    } else if let bgRange = tag.range(of: "style=\"background-color:") {
                        let after = tag[bgRange.upperBound...]
                        if let endQuote = after.firstIndex(of: "\"") {
                            let colorName = after[..<endQuote]
                            flush(&buffer, into: &out, using: state)
                            state.highlight = parseCSSColorName(colorName)
                            i = j + 1
                            continue
                        }
                    }
                }
            }
            if hasPrefix("</span>") { flush(&buffer, into: &out, using: state); state.textColor = nil; state.highlight = nil; advance(7); continue }
            buffer.append(chars[i])
            advance(1)
        }
        flush(&buffer, into: &out, using: state)
        return applyReviewDefaults(out)
    }

    // MARK: - Markup stripping
    private func stripped(_ s: String) -> String {
        var out = s
        out = out.replacingOccurrences(of: "&lt;", with: "<")
        out = out.replacingOccurrences(of: "&gt;", with: ">")
        out = out.replacingOccurrences(of: "**", with: "")
        out = out.replacingOccurrences(of: "*", with: "")
        out = out.replacingOccurrences(of: "~~", with: "")
        let simpleTags = ["<u>", "</u>", "</mark>", "</sub>", "</sup>", "</span>"]
        for tag in simpleTags { out = out.replacingOccurrences(of: tag, with: "") }
        out = removeOpeningTag(out, tag: "mark")
        out = removeOpeningTag(out, tag: "span")
        return out
    }

    private func removeOpeningTag(_ s: String, tag: String) -> String {
        var result = s
        while let range = result.range(of: "<\(tag)") {
            if let end = result[range.lowerBound...].firstIndex(of: ">") {
                result.removeSubrange(range.lowerBound...end)
            } else {
                break
            }
        }
        return result
    }

    // MARK: - Helper for review text defaults (Updated per instructions)
    private func applyReviewDefaults(_ attributedString: AttributedString) -> AttributedString {
        var out = attributedString
        for run in out.runs {
            let range = run.range
            // Standardize review font size to improve readability, while allowing bold/italic via intents
            out[range].font = .system(size: 28)
            if run.attributes.foregroundColor == nil {
                out[range].foregroundColor = .white
            }
        }
        return out
    }
}

#Preview {
    FlashcardReview(set: FlashcardSet(name: "Sample Set"))
}
