import SwiftUI
import Foundation
import SQLite3

public enum AppScreen {
    case welcome
    case login
    case createAccount
    case forgotPassword
    case home
}

public enum HomeSection {
    case overview
    case allSets
    case newSet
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
    @ObservedObject private var settingsManager = UserSettingsManager.shared
    @State private var themeRefreshId: UUID = UUID()
    
    init()
    {
        let loginManager = LoginPersistenceManager.shared
        if loginManager.hasValidRememberedLogin,
           let savedUsername = loginManager.rememberedUsername
        {
            UserSession.setCurrentUsername(savedUsername)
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
    @State private var editingSetForNewSet: FlashcardSet? = nil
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
    @State private var quizAllowTypedAnswers: Bool = true
    @State private var quizAllowMultipleChoice: Bool = false
    @State private var quizQuestionCountText: String = ""

    @State private var showTicTacToeOptions: Bool = false
    @State private var pendingTicTacToeSet: FlashcardSet? = nil
    @State private var ticTacToeGameMode: TicTacToeGameMode = .playerVsPlayer

    private func getCardCountFromDatabase(for set: FlashcardSet) -> Int {
        guard let currentUsername = UserSession.currentUsername else { return 0 }
        guard let setFilePath = UserSession.getSetURL(for: set.name) else { return 0 }

        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return 0
        }

        var database: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &database) == SQLITE_OK else { return 0 }
        defer { sqlite3_close(database) }

        var userId: Int64 = 0
        var sqlStatement: OpaquePointer?
        let userQuery = "SELECT id FROM users WHERE username=? LIMIT 1;"

        if sqlite3_prepare_v2(database, userQuery, -1, &sqlStatement, nil) == SQLITE_OK {
            sqlite3_bind_text(sqlStatement, 1, (currentUsername as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            if sqlite3_step(sqlStatement) == SQLITE_ROW {
                userId = sqlite3_column_int64(sqlStatement, 0)
            }
            sqlite3_finalize(sqlStatement)
        }

        guard userId != 0 else { return 0 }

        var setId: Int64 = 0
        let setQuery = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"

        if sqlite3_prepare_v2(database, setQuery, -1, &sqlStatement, nil) == SQLITE_OK {
            sqlite3_bind_int64(sqlStatement, 1, userId)
            sqlite3_bind_text(sqlStatement, 2, (setFilePath.path as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            if sqlite3_step(sqlStatement) == SQLITE_ROW {
                setId = sqlite3_column_int64(sqlStatement, 0)
            }
            sqlite3_finalize(sqlStatement)
        }

        guard setId != 0 else { return 0 }

        var cardCount: Int = 0
        let countQuery = "SELECT COUNT(*) FROM flashcards WHERE set_id=?;"

        if sqlite3_prepare_v2(database, countQuery, -1, &sqlStatement, nil) == SQLITE_OK {
            sqlite3_bind_int64(sqlStatement, 1, setId)
            if sqlite3_step(sqlStatement) == SQLITE_ROW {
                cardCount = Int(sqlite3_column_int(sqlStatement, 0))
            }
            sqlite3_finalize(sqlStatement)
        }

        return cardCount
    }

    var body: some View {
        ZStack {
            switch currentScreen {
            case .welcome:
                WelcomeView(currentScreen: $currentScreen).transition(.opacity)
            case .login:
                LoginView(currentScreen: $currentScreen).transition(.opacity)
            case .createAccount:
                CreateAccountView(currentScreen: $currentScreen).transition(.opacity)
            case .forgotPassword:
                ForgotPasswordView(currentScreen: $currentScreen).transition(.opacity)
            case .home:
                HomeView(
                    currentScreen: $currentScreen,
                    selectedSection: $selectedSection,
                    editingSetForNewSet: $editingSetForNewSet,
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
                    quizAllowTypedAnswers: $quizAllowTypedAnswers,
                    quizAllowMultipleChoice: $quizAllowMultipleChoice,
                    quizQuestionCountText: $quizQuestionCountText,
                    showTicTacToeOptions: $showTicTacToeOptions,
                    pendingTicTacToeSet: $pendingTicTacToeSet,
                    ticTacToeGameMode: $ticTacToeGameMode
                ).transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: currentScreen)
        .id("\(settingsManager.settings.theme.rawValue)-\(themeRefreshId.uuidString)")
        .animation(.easeInOut(duration: 0.5), value: settingsManager.settings.theme)
        .onChange(of: settingsManager.settings.theme) { _, _ in
            // Force immediate refresh when theme changes with smooth animation
            withAnimation(.easeInOut(duration: 0.5)) {
                themeRefreshId = UUID()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("SystemAppearanceChanged"))) { _ in
            // Force refresh when system appearance changes (only relevant when theme is System)
            if settingsManager.settings.theme == .system {
                withAnimation(.easeInOut(duration: 0.5)) {
                    themeRefreshId = UUID()
                }
            }
        }
        .onChange(of: currentScreen)
        { oldValue, newValue in
            // Reset selectedSection to overview when navigating to home after login or account creation
            if newValue == .home && (oldValue == .login || oldValue == .createAccount)
            {
                selectedSection = .overview
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .navigateToAllSetsRequested
            )
        )
        { _ in
            withAnimation(.easeInOut(duration: 0.2))
            {
                selectedSection = .allSets
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .navigateToNewSetRequested
            )
        )
        { _notification in
            if let _set = _notification.object as? FlashcardSet
            {
                editingSetForNewSet = _set
            }
            else
            {
                editingSetForNewSet = nil
            }

            withAnimation(.easeInOut(duration: 0.2))
            {
                selectedSection = .newSet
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

                withAnimation(.easeInOut(duration: 0.2))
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
                // Get card count from database
                let cardCount = getCardCountFromDatabase(for: _set)
                
                if cardCount == 0 {
                    // Show error - set has no cards
                    return
                }
                
                pendingQuizSet = _set
                quizShuffle = true
                quizIncludeTermToDef = true
                quizIncludeDefToTerm = true
                quizAllowTypedAnswers = true
                quizAllowMultipleChoice = false
                quizQuestionCountText = "\(min(10, cardCount))"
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
                withAnimation(.easeInOut(duration: 0.2)) {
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
                withAnimation(.easeInOut(duration: 0.2)) {
                    selectedSection = .memoryLadder
                }
            }
        }
        // Quiz options sheet
        .sheet(isPresented: $showQuizOptions)
        {
            QuizOptionsSheet(
                deckName: pendingQuizSet?.name ?? "",
                flashcardSet: pendingQuizSet,
                shuffle: $quizShuffle,
                includeTermToDef: $quizIncludeTermToDef,
                includeDefToTerm: $quizIncludeDefToTerm,
                allowTypedAnswers: $quizAllowTypedAnswers,
                allowMultipleChoice: $quizAllowMultipleChoice,
                questionCountText: $quizQuestionCountText,
                onCancel: {
                    showQuizOptions = false
                },
                onStart: { _count in
                    if let set = pendingQuizSet,
                       let session = buildQuizSession(
                            for: set,
                            shuffle: quizShuffle,
                            includeTermToDef: quizIncludeTermToDef,
                            includeDefToTerm: quizIncludeDefToTerm,
                            allowTypedAnswers: quizAllowTypedAnswers,
                            allowMultipleChoice: quizAllowMultipleChoice,
                            questionCount: _count
                       )
                    {
                        quizSession = session
                        withAnimation(.easeInOut(duration: 0.2))
                        {
                            selectedSection = .quiz
                        }
                    }
                    showQuizOptions = false
                }
            )
            .frame(maxWidth: 400)
            .presentationCornerRadius(20)
            .presentationBackground(.clear)
        }
        // TicTacToe options sheet
        .sheet(isPresented: $showTicTacToeOptions)
        {
            TicTacToeOptionsSheet(
                deckName: pendingTicTacToeSet?.name ?? "",
                gameMode: $ticTacToeGameMode,
                onCancel: {
                    showTicTacToeOptions = false
                },
                onStart: {
                    if let set = pendingTicTacToeSet
                    {
                        ticTacToeSet = set
                        withAnimation(.easeInOut(duration: 0.2))
                        {
                            selectedSection = .ticTacToe
                        }
                    }
                    showTicTacToeOptions = false
                }
            )
            .frame(maxWidth: 400)
            .presentationCornerRadius(20)
            .presentationBackground(.clear)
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
                name: .navigateToAllSetsRequested,
                object: _hit
            )

            SearchNavigationCoordinator.shared.pendingHit = nil
        }
    }
    
    private func buildQuizSession(
        for set: FlashcardSet,
        shuffle: Bool = true,
        includeTermToDef: Bool = true,
        includeDefToTerm: Bool = true,
        allowTypedAnswers: Bool = true,
        allowMultipleChoice: Bool = true,
        questionCount: Int? = nil
    ) -> QuizSession? {
        guard let currentUsername = UserSession.currentUsername else { return nil }

        var userId: Int? = nil
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            userId = nil
        }

        var database: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &database) == SQLITE_OK {
            defer { if let db = database { sqlite3_close(db) } }
            _ = sqlite3_exec(database, "PRAGMA foreign_keys = ON;", nil, nil, nil)

            var sqlStatement: OpaquePointer?
            let userQuery = "SELECT id FROM users WHERE username=? LIMIT 1;"

            if sqlite3_prepare_v2(database, userQuery, -1, &sqlStatement, nil) == SQLITE_OK {
                sqlite3_bind_text(sqlStatement, 1, (currentUsername as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                if sqlite3_step(sqlStatement) == SQLITE_ROW {
                    userId = Int(sqlite3_column_int64(sqlStatement, 0))
                }
                sqlite3_finalize(sqlStatement)
            }
        }

        guard let setFileURL = UserSession.getSetURL(for: set.name) else { return nil }
        let loadedCards = MarkupParser.loadFlashcardsFromJSON(fileURL: setFileURL)
        guard !loadedCards.isEmpty else { return nil }

        enum QuestionDirection { case termToDef, defToTerm }
        struct QuestionAnswer { let question: String; let answer: String; let direction: QuestionDirection }

        var questionPool = [QuestionAnswer]()
        if includeTermToDef {
            for card in loadedCards {
                questionPool.append(QuestionAnswer(
                    question: card.term,
                    answer: card.definition,
                    direction: .termToDef
                ))
            }
        }
        if includeDefToTerm {
            for card in loadedCards {
                questionPool.append(QuestionAnswer(
                    question: card.definition,
                    answer: card.term,
                    direction: .defToTerm
                ))
            }
        }
        guard !questionPool.isEmpty else { return nil }

        var randomGenerator = SystemRandomNumberGenerator()
        if shuffle {
            questionPool.shuffle(using: &randomGenerator)
        }

        let requestedCount = questionCount ?? questionPool.count
        let actualCount = max(1, min(requestedCount, questionPool.count))
        let selectedQuestions = Array(questionPool.prefix(actualCount))

        var finalFlashcards = [Flashcard]()
        for qa in selectedQuestions {
            switch qa.direction {
            case .termToDef:
                finalFlashcards.append(Flashcard(term: qa.question, definition: qa.answer))
            case .defToTerm:
                finalFlashcards.append(Flashcard(term: qa.question, definition: qa.answer))
            }
        }

        let totalQuestionCount = finalFlashcards.count
        return QuizSession(
            deckName: set.name,
            setName: set.name,
            userId: userId,
            cards: finalFlashcards,
            totalQuestions: totalQuestionCount,
            allowTypedAnswers: allowTypedAnswers,
            allowMultipleChoice: allowMultipleChoice
        )
    }
}

// (no AppKit background hacks; use SwiftUI sheet styling)

