import SwiftUI
import Foundation
import SQLite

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


struct ContentView: SwiftUI.View
{
    @StateObject private var loginPersistence = LoginPersistence.shared
    @State private var currentScreen: AppScreen
    @ObservedObject private var settingsManager = UserSettingsManager.shared
    @State private var themeRefreshId: UUID = UUID()

    init()
    {
        let _loginManager = LoginPersistence.shared
        if _loginManager.hasValidRememberedLogin, //OBJECTIVE UA-2.4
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

    private func animateSection(_ section: HomeSection)
    {
        withAnimation(.easeInOut(duration: 0.2))
        {
            selectedSection = section
        }
    }

    // gets card count from database
    private func getCardCountFromDatabase(for set: FlashcardSet) -> Int
    {
        let _tempCurrentUsername = UserSession.currentUsername
        if !(_tempCurrentUsername == nil)
        {
            return 0
        }
        let _currentUsername = _tempCurrentUsername!
        let _tempSetFilePath = UserSession.getSetURL(for: set.name)
        if !(_tempSetFilePath == nil)
        {
            return 0
        }
        let _setFilePath = _tempSetFilePath!

        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            return 0
        }
        do
        {
            let _database = try Connection(DatabaseManager.databaseURL.path)
            try _database.run("PRAGMA foreign_keys = ON;")

            let _userStatement = try _database.prepare("SELECT id FROM users WHERE username=? LIMIT 1;", _currentUsername)
            let _tempUserRow = _userStatement.makeIterator().next()
            if !(_tempUserRow == nil)
            {
                return 0
            }
            let _userRow = _tempUserRow!
            let _tempUserId = _userRow[0] as? Int64
            if !(_tempUserId == nil)
            {
                return 0
            }
            let _userId = _tempUserId!
            if !(_userId != 0)
            {
                return 0
            }

            let _setStatement = try _database.prepare("SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;", _userId, _setFilePath.path)
            let _tempSetRow = _setStatement.makeIterator().next()
            if !(_tempSetRow == nil)
            {
                return 0
            }
            let _setRow = _tempSetRow!
            let _tempSetId = _setRow[0] as? Int64
            if !(_tempSetId == nil)
            {
                return 0
            }
            let _setId = _tempSetId!
            if !(_setId != 0)
            {
                return 0
            }

            let _countStatement = try _database.prepare("SELECT COUNT(*) FROM flashcards WHERE set_id=?;", _setId)
            let _tempCountRow = _countStatement.makeIterator().next()
            if !(_tempCountRow == nil)
            {
                return 0
            }
            let _countRow = _tempCountRow!

            if let _count = _countRow[0] as? Int64 { return Int(_count) }
            if let _count = _countRow[0] as? Int { return _count }
            return 0
        }
        catch
        {
            return 0
        }
    }

