import SwiftUI
import Foundation
import SQLite3

public enum AppScreen {
    case welcome
    case login
    case createAccount
    case home
}

public enum HomeSection {
    case overview
    case allDecks
    case newCards
    case stats
    case achievements
    case account
    case review
    case quiz
    case blocks
    case ticTacToe
    case memoryLadder
}

struct ContentView: View {
    @StateObject private var loginPersistence = LoginPersistenceManager.shared
    @State private var currentScreen: AppScreen
    
    // initializes the view with the correct starting screen based on remembered login
    init()
    {
        let _loginPersistence = LoginPersistenceManager.shared
        if _loginPersistence.hasValidRememberedLogin,
           let _username = _loginPersistence.rememberedUsername
        {
            UserSession.setCurrentUsername(_username)
            _currentScreen = State(initialValue: .home)
        }
        else
        {
            _currentScreen = State(initialValue: .welcome)
        }
    }
    
    // Home section navigation state
    @State private var selectedSection: HomeSection = .overview
    @State private var navObserverAdded: Bool = false
    @State private var editingSetForNewCards: FlashcardSet? = nil
    @State private var flashcardSetToPresent: FlashcardSet? = nil
    @State private var reviewingSet: FlashcardSet? = nil
    @State private var quizSession: QuizSession? = nil
    @State private var blocksSet: FlashcardSet? = nil
    @State private var ticTacToeSet: FlashcardSet? = nil
    @State private var memoryLadderSet: FlashcardSet? = nil

    @State private var showQuizOptions: Bool = false
    @State private var pendingQuizSet: FlashcardSet? = nil
    @State private var quizShuffle: Bool = true
    @State private var quizIncludeTermToDef: Bool = true
    @State private var quizIncludeDefToTerm: Bool = true
    @State private var quizQuestionCountText: String = ""

    @State private var showTicTacToeOptions: Bool = false
    @State private var pendingTicTacToeSet: FlashcardSet? = nil
    @State private var ticTacToeGameMode: TicTacToeGameMode = .playerVsPlayer

