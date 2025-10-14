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

// MARK: - Simple helpers for formatting parsing
func quizParseSavedMarkup(_ s: String) -> AttributedString {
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
    // Simple defaults for quiz text
    var finalOut = out
    for run in finalOut.runs {
        let range = run.range
        if run.attributes.font == nil {
            finalOut[range].font = .system(size: 20, weight: .semibold)
        }
        if run.attributes.foregroundColor == nil {
            finalOut[range].foregroundColor = .white
        }
    }
    return finalOut
}

func quizStripped(_ s: String) -> String {
    var out = s
    out = out.replacingOccurrences(of: "&lt;", with: "<")
    out = out.replacingOccurrences(of: "&gt;", with: ">")
    out = out.replacingOccurrences(of: "**", with: "")
    out = out.replacingOccurrences(of: "*", with: "")
    out = out.replacingOccurrences(of: "~~", with: "")
    let simpleTags = ["<u>", "</u>", "</mark>", "</sub>", "</sup>", "</span>"]
    for tag in simpleTags { out = out.replacingOccurrences(of: tag, with: "") }
    out = quizRemoveOpeningTag(out, tag: "mark")
    out = quizRemoveOpeningTag(out, tag: "span")
    return out
}

func quizRemoveOpeningTag(_ s: String, tag: String) -> String {
    var result = s
    while let range = result.range(of: "<\(tag)") {
        if let end = result[range.lowerBound...].firstIndex(of: ">") {
            result.removeSubrange(range.lowerBound...end)
        } else { break }
    }
    return result
}


// simple value model representing a flashcard term and definition
struct Flashcard
{
    let term: String
    let definition: String

    // Rendered versions for display (parsed formatting)
    var termAttributed: AttributedString { quizParseSavedMarkup(term) }
    var definitionAttributed: AttributedString { quizParseSavedMarkup(definition) }

    // Plain versions for comparisons and DB keys
    var termPlain: String { quizStripped(term).trimmingCharacters(in: .whitespacesAndNewlines) }
    var definitionPlain: String { quizStripped(definition).trimmingCharacters(in: .whitespacesAndNewlines) }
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
        // Normalize strings by stripping saved markup before DB operations
        let term = quizStripped(question.term).trimmingCharacters(in: .whitespacesAndNewlines)
        let def = quizStripped(question.definition).trimmingCharacters(in: .whitespacesAndNewlines)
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
        if _pool.count > session.totalQuestions {
            _pool.shuffle()
            _pool = Array(_pool.prefix(session.totalQuestions))
        }
        self._questionOrder = _pool
        self._selections = Array(repeating: nil, count: self._questionOrder.count)
        self._correctness = Array(repeating: nil, count: self._questionOrder.count)
        self._optionsPerQuestion = Array(repeating: nil, count: self._questionOrder.count)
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
        self.currentQuestion = _question

        // restore selection/correctness if previously answered
        if currentIndex < _selections.count {
            self.selectedIndex = _selections[currentIndex]
            self.isCorrect = _correctness[currentIndex]
        } else {
            self.selectedIndex = nil
            self.isCorrect = nil
        }

        // Use cached options if available; otherwise generate and cache them
        if currentIndex < _optionsPerQuestion.count, let cached = _optionsPerQuestion[currentIndex] {
            self.options = cached
        } else {
            // Build options using plain strings for logic, but store attributed for display
            var pool = session.cards
            // Exclude identical plain definition to avoid duplicates other than the correct one
            let correctPlain = _question.definitionPlain
            var distractors = pool
                .map { $0.definition }
                .filter { quizStripped($0).trimmingCharacters(in: .whitespacesAndNewlines) != correctPlain }
            distractors.shuffle()
            var four = Array(distractors.prefix(3))
            four.append(_question.definition)
            four.shuffle()
            self.options = four
            if currentIndex < self._optionsPerQuestion.count {
                self._optionsPerQuestion[currentIndex] = four
            }
        }
    }
    
    private func performHaptic(correct: Bool) {
        // Ensure haptic is always performed on main thread to avoid dropped events
        let fire = {
            let performer = NSHapticFeedbackManager.defaultPerformer
            // Use `.generic` for success and `.levelChange` for error-like feedback which tends to be more noticeable
            performer.perform(correct ? .generic : .levelChange, performanceTime: .now)
        }
        if Thread.isMainThread {
            fire()
        } else {
            DispatchQueue.main.async { fire() }
        }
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
        // Immediate tap acknowledgement haptic to avoid being swallowed by state updates
        performHaptic(correct: true)

        self.selectedIndex = index
        if let _question = currentQuestion
        {
            let _chosen = options[index]
            let _isRight = quizStripped(_chosen).trimmingCharacters(in: .whitespacesAndNewlines) == _question.definitionPlain
            self.isCorrect = _isRight
            // Haptic feedback on selection
            DispatchQueue.main.async { [weak self] in
                self?.performHaptic(correct: _isRight)
            }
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
            let isRight = (picked != nil) ? (quizStripped(picked!).trimmingCharacters(in: .whitespacesAndNewlines) == question.definitionPlain) : false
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
        // Commit DB updates once at the end, mirroring FlashcardReview behavior
        self.commitSession()
        if let uid = self.userId, self.setId != 0 {
            GameSessionTracker.shared.endSession(userId: uid, setId: Int(self.setId), mode: .quiz)
        }
        self.showSummary = true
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
        .sheet(isPresented: $vm.showSummary) {
            let _total = vm.summaryData?.totalReviewed ?? 0
            let _percent = vm.summaryData?.percentCorrect ?? 0
            let _avg = vm.summaryData?.averageDifficulty ?? 0
            let _tomorrow = {
                // We don't have a direct computed "scheduled tomorrow" here; keep 0 to match available data
                return 0
            }()
            VStack(spacing: 12)
            {
                Text("Review Summary")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                HStack
                { 
                    Text("Total cards reviewed").foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    Text("\(_total)").foregroundStyle(.white) 
                }
                HStack
                { 
                    Text("% correct").foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    Text(String(format: "%.0f%%", _percent * 100)).foregroundStyle(.white) 
                }
                HStack
                {
                    Text("Average difficulty").foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    Text(DifficultyLabeler.label(forAverage: _avg))
                        .foregroundStyle(.white)
                }
                HStack
                { 
                    Text("Scheduled for tomorrow").foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    Text("\(_tomorrow)").foregroundStyle(.white) 
                }
                Button("Done")
                {
                    vm.showSummary = false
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
            .background(
                (AppColors.background as Color? ?? Color.black.opacity(0.95))
                    .ignoresSafeArea()
            )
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
                    Text(_q.termAttributed)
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
                            Text(quizParseSavedMarkup(_text))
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
                    let isCorrectOption = vm.options.indices.contains(index) && quizStripped(vm.options[index]).trimmingCharacters(in: .whitespacesAndNewlines) == q.definitionPlain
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

