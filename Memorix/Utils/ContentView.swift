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

    // gets card count from database for a flashcard set
    private func getCardCountFromDatabase(for set: FlashcardSet) -> Int {
        guard let username = UserSession.currentUsername else { return 0 }
        guard let setURL = UserSession.getSetURL(for: set.name) else { return 0 }
        
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return 0
        }
        
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return 0 }
        defer { sqlite3_close(db) }
        
        // Get user ID
        var userId: Int64 = 0
        var stmt: OpaquePointer?
        let userSQL = "SELECT id FROM users WHERE username=? LIMIT 1;"
        if sqlite3_prepare_v2(db, userSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            if sqlite3_step(stmt) == SQLITE_ROW {
                userId = sqlite3_column_int64(stmt, 0)
            }
            sqlite3_finalize(stmt)
        }
        
        guard userId != 0 else { return 0 }
        
        // Get set ID
        var setId: Int64 = 0
        let setSQL = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"
        if sqlite3_prepare_v2(db, setSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, userId)
            sqlite3_bind_text(stmt, 2, (setURL.path as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            if sqlite3_step(stmt) == SQLITE_ROW {
                setId = sqlite3_column_int64(stmt, 0)
            }
            sqlite3_finalize(stmt)
        }
        
        guard setId != 0 else { return 0 }
        
        // Count flashcards
        var count: Int = 0
        let countSQL = "SELECT COUNT(*) FROM flashcards WHERE set_id=?;"
        if sqlite3_prepare_v2(db, countSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, setId)
            if sqlite3_step(stmt) == SQLITE_ROW {
                count = Int(sqlite3_column_int(stmt, 0))
            }
            sqlite3_finalize(stmt)
        }
        
        return count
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
    
    // builds a QuizSession for the given set by loading its cards from disk
    private func buildQuizSession(
        for set: FlashcardSet,
        shuffle: Bool = true,
        includeTermToDef: Bool = true,
        includeDefToTerm: Bool = true,
        allowTypedAnswers: Bool = true,
        allowMultipleChoice: Bool = true,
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
            totalQuestions: total,
            allowTypedAnswers: allowTypedAnswers,
            allowMultipleChoice: allowMultipleChoice
        )
    }
}

// (no AppKit background hacks; use SwiftUI sheet styling)

