// humanised

import SwiftUI
import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public enum AppScreen
{
    case welcome
    case login
    case createAccount
    case forgotPassword
    case home
}

public enum HomeSection: Hashable
{
    case search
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

struct ContentView: View
{
    @StateObject private var loginPersistence = LoginPersistenceManager.shared
    @State private var currentScreen: AppScreen
    @ObservedObject private var settingsManager = UserSettingsManager.shared
    @State private var themeRefreshId: UUID = UUID()
    
    init()
    {
        let _loginManager = LoginPersistenceManager.shared
        if _loginManager.hasValidRememberedLogin,
           let _savedUsername = _loginManager.rememberedUsername
        {
            UserSession.setCurrentUsername(_savedUsername)
            _currentScreen = State(initialValue: .home)
        }
        else
        {
            _currentScreen = State(initialValue: .welcome)
        }
    }
    
    @State private var selectedSection: HomeSection = .overview
    @State private var editingSetForNewSet: FlashcardSet? = nil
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

    private func getCardCountFromDatabase(for set: FlashcardSet) -> Int
    {
        guard let _currentUsername = UserSession.currentUsername else
        {
            return 0
        }
        guard let _setFilePath = UserSession.getSetURL(for: set.name) else
        {
            return 0
        }

        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return 0
        }

        var _database: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_database) == SQLITE_OK else
        {
            return 0
        }
        defer
        {
            sqlite3_close(_database)
        }

        var _userId: Int64 = 0
        var _sqlStatement: OpaquePointer?
        let _userQuery = "SELECT id FROM users WHERE username=? LIMIT 1;"

        if sqlite3_prepare_v2(_database, _userQuery, -1, &_sqlStatement, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_sqlStatement, 1, (_currentUsername as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            if sqlite3_step(_sqlStatement) == SQLITE_ROW
            {
                _userId = sqlite3_column_int64(_sqlStatement, 0)
            }
            sqlite3_finalize(_sqlStatement)
        }

        guard _userId != 0 else
        {
            return 0
        }

        var _setId: Int64 = 0
        let _setQuery = "SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;"

        if sqlite3_prepare_v2(_database, _setQuery, -1, &_sqlStatement, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_sqlStatement, 1, _userId)
            sqlite3_bind_text(_sqlStatement, 2, (_setFilePath.path as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            if sqlite3_step(_sqlStatement) == SQLITE_ROW
            {
                _setId = sqlite3_column_int64(_sqlStatement, 0)
            }
            sqlite3_finalize(_sqlStatement)
        }

        guard _setId != 0 else
        {
            return 0
        }

        var _cardCount: Int = 0
        let _countQuery = "SELECT COUNT(*) FROM flashcards WHERE set_id=?;"

        if sqlite3_prepare_v2(_database, _countQuery, -1, &_sqlStatement, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_sqlStatement, 1, _setId)
            if sqlite3_step(_sqlStatement) == SQLITE_ROW
            {
                _cardCount = Int(sqlite3_column_int(_sqlStatement, 0))
            }
            sqlite3_finalize(_sqlStatement)
        }

        return _cardCount
    }

