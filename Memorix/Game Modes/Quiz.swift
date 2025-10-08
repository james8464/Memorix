//
//  Quiz.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation
import SQLite3
import AppKit


// simple value model representing a flashcard term and definition
struct Flashcard
{
    let term: String
    let definition: String
}

// base class for a generic game session (inheritance used to promote reuse)
class GameSession
{
    let deckName: String
    let cards: [Flashcard]

    init
    (
        deckName: String,
        cards: [Flashcard]
    )
    {
        self.deckName = deckName
        self.cards = cards
    }
}

// quiz specific session that derives from GameSession (inheritance)
class QuizSession: GameSession
{
    let totalQuestions: Int
    let setName: String
    let userId: Int?

    init(
        deckName: String,
        setName: String,
        userId: Int?,
        cards: [Flashcard],
        totalQuestions: Int
    )
    {
        self.setName = setName
        self.userId = userId
        self.totalQuestions = totalQuestions
        super.init(deckName: deckName, cards: cards)
    }
}

// view model controlling quiz state and behaviour (association between view and model)
@MainActor
class QuizViewModel: ObservableObject
{
    @Published var currentIndex: Int
    @Published var currentQuestion: Flashcard?
    @Published var options: [String]
    @Published var selectedIndex: Int?
    @Published var isCorrect: Bool?
    @Published var score: Int
    @Published var isFinished: Bool

    @Published var showSummary: Bool = false
    @Published var summaryData: QuizSummary? = nil

    struct QuizSummary {
        let totalReviewed: Int
        let percentCorrect: Double
        let averageDifficulty: Double
        let sessionsCountQuiz: Int
        let avgTimeTakenQuiz: Double
    }

    let session: QuizSession

    private let scheduler = SM2Scheduler()
    private var db: OpaquePointer?
    private var setId: Int64 = 0
    private var userId: Int? { session.userId }

    private var _questionOrder: [Flashcard]
    private var _selections: [Int?] = []
    private var _correctness: [Bool?] = []
    private var _optionsPerQuestion: [[String]?] = []
    
    private var sessionStartTime: Date = Date()

    init
    (
        session: QuizSession
    )
    {
        self.session = session
        self.currentIndex = 0
        self.options = []
        self.selectedIndex = nil
        self.isCorrect = nil
        self.score = 0
        self.isFinished = false
        self._questionOrder = []
        self.currentQuestion = nil
        
        self.sessionStartTime = Date()

        self.setupDatabaseAndSession()
        self.prepareQuestions()
        self.loadCurrentQuestion()
    }