    var body: some View {
        ZStack {
            switch currentScreen {
            case .welcome:
                WelcomeView(currentScreen: $currentScreen).transition(.opacity)
            case .login:
                LoginView(currentScreen: $currentScreen).transition(.opacity)
            case .createAccount:
                CreateAccountView(currentScreen: $currentScreen).transition(.opacity)
            case .home:
                HomeView(
                    currentScreen: $currentScreen,
                    selectedSection: $selectedSection,
                    editingSetForNewCards: $editingSetForNewCards,
                    reviewingSet: $reviewingSet,
                    quizSession: $quizSession,
                    blocksSet: $blocksSet,
                    ticTacToeSet: $ticTacToeSet,
                    memoryLadderSet: $memoryLadderSet,
                    showQuizOptions: $showQuizOptions,
                    pendingQuizSet: $pendingQuizSet,
                    quizShuffle: $quizShuffle,
                    quizIncludeTermToDef: $quizIncludeTermToDef,
                    quizIncludeDefToTerm: $quizIncludeDefToTerm,
                    quizQuestionCountText: $quizQuestionCountText,
                    showTicTacToeOptions: $showTicTacToeOptions,
                    pendingTicTacToeSet: $pendingTicTacToeSet,
                    ticTacToeGameMode: $ticTacToeGameMode
                ).transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: currentScreen)
        .onReceive(
            NotificationCenter.default.publisher(
                for: .navigateToAllDecksRequested
            )
        )
        { _ in
            withAnimation(.easeInOut(duration: 0.18))
            {
                selectedSection = .allDecks
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .navigateToNewCardsRequested
            )
        )
        { _notification in
            if let _set = _notification.object as? FlashcardSet
            {
                editingSetForNewCards = _set
            }
            else
            {
                editingSetForNewCards = nil
            }

            withAnimation(.easeInOut(duration: 0.18))
            {
                selectedSection = .newCards
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .startFlashcardMode
            )
        )
        { _notification in
            if let _set = _notification.object as? FlashcardSet
            {
                reviewingSet = _set

                withAnimation(.easeInOut(duration: 0.18))
                {
                    selectedSection = .review
                }
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .startQuizMode
            )
        )
        { _notification in
            if let _set = _notification.object as? FlashcardSet {
                pendingQuizSet = _set
                // Reset quiz options to defaults
                quizShuffle = true
                quizIncludeTermToDef = true
                quizIncludeDefToTerm = true
                quizQuestionCountText = "10" // Default value
                showQuizOptions = true
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .startBlocksMode
            )
        ) { _notification in
            if let _set = _notification.object as? FlashcardSet {
                blocksSet = _set
                withAnimation(.easeInOut(duration: 0.18)) {
                    selectedSection = .blocks
                }
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .startTicTacToeMode
            )
        ) { _notification in
            if let _set = _notification.object as? FlashcardSet {
                // Reset Tic Tac Toe options to defaults
                ticTacToeGameMode = .playerVsPlayer
                pendingTicTacToeSet = _set
                showTicTacToeOptions = true
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .startMemoryLadderMode
            )
        ) { _notification in
            if let _set = _notification.object as? FlashcardSet {
                memoryLadderSet = _set
                withAnimation(.easeInOut(duration: 0.18)) {
                    selectedSection = .memoryLadder
                }
            }
        }
        .onChange(of: currentScreen)
        { _, newScreen in
            // Reset to overview section whenever user logs in
            if newScreen == .home {
                selectedSection = .overview
            }
        }
        .onChange(of: selectedSection)
        { _, _newSection in
            if _newSection == .allDecks
            {
                consumePendingSearchIfNeeded()
            }
        }
        .onChange(of: selectedSection)
        { _, _newSection in
            if _newSection != .review
            {
                reviewingSet = nil
            }
        }
        .sheet(isPresented: $showQuizOptions) {
            QuizOptionsSheet(
                deckName: pendingQuizSet?.name ?? "",
                shuffle: $quizShuffle,
                includeTermToDef: $quizIncludeTermToDef,
                includeDefToTerm: $quizIncludeDefToTerm,
                questionCountText: $quizQuestionCountText,
                onCancel: {
                    showQuizOptions = false
                    pendingQuizSet = nil
                },
                onStart: { requestedCount in
                    guard let set = pendingQuizSet else { return }
                    if let session = buildQuizSession(
                        for: set,
                        shuffle: quizShuffle,
                        includeTermToDef: quizIncludeTermToDef,
                        includeDefToTerm: quizIncludeDefToTerm,
                        questionCount: requestedCount
                    ) {
                        quizSession = session
                        showQuizOptions = false
                        pendingQuizSet = nil
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedSection = .quiz
                        }
                    }
                }
            )
            .presentationCornerRadius(20)
            .presentationBackground(.ultraThinMaterial)
        }
        .sheet(isPresented: $showTicTacToeOptions) {
            TicTacToeOptionsSheet(
                deckName: pendingTicTacToeSet?.name ?? "",
                gameMode: $ticTacToeGameMode,
                onCancel: {
                    showTicTacToeOptions = false
                    pendingTicTacToeSet = nil
                },
                onStart: {
                    guard let set = pendingTicTacToeSet else { return }
                    ticTacToeSet = set
                    showTicTacToeOptions = false
                    pendingTicTacToeSet = nil
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selectedSection = .ticTacToe
                    }
                }
            )
            .presentationCornerRadius(20)
            .presentationBackground(.ultraThinMaterial)
        }
    }
    
    // MARK: - Remember Me Functionality
    
    /// Check if there's a remembered login and automatically log the user in
    private func checkForRememberedLogin() {
        if loginPersistence.hasValidRememberedLogin,
           let username = loginPersistence.rememberedUsername {
            // Set the current user session
            UserSession.setCurrentUsername(username)
            
            // Navigate directly to home screen
            withAnimation(.easeInOut(duration: 0.3)) {
                currentScreen = .home
            }
        }
    }
    
    // triggers pending search navigation if needed
    private func consumePendingSearchIfNeeded()
    {
        if let _hit = SearchNavigationCoordinator.shared.pendingHit
        {
            NotificationCenter.default.post(
                name: .navigateToAllDecksRequested,
                object: _hit
            )

            SearchNavigationCoordinator.shared.pendingHit = nil
        }
    }
    
    // builds a QuizSession for the given set by loading its cards from disk
    private func buildQuizSession(
        for set: FlashcardSet,
        shuffle: Bool = true,
        includeTermToDef: Bool = true,
        includeDefToTerm: Bool = true,
        questionCount: Int? = nil
    ) -> QuizSession? {
        guard let username = UserSession.currentUsername else { return nil }
        var resolvedUserId: Int? = nil
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { resolvedUserId = nil }
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK {
            defer { if let db { sqlite3_close(db) } }
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            var stmt: OpaquePointer?
            let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                if sqlite3_step(stmt) == SQLITE_ROW {
                    resolvedUserId = Int(sqlite3_column_int64(stmt, 0))
                }
                sqlite3_finalize(stmt)
            }
        }
        guard let setURL = UserSession.getSetURL(for: set.name) else { return nil }
        let cards = MarkupParser.loadFlashcardsFromJSON(fileURL: setURL)
        guard !cards.isEmpty else { return nil }

        // Build question pool based on desired directions
        enum Direction { case termToDef, defToTerm }
        struct QA { let prompt: String; let answer: String; let direction: Direction }
        var pool: [QA] = []
        if includeTermToDef {
            pool += cards.map { QA(prompt: $0.term, answer: $0.definition, direction: .termToDef) }
        }
        if includeDefToTerm {
            pool += cards.map { QA(prompt: $0.definition, answer: $0.term, direction: .defToTerm) }
        }
        guard !pool.isEmpty else { return nil }

        var rng = SystemRandomNumberGenerator()
        if shuffle { pool.shuffle(using: &rng) }

        let desiredCount = questionCount ?? pool.count
        let finalCount = max(1, min(desiredCount, pool.count))
        let selected = Array(pool.prefix(finalCount))

        // Convert back into Flashcard questions for QuizSession compatibility
        let finalCards: [Flashcard] = selected.map { qa in
            switch qa.direction {
            case .termToDef:
                return Flashcard(term: qa.prompt, definition: qa.answer)
            case .defToTerm:
                return Flashcard(term: qa.prompt, definition: qa.answer)
            }
        }

        let total = finalCards.count
        return QuizSession(
            deckName: set.name,
            setName: set.name,
            userId: resolvedUserId,
            cards: finalCards,
            totalQuestions: total
        )
    }
}