    var body: some View
    {
        ZStack
        {
            switch currentScreen
            {
            case .welcome:
                WelcomeView(currentScreen: $currentScreen)
                    .transition(.opacity)
            case .login:
                LoginView(currentScreen: $currentScreen)
                    .transition(.opacity)
            case .createAccount:
                CreateAccountView(currentScreen: $currentScreen)
                    .transition(.opacity)
            case .forgotPassword:
                ForgotPasswordView(currentScreen: $currentScreen)
                    .transition(.opacity)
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
                )
                .transition(.opacity)
            }
        }
        .background(WindowActivityObserver())
        .animation(.easeInOut(duration: 0.2), value: currentScreen)
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("SystemAppearanceChanged")))
        {
            _ in
            withAnimation(.easeInOut(duration: 0.5))
            {
                themeRefreshId = UUID()
            }
        }
        .onChange(of: currentScreen)
        {
            _oldValue, _newValue in
            if _newValue == .home && (_oldValue == .login || _oldValue == .createAccount)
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
                for: .navigateToSettingsRequested
            )
        )
        { _ in
            if currentScreen == .home
            {
                withAnimation(.easeInOut(duration: 0.2))
                {
                    selectedSection = .account
                }
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .navigateToHomeRequested
            )
        )
        { _ in
            if currentScreen == .home
            {
                withAnimation(.easeInOut(duration: 0.2))
                {
                    selectedSection = .overview
                }
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .navigateToStatsRequested
            )
        )
        { _ in
            if currentScreen == .home
            {
                withAnimation(.easeInOut(duration: 0.2))
                {
                    selectedSection = .stats
                }
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .navigateToAchievementsRequested
            )
        )
        { _ in
            if currentScreen == .home
            {
                withAnimation(.easeInOut(duration: 0.2))
                {
                    selectedSection = .achievements
                }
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
        {
            _notification in
            if let _set = _notification.object as? FlashcardSet
            {
                let _cardCount = getCardCountFromDatabase(for: _set)
                
                if _cardCount == 0
                {
                    return
                }
                
                pendingQuizSet = _set
                quizShuffle = true
                quizIncludeTermToDef = true
                quizIncludeDefToTerm = true
                quizAllowTypedAnswers = true
                quizAllowMultipleChoice = false
                quizQuestionCountText = "\(min(10, _cardCount))"
                showQuizOptions = true
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .startBlocksMode
            )
        )
        {
            _notification in
            if let _set = _notification.object as? FlashcardSet
            {
                blocksSet = _set
                withAnimation(.easeInOut(duration: 0.2))
                {
                    selectedSection = .blocks
                }
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .startTicTacToeMode
            )
        )
        {
            _notification in
            if let _set = _notification.object as? FlashcardSet
            {
                ticTacToeGameMode = .playerVsPlayer
                pendingTicTacToeSet = _set
                showTicTacToeOptions = true
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .startMemoryLadderMode
            )
        )
        {
            _notification in
            if let _set = _notification.object as? FlashcardSet
            {
                memoryLadderSet = _set
                withAnimation(.easeInOut(duration: 0.2))
                {
                    selectedSection = .memoryLadder
                }
            }
        }
        // quiz options sheet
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
                onStart:
                {
                    _count in
                    if let _set = pendingQuizSet,
                       let _session = buildQuizSession(
                            for: _set,
                            shuffle: quizShuffle,
                            includeTermToDef: quizIncludeTermToDef,
                            includeDefToTerm: quizIncludeDefToTerm,
                            allowTypedAnswers: quizAllowTypedAnswers,
                            allowMultipleChoice: quizAllowMultipleChoice,
                            questionCount: _count
                       )
                    {
                        quizSession = _session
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
        .sheet(isPresented: $showTicTacToeOptions)
        {
            TicTacToeOptionsSheet(
                deckName: pendingTicTacToeSet?.name ?? "",
                gameMode: $ticTacToeGameMode,
                onCancel: {
                    showTicTacToeOptions = false
                },
                onStart:
                {
                    if let _set = pendingTicTacToeSet
                    {
                        ticTacToeSet = _set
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
    
    private func buildQuizSession(
        for set: FlashcardSet,
        shuffle: Bool = true,
        includeTermToDef: Bool = true,
        includeDefToTerm: Bool = true,
        allowTypedAnswers: Bool = true,
        allowMultipleChoice: Bool = true,
        questionCount: Int? = nil
    ) -> QuizSession?
    {
        guard let _currentUsername = UserSession.currentUsername else
        {
            return nil
        }

        var _userId: Int? = nil
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            _userId = nil
        }

        var _database: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_database) == SQLITE_OK
        {
            defer
            {
                if let _db = _database
                {
                    sqlite3_close(_db)
                }
            }
            _ = sqlite3_exec(_database, "PRAGMA foreign_keys = ON;", nil, nil, nil)

            var _sqlStatement: OpaquePointer?
            let _userQuery = "SELECT id FROM users WHERE username=? LIMIT 1;"

            if sqlite3_prepare_v2(_database, _userQuery, -1, &_sqlStatement, nil) == SQLITE_OK
            {
                sqlite3_bind_text(_sqlStatement, 1, (_currentUsername as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(_sqlStatement) == SQLITE_ROW
                {
                    _userId = Int(sqlite3_column_int64(_sqlStatement, 0))
                }
                sqlite3_finalize(_sqlStatement)
            }
        }

        guard let _setFileURL = UserSession.getSetURL(for: set.name) else
        {
            return nil
        }
        let _loadedCards = MarkupParser.loadFlashcardsFromJSON(fileURL: _setFileURL)
        guard !_loadedCards.isEmpty else
        {
            return nil
        }

        // get setId for adaptive selection
        var _setId: Int? = nil
        if let _db = _database
        {
            var _stmt: OpaquePointer?
            let _setQuery = "SELECT id FROM flashcard_sets WHERE name=? LIMIT 1;"
            if sqlite3_prepare_v2(_db, _setQuery, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_text(_stmt, 1, (set.name as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _setId = Int(sqlite3_column_int64(_stmt, 0))
                }
                sqlite3_finalize(_stmt)
            }
        }

        // use adaptive selection if we have userId and setId
        let _selectedCards: [Flashcard]
        if let _uid = _userId, let _sid = _setId
        {
            let _flashcardIdMapping = AdaptiveCardSelector.createFlashcardIdMapping(
                userId: _uid,
                setId: _sid,
                flashcards: _loadedCards
            )
            let _sm2Snapshots = AdaptiveCardSelector.prefetchSM2Data(
                userId: _uid,
                setId: _sid
            )
            
            let _requestedCount = questionCount ?? _loadedCards.count
            let _count = max(1, min(_requestedCount, _loadedCards.count))
            
            _selectedCards = AdaptiveCardSelector.selectCards(
                flashcards: _loadedCards,
                flashcardIdMapping: _flashcardIdMapping,
                sm2Snapshots: _sm2Snapshots,
                count: _count,
                targetDifficulty: 0.7
            )
        }
        else
        {
            // fallback to random selection if no user/set data
            var _cards = _loadedCards
            if shuffle
            {
                _cards.shuffle()
            }
            let _requestedCount = questionCount ?? _cards.count
            let _count = max(1, min(_requestedCount, _cards.count))
            _selectedCards = Array(_cards.prefix(_count))
        }

        enum QuestionDirection
        {
            case termToDef
            case defToTerm
        }
        struct QuestionAnswer
        {
            let question: String
            let answer: String
            let questionMediaPath: String?
            let answerMediaPath: String?
            let direction: QuestionDirection
        }

        var _questionPool: [QuestionAnswer] = []
        if includeTermToDef
        {
            for _card in _selectedCards
            {
                _questionPool.append(QuestionAnswer(
                    question: _card.term,
                    answer: _card.definition,
                    questionMediaPath: _card.termMediaPath,
                    answerMediaPath: _card.definitionMediaPath,
                    direction: .termToDef
                ))
            }
        }
        if includeDefToTerm
        {
            for _card in _selectedCards
            {
                _questionPool.append(QuestionAnswer(
                    question: _card.definition,
                    answer: _card.term,
                    questionMediaPath: _card.definitionMediaPath,
                    answerMediaPath: _card.termMediaPath,
                    direction: .defToTerm
                ))
            }
        }
        guard !_questionPool.isEmpty else
        {
            return nil
        }

        // shuffle question pool if requested (after adaptive selection)
        if shuffle
        {
            _questionPool.shuffle()
        }

        let _selectedQuestions = _questionPool

        var _finalFlashcards: [Flashcard] = []
        for (_, _qa) in _selectedQuestions.enumerated()
        {
            // preserve media paths: question media goes to termMediaPath, answer media goes to definitionMediaPath
            let _flashcard = Flashcard(
                term: _qa.question,
                definition: _qa.answer,
                termMediaPath: _qa.questionMediaPath,
                definitionMediaPath: _qa.answerMediaPath
            )
            _finalFlashcards.append(_flashcard)
        }

        let _totalQuestionCount = _finalFlashcards.count
        return QuizSession(
            deckName: set.name,
            setName: set.name,
            userId: _userId,
            cards: _finalFlashcards,
            totalQuestions: _totalQuestionCount,
            allowTypedAnswers: allowTypedAnswers,
            allowMultipleChoice: allowMultipleChoice
        )
    }
}
