//
//  Quiz.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation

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

    init
    (
        deckName: String,
        cards: [Flashcard],
        totalQuestions: Int
    )
    {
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

    let session: QuizSession

    private var _questionOrder: [Flashcard]
    private var _selections: [Int?] = []
    private var _correctness: [Bool?] = []
    private var _optionsPerQuestion: [[String]?] = []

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

        self.prepareQuestions()
        self.loadCurrentQuestion()
    }

    // prepares the ordered list of questions from the deck
    func prepareQuestions
    ()
    {
        var _pool = session.cards
        if _pool.count > session.totalQuestions
        {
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
            var _definitions = session.cards
                .map { $0.definition }
                .filter { $0 != _question.definition }
            _definitions.shuffle()
            var _four = Array(_definitions.prefix(3))
            _four.append(_question.definition)
            _four.shuffle()
            self.options = _four
            if currentIndex < _optionsPerQuestion.count {
                _optionsPerQuestion[currentIndex] = _four
            }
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
        self.selectedIndex = index
        if let _question = currentQuestion
        {
            let _chosen = options[index]
            let _isRight = _chosen == _question.definition
            self.isCorrect = _isRight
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

    // marks the quiz as finished and triggers result display
    func finish
    ()
    {
        self.isFinished = true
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
        .sheet(isPresented: $vm.isFinished)
        {
            VStack(spacing: 16) {
                Text("Results")
                    .font(.title)
                    .bold()
                Text("You scored \(vm.score) out of \(min(session.totalQuestions, vm.currentIndex))")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 8)
                HStack(spacing: 12) {
                    Button("Retry") {
                        // reset state for another attempt
                        vm.currentIndex = 0
                        vm.score = 0
                        vm.isFinished = false
                        vm.prepareQuestions()
                        vm.loadCurrentQuestion()
                    }
                    .buttonStyle(.bordered)

                    Button("Done") {
                        onDone()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
            .frame(maxWidth: 360)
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
            if _sel == index {
                if vm.isCorrect == true {
                    return Color.green.opacity(0.35)
                } else {
                    return Color.red.opacity(0.35)
                }
            } else {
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
        cards: _cards,
        totalQuestions: min(10, _cards.count)
    )

    return QuizView(
        session: _session,
        onBack: nil,
        onDone: {}
    )
}