    var body: some SwiftUI.View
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
                HomeView(currentScreen: $currentScreen, selectedSection: $selectedSection, editingSetForNewSet: $editingSetForNewSet, reviewingSet: $reviewingSet, quizSession: $quizSession, blocksSet: $blocksSet, ticTacToeSet: $ticTacToeSet, memoryLadderSet: $memoryLadderSet, showQuizOptions: $showQuizOptions, pendingQuizSet: $pendingQuizSet, quizShuffle: $quizShuffle, quizIncludeTermToDef: $quizIncludeTermToDef, quizIncludeDefToTerm: $quizIncludeDefToTerm, quizAllowTypedAnswers: $quizAllowTypedAnswers, quizAllowMultipleChoice: $quizAllowMultipleChoice, quizQuestionCountText: $quizQuestionCountText, showTicTacToeOptions: $showTicTacToeOptions, pendingTicTacToeSet: $pendingTicTacToeSet, ticTacToeGameMode: $ticTacToeGameMode)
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
        .onReceive(NotificationCenter.default.publisher(for: .navigateToAllSetsRequested)) { _ in
            animateSection(.allSets)
        }
        .onReceive(NotificationCenter.default.publisher(for: .navigateToSettingsRequested)) { _ in
            if currentScreen == .home { animateSection(.account) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .navigateToHomeRequested)) { _ in
            if currentScreen == .home { animateSection(.overview) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .navigateToStatsRequested)) { _ in
            if currentScreen == .home { animateSection(.stats) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .navigateToAchievementsRequested)) { _ in
            if currentScreen == .home { animateSection(.achievements) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .navigateToNewSetRequested)) { _notification in
            editingSetForNewSet = _notification.object as? FlashcardSet
            animateSection(.newSet)
        }
        .onReceive(NotificationCenter.default.publisher(for: .startFlashcardMode)) { _notification in
            if let _set = _notification.object as? FlashcardSet
            {
                reviewingSet = _set
                animateSection(.review)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .startQuizMode))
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
        .onReceive(NotificationCenter.default.publisher(for: .startBlocksMode))
        {
            _notification in
            if let _set = _notification.object as? FlashcardSet
            {
                blocksSet = _set
                animateSection(.blocks)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .startTicTacToeMode))
        {
            _notification in
            if let _set = _notification.object as? FlashcardSet
            {
                ticTacToeGameMode = .playerVsPlayer
                pendingTicTacToeSet = _set
                showTicTacToeOptions = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .startMemoryLadderMode))
        {
            _notification in
            if let _set = _notification.object as? FlashcardSet
            {
                memoryLadderSet = _set
                animateSection(.memoryLadder)
            }
        }
        // quiz options sheet
        .sheet(isPresented: $showQuizOptions)
        {
            QuizOptionsSheet(deckName: pendingQuizSet?.name ?? "", flashcardSet: pendingQuizSet, shuffle: $quizShuffle,
                includeTermToDef: $quizIncludeTermToDef, includeDefToTerm: $quizIncludeDefToTerm,
                allowTypedAnswers: $quizAllowTypedAnswers, allowMultipleChoice: $quizAllowMultipleChoice,
                questionCountText: $quizQuestionCountText, onCancel: {
                    showQuizOptions = false
                }, onStart:
                {
                    _count in
                    if let _set = pendingQuizSet,
                       let _session = buildQuizSession(for: _set, shuffle: quizShuffle, includeTermToDef: quizIncludeTermToDef, includeDefToTerm: quizIncludeDefToTerm, allowTypedAnswers: quizAllowTypedAnswers, allowMultipleChoice: quizAllowMultipleChoice, questionCount: _count)
                    {
                        quizSession = _session
                        animateSection(.quiz)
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
            TicTacToeOptionsSheet(deckName: pendingTicTacToeSet?.name ?? "", gameMode: $ticTacToeGameMode, onCancel: {
                showTicTacToeOptions = false
            }, onStart:
            {
                if let _set = pendingTicTacToeSet
                {
                    ticTacToeSet = _set
                    animateSection(.ticTacToe)
                }
                showTicTacToeOptions = false
            })
            .frame(maxWidth: 400)
            .presentationCornerRadius(20)
            .presentationBackground(.clear)
        }
    }

    // builds quiz session
    private func buildQuizSession(for set: FlashcardSet, shuffle: Bool = true, includeTermToDef: Bool = true, includeDefToTerm: Bool = true, allowTypedAnswers: Bool = true, allowMultipleChoice: Bool = true, questionCount: Int? = nil) -> QuizSession?
    {
        let _tempCurrentUsername2 = UserSession.currentUsername
        if !(_tempCurrentUsername2 == nil)
        {
            return nil
        }
        let _currentUsername = _tempCurrentUsername2!
        var _userId: Int? = nil
        do {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch {
            _userId = nil
        }
        var _database: Connection? = nil
        do {
            let _openedDatabase = try Connection(DatabaseManager.databaseURL.path)
            try _openedDatabase.run("PRAGMA foreign_keys = ON;")
            _database = _openedDatabase
            let _userQuery =
                """
                SELECT id
                FROM users
                WHERE username=?
                LIMIT 1;
                """

            let _userStatement = try _openedDatabase.prepare(_userQuery, _currentUsername)
            if let _row = _userStatement.makeIterator().next(), let id64 = _row[0] as? Int64 {
                _userId = Int(id64)
            }
        }
        catch {
            _database = nil
            _userId = nil
        }
        let _tempSetFileURL = UserSession.getSetURL(for: set.name)
        if !(_tempSetFileURL == nil)
        {
            return nil
        }
        let _setFileURL = _tempSetFileURL!
        let _loadedCards = MarkupParser.loadFlashcardsFromJSON(fileURL: _setFileURL)
        var _setId: Int? = nil
        if let _database = _database {
            do {
                let _setQuery =
                    """
                    SELECT id
                    FROM flashcard_sets
                    WHERE name=?
                    LIMIT 1;
                    """

                let _setStatement = try _database.prepare(_setQuery, set.name)
                if let _row = _setStatement.makeIterator().next(), let id64 = _row[0] as? Int64 {
                    _setId = Int(id64)
                }
            }
            catch { _setId = nil }
        }
	        let _selectedCards: [Flashcard]
	        if let _userID = _userId, let _sid = _setId {
	            let _flashcardIdMapping = AdaptiveCardSelector.findFlashcardID(setId: _sid, flashcards: _loadedCards)
            let _flashcardSM2Progress = AdaptiveCardSelector.getSM2FlashcardData(userId: _userID, setId: _sid)
            let _requestedCount = questionCount ?? _loadedCards.count
            let _count = max(1, min(_requestedCount, _loadedCards.count))
            _selectedCards = AdaptiveCardSelector.selectCards(flashcards: _loadedCards, flashcardIdMapping: _flashcardIdMapping, flashcardSM2Progress: _flashcardSM2Progress, count: _count, targetDifficulty: 0.7)
        } else {
            var _cards = _loadedCards
            if shuffle { _cards.shuffle() }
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
            let _question: String
            let _answer: String
            let _questionMediaPath: String?
            let _answerMediaPath: String?
            let _direction: QuestionDirection
        }
        var _questionPool: [QuestionAnswer] = []
        if includeTermToDef {
            for _card in _selectedCards {
                _questionPool.append(QuestionAnswer(_question: _card.term, _answer: _card.definition, _questionMediaPath: _card.termMediaPath, _answerMediaPath: _card.definitionMediaPath, _direction: .termToDef))
            }
        }
        if includeDefToTerm {
            for _card in _selectedCards {
                _questionPool.append(QuestionAnswer(_question: _card.definition, _answer: _card.term, _questionMediaPath: _card.definitionMediaPath, _answerMediaPath: _card.termMediaPath, _direction: .defToTerm))
            }
        }
        if shuffle
        {
            _questionPool.shuffle()
        }

        let _requestedCount = questionCount ?? _questionPool.count
        let _questionCount = max(1, min(_requestedCount, _questionPool.count))
        let _selectedQuestions: [QuestionAnswer]
        if _questionPool.count > _questionCount
        {
            _selectedQuestions = Array(_questionPool.prefix(_questionCount))
        }
        else
        {
            _selectedQuestions = _questionPool
        }
        var _finalFlashcards: [Flashcard] = []
        for (_, _qa) in _selectedQuestions.enumerated() {
            let _flashcard = Flashcard(term: _qa._question, definition: _qa._answer, termMediaPath: _qa._questionMediaPath, definitionMediaPath: _qa._answerMediaPath)
            _finalFlashcards.append(_flashcard)
        }
        let _totalQuestionCount = _finalFlashcards.count
        return QuizSession(deckName: set.name, setName: set.name, userId: _userId, cards: _finalFlashcards, totalQuestions: _totalQuestionCount, allowTypedAnswers: allowTypedAnswers, allowMultipleChoice: allowMultipleChoice)
    }
}