    private func setupDatabaseAndSession() {
        DispatchQueue.global(qos: .userInitiated).async {
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
            var _db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK {
                DispatchQueue.main.async {
                    self.db = _db
                }
                _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
                // Resolve set id
                if let username = UserSession.currentUsername,
                   let root = Optional(DatabaseManager.userFolderURL(username: username)),
                   let setURL = AllDecksActions.findSetFileURL(named: self.session.setName, under: root),
                   let uid = self.userId {
                    var stmt: OpaquePointer?
                    let sql = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
                    if sqlite3_prepare_v2(_db, sql, -1, &stmt, nil) == SQLITE_OK {
                        sqlite3_bind_int64(stmt, 1, sqlite3_int64(uid))
                        sqlite3_bind_text(stmt, 2, (setURL.path as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                        if sqlite3_step(stmt) == SQLITE_ROW {
                            let resolvedId = sqlite3_column_int64(stmt, 0)
                            DispatchQueue.main.async { self.setId = resolvedId }
                        }
                        sqlite3_finalize(stmt)
                    }
                    if self.setId != 0 {
                        DispatchQueue.main.async {
                            GameSessionTracker.shared.startSession(userId: uid, setId: Int(self.setId), mode: .quiz)
                        }
                    }
                }
            }
        }
    }

    private func ensureFlashcardId(for question: Flashcard) -> Int64? {
        guard let _db = self.db else { return nil }
        guard self.setId != 0 else { return nil }
        var stmt: OpaquePointer?
        // Normalize strings similarly to FlashcardReview (strip simple markup if needed). Here we use raw strings.
        let term = question.term.trimmingCharacters(in: .whitespacesAndNewlines)
        let def = question.definition.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty, !def.isEmpty else { return nil }
        var flashcardId: Int64 = 0
        let findSQL = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
        if sqlite3_prepare_v2(_db, findSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, setId)
            sqlite3_bind_text(stmt, 2, (term as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            sqlite3_bind_text(stmt, 3, (def as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            if sqlite3_step(stmt) == SQLITE_ROW {
                flashcardId = sqlite3_column_int64(stmt, 0)
            }
            sqlite3_finalize(stmt)
        }
        if flashcardId == 0 {
            let nextId = DatabaseManager.nextAvailableId(db: _db, table: "flashcards") ?? 1
            let ins = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
            if sqlite3_prepare_v2(_db, ins, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, sqlite3_int64(nextId))
                sqlite3_bind_int64(stmt, 2, setId)
                sqlite3_bind_text(stmt, 3, (term as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                sqlite3_bind_text(stmt, 4, (def as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                if sqlite3_step(stmt) == SQLITE_DONE {
                    flashcardId = sqlite3_int64(nextId)
                }
                sqlite3_finalize(stmt)
            }
        }
        return flashcardId == 0 ? nil : flashcardId
    }

    // prepares the ordered list of questions from the deck
    func prepareQuestions
    ()
    {
        var _pool = session.cards
        if _pool.count > session.totalQuestions { _pool.shuffle(); _pool = Array(_pool.prefix(session.totalQuestions)) }
        DispatchQueue.main.async {
            self._questionOrder = _pool
            self._selections = Array(repeating: nil, count: self._questionOrder.count)
            self._correctness = Array(repeating: nil, count: self._questionOrder.count)
            self._optionsPerQuestion = Array(repeating: nil, count: self._questionOrder.count)
        }
    }

    // loads the current question and builds four options
    func loadCurrentQuestion
    ()
    {
        // restore any previous selection state for this question

        guard currentIndex < _questionOrder.count else
        {
            self.finish()
            return
        }

        let _question = _questionOrder[currentIndex]
        DispatchQueue.main.async {
            self.currentQuestion = _question
        }

        // restore selection/correctness if previously answered
        if currentIndex < _selections.count {
            let sel = _selections[currentIndex]
            let cor = _correctness[currentIndex]
            DispatchQueue.main.async {
                self.selectedIndex = sel
                self.isCorrect = cor
            }
        } else {
            DispatchQueue.main.async {
                self.selectedIndex = nil
                self.isCorrect = nil
            }
        }

        // Use cached options if available; otherwise generate and cache them
        if currentIndex < _optionsPerQuestion.count, let cached = _optionsPerQuestion[currentIndex] {
            DispatchQueue.main.async {
                self.options = cached
            }
        } else {
            var _definitions = session.cards
                .map { $0.definition }
                .filter { $0 != _question.definition }
            _definitions.shuffle()
            var _four = Array(_definitions.prefix(3))
            _four.append(_question.definition)
            _four.shuffle()
            DispatchQueue.main.async {
                self.options = _four
                if self.currentIndex < self._optionsPerQuestion.count {
                    self._optionsPerQuestion[self.currentIndex] = _four
                }
            }
        }
    }
    
    private func performHaptic(correct: Bool) {
        let performer = NSHapticFeedbackManager.defaultPerformer
        performer.perform(correct ? .generic : .alignment, performanceTime: .now)
    }

    // handles the selection of an answer and updates score
    func selectOption
    (
        index: Int
    )
    {
        guard selectedIndex == nil else
        {
            return
        }
        self.selectedIndex = index
        if let _question = currentQuestion
        {
            let _chosen = options[index]
            let _isRight = _chosen == _question.definition
            self.isCorrect = _isRight
            // Haptic feedback on selection
            self.performHaptic(correct: _isRight)
            if currentIndex < _selections.count {
                _selections[currentIndex] = index
                _correctness[currentIndex] = _isRight
            }
            if _isRight
            {
                self.score += 1
            }
        }
    }

    // advances to the next question or finishes the quiz
    func goForward
    ()
    {
        guard selectedIndex != nil else
        {
            return
        }
        self.currentIndex += 1
        if currentIndex >= min(session.totalQuestions, _questionOrder.count)
        {
            self.finish()
            return
        }
        self.loadCurrentQuestion()
    }

    // moves to the previous question (allows reviewing previous answer)
    func goBack()
    {
        guard currentIndex > 0 else { return }
        self.currentIndex -= 1
        // Do not reset selection when navigating back; keep previous state
        // Reload to rebuild options and currentQuestion
        self.loadCurrentQuestion()
    }
    
    private func commitSession() {
        guard !self._questionOrder.isEmpty else { return }
        guard let uid = self.userId, self.setId != 0 else { return }
        // Commit only once when the quiz is finished
        // Iterate over all questions that have a recorded selection
        for (idx, question) in self._questionOrder.enumerated() {
            guard idx < self._selections.count, let sel = self._selections[idx] else { continue }
            let chosen = (idx < self._optionsPerQuestion.count ? self._optionsPerQuestion[idx] : nil)
            let picked = (chosen?.indices.contains(sel) == true) ? chosen![sel] : nil
            let isRight = (picked == question.definition)
            let mapped: Score = isRight ? .good : .blackout
            if let fid = ensureFlashcardId(for: question) {
                let eval = Evaluation(score: mapped)
                self.scheduler.updateProgress(for: Int(fid), userId: uid, evaluation: eval)
            }
        }
    }

    // marks the quiz as finished and triggers result display
    func finish
    ()
    {
        self.isFinished = true
        // Commit DB updates once at the end, mirroring FlashcardReview behavior
        self.commitSession()
        if let uid = self.userId, self.setId != 0 {
            GameSessionTracker.shared.endSession(userId: uid, setId: Int(self.setId), mode: .quiz)
        }
        self.loadAndPresentSummary()
    }
    
    private func loadAndPresentSummary() {
        guard let uid = self.userId, self.setId != 0 else {
            DispatchQueue.main.async {
                self.summaryData = QuizSummary(totalReviewed: min(self.session.totalQuestions, self.currentIndex), percentCorrect: self.currentIndex > 0 ? Double(self.score) / Double(min(self.session.totalQuestions, self.currentIndex)) : 0.0, averageDifficulty: 0.0, sessionsCountQuiz: 0, avgTimeTakenQuiz: 0.0)
                self.showSummary = true
            }
            return
        }
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch {
            DispatchQueue.main.async {
                self.summaryData = QuizSummary(totalReviewed: min(self.session.totalQuestions, self.currentIndex), percentCorrect: self.currentIndex > 0 ? Double(self.score) / Double(min(self.session.totalQuestions, self.currentIndex)) : 0.0, averageDifficulty: 0.0, sessionsCountQuiz: 0, avgTimeTakenQuiz: 0.0)
                self.showSummary = true
            }
            return
        }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else {
            DispatchQueue.main.async {
                self.summaryData = QuizSummary(totalReviewed: min(self.session.totalQuestions, self.currentIndex), percentCorrect: self.currentIndex > 0 ? Double(self.score) / Double(min(self.session.totalQuestions, self.currentIndex)) : 0.0, averageDifficulty: 0.0, sessionsCountQuiz: 0, avgTimeTakenQuiz: 0.0)
                self.showSummary = true
            }
            return
        }
        defer { if let _db { sqlite3_close(_db) } }
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        var totalAttempts: Int = 0
        var correctAttempts: Int = 0
        var avgDifficulty: Double = 0.0
        var sessionsCountQuiz: Int = 0
        var avgTimeTakenQuiz: Double = 0.0

        var stmt: OpaquePointer?
        let aggSQL = "SELECT total_attempts, correct_attempts, avg_difficulty, sessions_count_quiz, avg_time_taken_quiz FROM user_set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        if sqlite3_prepare_v2(_db, aggSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(uid))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(self.setId))
            if sqlite3_step(stmt) == SQLITE_ROW {
                totalAttempts = Int(sqlite3_column_int64(stmt, 0))
                correctAttempts = Int(sqlite3_column_int64(stmt, 1))
                avgDifficulty = sqlite3_column_double(stmt, 2)
                sessionsCountQuiz = Int(sqlite3_column_int64(stmt, 3))
                avgTimeTakenQuiz = sqlite3_column_double(stmt, 4)
            }
            sqlite3_finalize(stmt)
        }

        let percent = totalAttempts > 0 ? (Double(correctAttempts) / Double(totalAttempts)) : 0.0

        DispatchQueue.main.async {
            self.summaryData = QuizSummary(
                totalReviewed: totalAttempts,
                percentCorrect: percent,
                averageDifficulty: avgDifficulty,
                sessionsCountQuiz: sessionsCountQuiz,
                avgTimeTakenQuiz: avgTimeTakenQuiz
            )
            self.showSummary = true
        }
    }
}

// primary quiz view matching the app style and behaviour
struct QuizView: View
{
    let session: QuizSession
    var onBack: (() -> Void)? = nil
    let onDone: () -> Void

    @StateObject private var vm: QuizViewModel
    @Environment(\.dismiss) private var dismiss

    init
    (
        session: QuizSession,
        onBack: (() -> Void)? = nil,
        onDone: @escaping () -> Void
    )
    {
        self.session = session
        self.onBack = onBack
        self.onDone = onDone
        self._vm = StateObject(wrappedValue: QuizViewModel(session: session))
    }

    var body: some View
    {
        VStack
        {
            header()
            Spacer(minLength: 8)
            questionCard()
            optionsGrid()
            Spacer(minLength: 8)
            footer()
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .sheet(isPresented: $vm.isFinished) {
            VStack(spacing: 16) {
                Text("Results").font(.title).bold()
                Text("You scored \(vm.score) out of \(min(session.totalQuestions, vm.currentIndex))")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 8)
                HStack(spacing: 12) {
                    Button("View Summary") { vm.showSummary = true }
                        .buttonStyle(.bordered)
                    Button("Retry") {
                        vm.currentIndex = 0
                        vm.score = 0
                        vm.isFinished = false
                        vm.prepareQuestions()
                        vm.loadCurrentQuestion()
                    }
                    .buttonStyle(.bordered)
                    Button("Done") { onDone() }
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding()
            .frame(maxWidth: 360)
        }
        .sheet(isPresented: $vm.showSummary) {
            VStack(spacing: 12) {
                Text("Quiz Summary").font(.title2.weight(.semibold)).foregroundStyle(.white)
                let total = vm.summaryData?.totalReviewed ?? min(session.totalQuestions, vm.currentIndex)
                let percent = vm.summaryData?.percentCorrect ?? (min(session.totalQuestions, vm.currentIndex) > 0 ? Double(vm.score) / Double(min(session.totalQuestions, vm.currentIndex)) : 0.0)
                let avg = vm.summaryData?.averageDifficulty ?? 0.0
                let sessionsCount = vm.summaryData?.sessionsCountQuiz ?? 0
                let avgTime = vm.summaryData?.avgTimeTakenQuiz ?? 0.0
                HStack { Text("Total reviewed").foregroundStyle(.white.opacity(0.85)); Spacer(); Text("\(total)").foregroundStyle(.white) }
                HStack { Text("% correct").foregroundStyle(.white.opacity(0.85)); Spacer(); Text(String(format: "%.0f%%", percent * 100)).foregroundStyle(.white) }
                HStack { Text("Average difficulty").foregroundStyle(.white.opacity(0.85)); Spacer(); Text(DifficultyLabeler.label(forAverage: avg)).foregroundStyle(.white) }
                HStack { Text("Quiz sessions").foregroundStyle(.white.opacity(0.85)); Spacer(); Text("\(sessionsCount)").foregroundStyle(.white) }
                HStack { Text("Avg time (s)").foregroundStyle(.white.opacity(0.85)); Spacer(); Text(String(format: "%.1f", avgTime)).foregroundStyle(.white) }
                Button("Close") { vm.showSummary = false }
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
    }

    // renders the header with deck name and progress
    @ViewBuilder func header() -> some View {
        HStack(spacing: 12) {
            Button(action: { if let onBack { onBack() } else { dismiss() } }) {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                Text(session.deckName)
                    .font(.title)
                    .bold()
                    .foregroundStyle(.white)
                    .accessibilityLabel("Deck: \(session.deckName)")
                Text("Multiple Choice")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(min(vm.currentIndex + 1, session.totalQuestions)) / \(session.totalQuestions)")
                .monospacedDigit()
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

    // renders the question card styled like flashcard review
    @ViewBuilder func questionCard() -> some View {
        if let _q = vm.currentQuestion {
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(Color.white.opacity(0.10), lineWidth: 1)
                    )
                VStack(spacing: 12) {
                    Spacer(minLength: 0)
                    Text(_q.term)
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .minimumScaleFactor(0.7)
                        .accessibilityLabel("Term: \(_q.term)")
                    Spacer(minLength: 0)
                }
                .padding(20)
            }
            .frame(maxWidth: .infinity)
            .frame(maxWidth: 820)
            .frame(minHeight: 240, maxHeight: 320)
            .animation(.default, value: vm.currentIndex)
        } else {
            ProgressView()
                .animation(.default, value: vm.currentIndex)
        }
    }

    // renders the grid of four answer options with colour feedback
    @ViewBuilder func optionsGrid() -> some View {
        let columns = [
            GridItem(.flexible(minimum: 140), spacing: 14),
            GridItem(.flexible(minimum: 140), spacing: 14)
        ]
        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(vm.options.indices, id: \.self) { _idx in
                let _text = vm.options[_idx]
                Button(action: {
                    vm.selectOption(index: _idx)
                }) {
                    ZStack(alignment: .leading) {
                        // Background shape sized by content
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(optionFill(index: _idx))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
                            )
                        HStack(alignment: .top, spacing: 8) {
                            Text(_text)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                    .opacity({
                        if let sel = vm.selectedIndex {
                            return sel == _idx ? 1.0 : 0.55
                        } else {
                            return 1.0
                        }
                    }())
                }
                .simultaneousGesture(
                    TapGesture().onEnded {
                        // Trigger immediate haptic feedback at tap time
                        let performer = NSHapticFeedbackManager.defaultPerformer
                        // Use a light, generic feedback to acknowledge the tap
                        performer.perform(.generic, performanceTime: .now)
                    }
                )
                .buttonStyle(.plain)
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityLabel("Option \(_idx + 1): \(_text)")
                .accessibilityAddTraits(vm.selectedIndex == _idx ? .isSelected : [])
                .disabled(vm.selectedIndex != nil)
            }
        }
        .frame(maxWidth: 820)
    }

    // computes the background fill for an option based on selection state
    func optionFill
    (
        index: Int
    ) -> Color
    {
        if let _sel = vm.selectedIndex {
            // If this is the selected option
            if _sel == index {
                if vm.isCorrect == true {
                    return Color.green.opacity(0.35)
                } else {
                    return Color.red.opacity(0.35)
                }
            } else {
                // Not the selected option; if the answer was wrong, highlight the correct one in green
                if vm.isCorrect == false, let q = vm.currentQuestion {
                    let isCorrectOption = vm.options.indices.contains(index) && vm.options[index] == q.definition
                    if isCorrectOption {
                        return Color.green.opacity(0.35)
                    }
                }
                return Color.white.opacity(0.06)
            }
        }
        return Color.white.opacity(0.08)
    }

    // renders the footer with a forward and back navigation control bar
    @ViewBuilder func footer() -> some View {
        HStack(spacing: 18) {
            Button(action: { vm.goBack() }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(vm.currentIndex == 0)
            .opacity(vm.currentIndex == 0 ? 0.5 : 1.0)
            .keyboardShortcut(.leftArrow, modifiers: [])

            Button(action: { vm.goForward() }) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(vm.selectedIndex == nil)
            .opacity(vm.selectedIndex == nil ? 0.5 : 1.0)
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
}

#Preview {
    let _cards: [Flashcard] = [
        Flashcard(term: "Apple", definition: "A fruit that grows on trees"),
        Flashcard(term: "Banana", definition: "A long yellow fruit"),
        Flashcard(term: "Car", definition: "A vehicle with four wheels"),
        Flashcard(term: "Dog", definition: "A domesticated canine"),
        Flashcard(term: "Earth", definition: "The third planet from the sun")
    ]

    let _session = QuizSession(
        deckName: "Sample Deck",
        setName: "Sample Deck",
        userId: nil,
        cards: _cards,
        totalQuestions: min(10, _cards.count)
    )

    return QuizView(
        session: _session,
        onBack: nil,
        onDone: {}
    )
}

