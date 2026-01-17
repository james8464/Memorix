// humanised

import Foundation
import SwiftUI
import SQLite

struct HomeView: SwiftUI.View
{
    @SwiftUI.Binding var currentScreen: AppScreen
    @SwiftUI.Binding var selectedSection: HomeSection
    @SwiftUI.Binding var editingSetForNewSet: FlashcardSet?
    @SwiftUI.Binding var reviewingSet: FlashcardSet?
    @SwiftUI.Binding var quizSession: QuizSession?
    @SwiftUI.Binding var blocksSet: FlashcardSet?
    @SwiftUI.Binding var ticTacToeSet: FlashcardSet?
    @SwiftUI.Binding var memoryLadderSet: FlashcardSet?
    @SwiftUI.Binding var showQuizOptions: Bool
    @SwiftUI.Binding var pendingQuizSet: FlashcardSet?
    @SwiftUI.Binding var quizShuffle: Bool
    @SwiftUI.Binding var quizIncludeTermToDef: Bool
    @SwiftUI.Binding var quizIncludeDefToTerm: Bool
    @SwiftUI.Binding var quizAllowTypedAnswers: Bool
    @SwiftUI.Binding var quizAllowMultipleChoice: Bool
    @SwiftUI.Binding var quizQuestionCountText: String
    @SwiftUI.Binding var showTicTacToeOptions: Bool
    @SwiftUI.Binding var pendingTicTacToeSet: FlashcardSet?
    @SwiftUI.Binding var ticTacToeGameMode: TicTacToeGameMode
    
    @State private var dashboardStats: DashboardStats?
    @State private var recentSets: [SetCardInfo] = []
    @State private var recentAchievement: AchievementInfo?
    
    @State private var showStreakDetail = false
    @State private var showQuestionsDetail = false
    @State private var showDueCardsDetail = false
    @State private var activeDays: Set<String> = []
    @State private var setsWithDueCards: [DueCardSetInfo] = []
    
    @State private var hoveringStreak = false
    @State private var hoveringQuestions = false
    @State private var hoveringAchievement = false
    
    @StateObject private var settingsManager = UserSettingsManager.shared
    @State private var homeContentDisplay: HomeContentOption = .recent
    @State private var isFirstAppearance: Bool = true
    @Environment(\.colorScheme) private var colorScheme
    
    // animated binding wrapper to ensure sidebar navigation has smooth transitions
    private var animatedSelectedSection: SwiftUI.Binding<HomeSection>
    {
        Binding(
            get: { selectedSection },
            set: { _newValue in
                if !isFirstAppearance
                {
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        selectedSection = _newValue
                    }
                }
                else
                {
                    selectedSection = _newValue
                }
            }
        )
    }
    
    var body: some SwiftUI.View
    {
        NavigationSplitView
        {
            AppSidebar(selectedSection: animatedSelectedSection)
        } detail: {
        ZStack
        {
            AppColors.background
                .ignoresSafeArea()

                mainContent()
                    .id(selectedSection)
                    .contentTransition(.opacity)
                    .frame(
                        maxWidth: .infinity,
                        maxHeight: .infinity,
                        alignment: .topLeading
                    )
                    .padding(.top, 24)
                    .padding(.trailing, 16)
                    .animation(
                        .easeInOut(duration: 0.2),
                        value: selectedSection
                    )
            }
            .ignoresSafeArea(.container, edges: .top)
            .transaction
            { transaction in
                if isFirstAppearance && transaction.animation != nil
                {
                    transaction.animation = nil
                }
            }
        }
        .constrainSidebarWidth(minWidth: 220, maxWidth: 300)
        .onAppear
        {
            homeContentDisplay = settingsManager.settings.homeContentDisplay
            loadDashboardData()
            // mark that we've appeared, so future animations work normally
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1)
            {
                isFirstAppearance = false
            }
        }
        .onChange(of: selectedSection)
        { _, newSection in
            // refresh data whenever user navigates to overview/home section
            if newSection == .overview
            {
                loadDashboardData()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .navigateToAchievementsRequested))
        { _ in
            withAnimation(.easeInOut(duration: 0.2))
            {
                selectedSection = .achievements
            }
        }
    }
    
    // loads dashboard statistics and recent sets from database
    private func loadDashboardData()
    {
        DispatchQueue.global(qos: .userInitiated).async
        {
            let _stats = fetchDashboardStats()
            let _sets = fetchSets(option: homeContentDisplay)
            let _achievement = fetchRecentAchievement()
            
            DispatchQueue.main.async
            {
                dashboardStats = _stats
                recentSets = _sets
                recentAchievement = _achievement
                if let _stats = _stats
                {
                    activeDays = _stats.activeDays
                }
                else if let _username = UserSession.currentUsername,
                         let _userId = getUserID(username: _username)
                {
                    // Fallback to get active days if stats failed
                    activeDays = StreakTracker.shared.getActiveDays(userId: _userId)
                }
            }
        }
    }
    
    // fetches dashboard statistics from database
    private func fetchDashboardStats() -> DashboardStats?
    {
        guard let _username = UserSession.currentUsername else { return nil }
        
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
            
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else { return nil }
            _ = try? _db.run("PRAGMA foreign_keys = ON;")
            
            // get user id
            var _userId: Int64 = 0
            if let _row = (try? _db.prepare("SELECT id FROM users WHERE username = ? LIMIT 1;", [_username]))?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    _userId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _userId = Int64(_id)
                }
            }
            
            guard _userId != 0 else { return nil }
            
            // calculate due cards today (across all sets)
            var _dueFlashcardIds: Set<Int64> = []
            let _now = ISO8601DateFormatter().string(from: Date())
            if let _stmt = try? _db.prepare("SELECT flashcard_id, next_due_at FROM flashcard_progress WHERE user_id=?;", [_userId])
            {
                for _row in _stmt
                {
                    if let _flashcardId = _row[0] as? Int64
                    {
                        if let _dueAt = _row[1] as? String
                        {
                            if _dueAt <= _now
                            {
                                _dueFlashcardIds.insert(_flashcardId)
                            }
                        }
                        else
                        {
                            _dueFlashcardIds.insert(_flashcardId)
                        }
                    }
                    else if let _flashcardId = _row[0] as? Int
                    {
                        let _id = Int64(_flashcardId)
                        if let _dueAt = _row[1] as? String
                        {
                            if _dueAt <= _now
                            {
                                _dueFlashcardIds.insert(_id)
                            }
                        }
                        else
                        {
                            _dueFlashcardIds.insert(_id)
                        }
                    }
                }
            }
            let _dueToday = Int64(_dueFlashcardIds.count)
            
            // calculate new cards (never reviewed)
            var _newCards: Int64 = 0
            var _allFlashcardIds: Set<Int64> = []
            
            // get all set IDs
            var _setIds: [Int64] = []
            if let _stmt = try? _db.prepare("SELECT id FROM flashcard_sets WHERE user_id=?;", [_userId])
            {
                for _row in _stmt
                {
                    if let _id = _row[0] as? Int64
                    {
                        _setIds.append(_id)
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _setIds.append(Int64(_id))
                    }
                }
            }
            
            // get flashcard IDs for each set
            for _setId in _setIds
            {
                if let _stmt = try? _db.prepare("SELECT id FROM flashcards WHERE set_id=?;", [_setId])
                {
                    for _row in _stmt
                    {
                        if let _id = _row[0] as? Int64
                        {
                            _allFlashcardIds.insert(_id)
                        }
                        else if let _id = _row[0] as? Int
                        {
                            _allFlashcardIds.insert(Int64(_id))
                        }
                    }
                }
            }
            
            // count cards with no progress
            for _flashcardId in _allFlashcardIds
            {
                if (try? _db.prepare("SELECT id FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;", [_userId, _flashcardId]))?.makeIterator().next() == nil
                {
                    _newCards += 1
                }
            }
            
            // calculate streak
            let _streak = StreakTracker.shared.getStreak(userId: Int(_userId))
            
            // calculate total questions answered
            var _quizTotal: Int64 = 0
            if let _row = (try? _db.prepare("SELECT SUM(questions_total) FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
               let _total = _row[0] as? Int64
            {
                _quizTotal = _total
            }
            else if let _row = (try? _db.prepare("SELECT SUM(questions_total) FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
                    let _total = _row[0] as? Int
            {
                _quizTotal = Int64(_total)
            }
            
            var _frTotal: Int64 = 0
            if let _row = (try? _db.prepare("SELECT SUM(cards_reviewed) FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
               let _total = _row[0] as? Int64
            {
                _frTotal = _total
            }
            else if let _row = (try? _db.prepare("SELECT SUM(cards_reviewed) FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
                    let _total = _row[0] as? Int
            {
                _frTotal = Int64(_total)
            }
            
            var _blocksTotal: Int64 = 0
            if let _row = (try? _db.prepare("SELECT SUM(questions_total) FROM blocks_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
               let _total = _row[0] as? Int64
            {
                _blocksTotal = _total
            }
            else if let _row = (try? _db.prepare("SELECT SUM(questions_total) FROM blocks_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
                    let _total = _row[0] as? Int
            {
                _blocksTotal = Int64(_total)
            }
            
            let _totalQuestions = _quizTotal + _frTotal + _blocksTotal
            
            // calculate total minutes played
            var _quizDuration: Double = 0.0
            if let _row = (try? _db.prepare("SELECT SUM(duration_sec) FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
               let _dur = _row[0] as? Double
            {
                _quizDuration = _dur
            }
            else if let _row = (try? _db.prepare("SELECT SUM(duration_sec) FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
                    let _dur = _row[0] as? Int64
            {
                _quizDuration = Double(_dur)
            }
            
            var _frDuration: Double = 0.0
            if let _row = (try? _db.prepare("SELECT SUM(duration_sec) FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
               let _dur = _row[0] as? Double
            {
                _frDuration = _dur
            }
            else if let _row = (try? _db.prepare("SELECT SUM(duration_sec) FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL;", [_userId]))?.makeIterator().next(),
                    let _dur = _row[0] as? Int64
            {
                _frDuration = Double(_dur)
            }
            
            let _totalSeconds = _quizDuration + _frDuration
            let _totalMinutes = _totalSeconds / 60.0
            
            return DashboardStats(
                dueToday: Int(_dueToday),
                newCards: Int(_newCards),
                streak: _streak,
                totalQuestions: Int(_totalQuestions),
                totalMinutes: Int(_totalMinutes),
                activeDays: StreakTracker.shared.getActiveDays(userId: Int(_userId))
            )
        }
        catch
        {
            return nil
        }
    }
    
    // Helper to get user ID from username
    private func getUserID(username: String) -> Int?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
            
            guard let db = try? Connection(DatabaseManager.databaseURL.path) else { return nil }
            _ = try? db.run("PRAGMA foreign_keys = ON;")
            
            if let _row = (try? db.prepare("SELECT id FROM users WHERE username = ? LIMIT 1;", [username]))?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    return Int(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    return _id
                }
            }
            
            return nil
        }
        catch
        {
            return nil
        }
    }
    
    // fetches flashcard sets from database based on the selected option
    private func fetchSets(option: HomeContentOption) -> [SetCardInfo]
    {
        guard let _username = UserSession.currentUsername else { return [] }
        
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
            
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else { return [] }
            _ = try? _db.run("PRAGMA foreign_keys = ON;")
            
            // get user id
            var _userId: Int64 = 0
            if let _row = (try? _db.prepare("SELECT id FROM users WHERE username = ? LIMIT 1;", [_username]))?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    _userId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _userId = Int64(_id)
                }
            }
            
            guard _userId != 0 else { return [] }
            
            // get all flashcard sets for this user
            var _allSets: [(id: Int64, name: String, updatedAt: String)] = []
            if let _stmt = try? _db.prepare("SELECT id, name, updated_at FROM flashcard_sets WHERE user_id=?;", [_userId])
            {
                for _row in _stmt
                {
                    if let _setId = _row[0] as? Int64,
                       let _name = _row[1] as? String,
                       let _updatedAt = _row[2] as? String
                    {
                        _allSets.append((id: _setId, name: _name, updatedAt: _updatedAt))
                    }
                    else if let _setId = _row[0] as? Int,
                            let _name = _row[1] as? String,
                            let _updatedAt = _row[2] as? String
                    {
                        _allSets.append((id: Int64(_setId), name: _name, updatedAt: _updatedAt))
                    }
                }
            }
            
            // for each set, get additional stats
            var _setsWithStats: [(set: (id: Int64, name: String, updatedAt: String), dueToday: Int64, cardCount: Int64, reviewedCount: Int64)] = []
            
            for _set in _allSets
            {
                // get card count
                var _cardCount: Int64 = 0
                if let _row = (try? _db.prepare("SELECT COUNT(*) FROM flashcards WHERE set_id=?;", [_set.id]))?.makeIterator().next()
                {
                    if let _count = _row[0] as? Int64
                    {
                        _cardCount = _count
                    }
                    else if let _count = _row[0] as? Int
                    {
                        _cardCount = Int64(_count)
                    }
                }
                
                // get progress data
                var _dueToday: Int64 = 0
                if let _row = (try? _db.prepare("SELECT cards_due_today FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;", [_userId, _set.id]))?.makeIterator().next()
                {
                    if let _due = _row[0] as? Int64
                    {
                        _dueToday = _due
                    }
                    else if let _due = _row[0] as? Int
                    {
                        _dueToday = Int64(_due)
                    }
                }
                
                // get reviewed count - get all flashcard IDs first
                var _flashcardIds: [Int64] = []
                if let _stmt = try? _db.prepare("SELECT id FROM flashcards WHERE set_id=?;", [_set.id])
                {
                    for _row in _stmt
                    {
                        if let _id = _row[0] as? Int64
                        {
                            _flashcardIds.append(_id)
                        }
                        else if let _id = _row[0] as? Int
                        {
                            _flashcardIds.append(Int64(_id))
                        }
                    }
                }
                
                // count how many have progress records
                var _reviewedCount: Int64 = 0
                for _flashcardId in _flashcardIds
                {
                    if (try? _db.prepare("SELECT id FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;", [_userId, _flashcardId]))?.makeIterator().next() != nil
                    {
                        _reviewedCount += 1
                    }
                }
                
                _setsWithStats.append((set: _set, dueToday: _dueToday, cardCount: _cardCount, reviewedCount: _reviewedCount))
            }
            
            // sort based on option
            switch option
            {
            case .recent:
                _setsWithStats.sort { $0.set.updatedAt > $1.set.updatedAt }
            case .oldest:
                _setsWithStats.sort { $0.set.updatedAt < $1.set.updatedAt }
            case .recommended:
                _setsWithStats.sort
                {
                    let _due0 = $0.dueToday
                    let _due1 = $1.dueToday
                    if _due0 != _due1
                    {
                        return _due0 > _due1
                    }
                    let _progress0 = $0.cardCount > 0 ? Double($0.reviewedCount) / Double($0.cardCount) : 0.0
                    let _progress1 = $1.cardCount > 0 ? Double($1.reviewedCount) / Double($1.cardCount) : 0.0
                    return _progress0 < _progress1
                }
            }
            
            // take first 6 and convert to SetCardInfo
            var _sets: [SetCardInfo] = []
            let _limit = min(6, _setsWithStats.count)
            for _i in 0..<_limit
            {
                let _item = _setsWithStats[_i]
                let _new = _item.cardCount > _item.reviewedCount ? _item.cardCount - _item.reviewedCount : 0
                let _progress = _item.cardCount > 0 ? Double(_item.reviewedCount) / Double(_item.cardCount) : 0.0
                
                _sets.append(SetCardInfo(
                    id: Int(_item.set.id),
                    name: _item.set.name,
                    due: Int(_item.dueToday),
                    new: Int(_new),
                    progress: _progress
                ))
            }
            
            return _sets
        }
        catch
        {
            return []
        }
    }
    
    // fetches the most recent achievement unlocked by the user
    private func fetchRecentAchievement() -> AchievementInfo?
    {
        guard let _username = UserSession.currentUsername else { return nil }
        
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
            
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else { return nil }
            _ = try? _db.run("PRAGMA foreign_keys = ON;")
            
            // get user id
            var _userId: Int64 = 0
            if let _row = (try? _db.prepare("SELECT id FROM users WHERE username = ? LIMIT 1;", [_username]))?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    _userId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _userId = Int64(_id)
                }
            }
            
            guard _userId != 0 else { return nil }
            
            // get most recent achievement
            var _achievementId: Int64 = 0
            if let _row = (try? _db.prepare("SELECT achievement_id, unlocked_at FROM user_achievements WHERE user_id=? ORDER BY unlocked_at DESC LIMIT 1;", [_userId]))?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    _achievementId = _id
                }
                else if let _id = _row[0] as? Int
                {
                    _achievementId = Int64(_id)
                }
            }
            
            if _achievementId != 0
            {
                // get achievement details
                if let _row = (try? _db.prepare("SELECT key, title, description, icon, points FROM achievements WHERE id=? LIMIT 1;", [_achievementId]))?.makeIterator().next()
                {
                    if let _key = _row[0] as? String,
                       let _title = _row[1] as? String,
                       let _rawDesc = _row[2] as? String,
                       let _icon = _row[3] as? String
                    {
                        let _description = capitaliseFirst(_rawDesc)
                        var _points = 0
                        if let _p = _row[4] as? Int64
                        {
                            _points = Int(_p)
                        }
                        else if let _p = _row[4] as? Int
                        {
                            _points = _p
                        }
                        
                        return AchievementInfo(
                            key: _key,
                            title: _title,
                            description: _description,
                            icon: _icon,
                            points: _points
                        )
                    }
                }
            }
            
            return nil
        }
        catch
        {
            return nil
        }
    }
    
    // capitalises the first character of a sentence
    private func capitaliseFirst(_ s: String) -> String
    {
        guard let first = s.first else { return s }
        return String(first).uppercased() + s.dropFirst()
    }

    // renders the main content area for the selected section
    @ViewBuilder
    private func mainContent() -> some SwiftUI.View
    {
        switch selectedSection
        {
        case .search:
            searchContent
            
        case .overview:
            overviewContent

        case .allSets:
            AllSetsView()

        case .newSet:
            NewSetView(
                editingSet: editingSetForNewSet,
                onBack: {
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        selectedSection = .allSets
                        editingSetForNewSet = nil
                    }
                }
            )

        case .stats:
            UnifiedStatsView()

        case .achievements:
            AchievementsView()

        case .account:
            SettingsView(currentScreen: $currentScreen)

        case .review:
            if let _set = reviewingSet
            {
                FlashcardReview(
                    set: _set,
                    onBack: {
                        withAnimation(.easeInOut(duration: 0.2))
                        {
                            selectedSection = .allSets
                            reviewingSet = nil
                        }
                    }
                )
            }
            else
            {
                emptyStateView(message: "No set selected")
            }

        case .quiz:
            if let _session = quizSession {
                QuizView(
                    session: _session,
                    onBack: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedSection = .allSets
                            quizSession = nil
                        }
                    },
                    onDone: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedSection = .allSets
                            quizSession = nil
                        }
                    }
                )
            } else {
                emptyStateView(message: "No quiz session")
            }
            
        case .blocks:
            if let _set = blocksSet {
                BlocksView(
                    set: _set,
                    onBack: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedSection = .allSets
                            blocksSet = nil
                        }
                    }
                )
            } else {
                emptyStateView(message: "No set selected")
            }
            
        case .ticTacToe:
            if let _set = ticTacToeSet {
                TicTacToeView(
                    set: _set,
                    gameMode: ticTacToeGameMode,
                    onBack: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedSection = .allSets
                            ticTacToeSet = nil
                        }
                    }
                )
            } else {
                emptyStateView(message: "No set selected")
            }
            
        case .memoryLadder:
            if let _set = memoryLadderSet {
                MemoryLadder(
                    set: _set,
                    onBack: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedSection = .allSets
                            memoryLadderSet = nil
                        }
                    }
                )
            } else {
                emptyStateView(message: "No set selected")
            }
        }
    }
    
    // search content view - enhanced full-screen search experience
    private var searchContent: some SwiftUI.View
    {
        Search(
            username: UserSession.currentUsername,
            onSelect: { hit in
                // Navigation is handled by SearchNavigationCoordinator
                // Switch to appropriate view based on hit type
                withAnimation(.easeInOut(duration: 0.2))
                {
                    if hit.type == "achievement"
                    {
                        selectedSection = .achievements
                    }
                    else
                    {
                        selectedSection = .allSets
                    }
                }
            }
        )
        .onReceive(NotificationCenter.default.publisher(for: .navigateToAchievementsRequested))
        { notification in
            withAnimation(.easeInOut(duration: 0.2))
            {
                selectedSection = .achievements
            }
        }
    }
    
    // overview dashboard content
    private var overviewContent: some SwiftUI.View
    {
        ZStack(alignment: .topLeading)
    {
        ScrollView
        {
                VStack(alignment: .leading, spacing: 32)
            {
                // Greeting card (time-based greeting with quick stats)
                if let _stats = dashboardStats
                {
                    greetingCard(stats: _stats)
                }
                
                // Quick actions
                quickActionsSection
                
                // Recent sets
                if recentSets.isEmpty
                {
                    emptySetsState
                }
                else if recentSets.count < 3
                {
                    recentSetsCompactLayout
                }
                else
                {
                    recentSetsSection
                }
                
                // Widgets section (streak, questions, recent achievement)
                if let _stats = dashboardStats
                {
                    widgetsSection(stats: _stats)
                }
                
                    Spacer(minLength: 32)
            }
                .padding(.horizontal, 24)
                .padding(.top, 88)
                .padding(.bottom, 32)
        }
        .scrollIndicators(.never)
            
            // Top bar with title, search and profile
            VStack(alignment: .leading, spacing: 0)
            {
                HStack(alignment: .center)
                {
                    Text("Dashboard")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .foregroundStyle(AppColors.primaryText)
                    
                    Spacer()
                    
                    AppSearchBar
                    { _hit in
                    }
                    .frame(maxWidth: 360)
                    
                    Button
                    {
                        withAnimation(.easeInOut(duration: 0.2))
                        {
                            selectedSection = .account
                        }
                    }
                    label:
                    {
                        ProfilePill(
                            username: UserSession.currentUsername ?? "guest"
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.bottom, 16)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .zIndex(1001)
        }
        .ignoresSafeArea(.container, edges: .top)
    }
    
    // Greeting card with quick stats (compact, thin version)
    private func greetingCard(stats: DashboardStats) -> some SwiftUI.View
    {
        HStack(alignment: .center, spacing: 24)
        {
            // Greeting icon
            ZStack
            {
                Circle()
                    .frame(width: 56, height: 56)
                    .glassEffect(
                        .regular.interactive(),
                        in: .circle
                    )
                    .overlay(
                        Circle()
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
                
                Image(systemName: "sparkles")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(AppColors.accentColor)
            }
            
            // Greeting text
            VStack(alignment: .leading, spacing: 8)
            {
                Text(greetingText)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                
                Text("Let's keep your learning streak going")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textOpacity70)
            }
            
            Spacer()
            
            // Compact stat pills
            HStack(spacing: 16)
            {
                Button
                {
                    loadSetsWithDueCards()
                    showDueCardsDetail = true
                }
                label:
            {
                statPill(
                    title: "Due Today",
                    value: "\(stats.dueToday)",
                    icon: "clock.fill",
                    color: .orange
                )
                }
                .buttonStyle(.plain)
                
                statPill(
                    title: "New",
                    value: "\(stats.newCards)",
                    icon: "sparkles",
                    color: .blue
                )
                
                Button
                {
                    showStreakDetail = true
                }
                label:
                {
                statPill(
                    title: "Streak",
                    value: stats.streak > 0 ? "\(stats.streak)d" : "0d",
                    icon: "flame.fill",
                    color: stats.streak > 0 ? .red : AppColors.textOpacity60
                )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(24)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .shadow(
                    color: AppColors.textShadowColor,
                    radius: 20,
                    x: 0,
                    y: 12
                )
        )
    }
    
    // Time-based greeting text
    private var greetingText: String
    {
        let _hour = Calendar.current.component(.hour, from: Date())
        switch _hour
        {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Good night"
        }
    }

    // Renders a stat pill for quick stats
    @ViewBuilder
    private func statPill(
        title: String,
        value: String,
        icon: String,
        color: Color
    ) -> some SwiftUI.View
    {
        VStack(spacing: 6)
        {
            HStack(spacing: 8)
            {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(color)
                
                Text(value)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(AppColors.primaryText)
            }
            
            Text(title)
                .font(.caption)
                .foregroundStyle(AppColors.textOpacity70)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    // widgets section (streak, questions, recent achievement)
    private func widgetsSection(stats: DashboardStats) -> some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            Text("Overview")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundStyle(AppColors.primaryText)
            
            HStack(spacing: 16)
            {
                // streak widget
                Button
                {
                    showStreakDetail = true
                }
                label:
                {
                    streakWidget(days: stats.streak)
                }
                .buttonStyle(.plain)
                
                // stats widget (questions or time)
                Button
                {
                    showQuestionsDetail = true
                }
                label:
                {
                    statsWidget(
                        questions: stats.totalQuestions,
                        minutes: stats.totalMinutes
                    )
                }
                .buttonStyle(.plain)
                
                // recent achievement widget
                if let _achievement = recentAchievement
                {
                    Button
                    {
                        withAnimation(.easeInOut(duration: 0.2))
                        {
                            selectedSection = .achievements
                        }
                    }
                    label:
                    {
                        achievementWidget(achievement: _achievement)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(isPresented: $showStreakDetail)
        {
            StreakDetailView(activeDays: activeDays, streak: stats.streak)
        }
        .sheet(isPresented: $showQuestionsDetail)
        {
            QuestionsDetailView(
                totalQuestions: stats.totalQuestions,
                totalMinutes: stats.totalMinutes
            )
        }
        .sheet(isPresented: $showDueCardsDetail)
        {
            DueCardsDetailView(sets: setsWithDueCards) { setName in
                showDueCardsDetail = false
                navigateToSet(setName: setName)
            }
        }
    }
    
    
    // prominent streak widget - standardized per HIG
    private func streakWidget(days: Int) -> some SwiftUI.View
    {
        VStack(spacing: 20)
        {
            Image(systemName: "flame.fill")
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(days > 0 ? .red : AppColors.textOpacity60)
            
            VStack(spacing: 8)
            {
                Text("\(days)")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundStyle(AppColors.primaryText)
                
                Text(days == 1 ? "Day" : "Days")
                    .font(.body)
                    .foregroundStyle(AppColors.textOpacity70)
                
                Text("Streak")
                    .font(.caption)
                    .foregroundStyle(AppColors.textOpacity60)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 200)
        .padding(20)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .shadow(
                    color: AppColors.textShadowColor,
                    radius: 20,
                    x: 0,
                    y: 12
                )
        )
        .contentShape(Rectangle())
        .scaleEffect(hoveringStreak ? 1.02 : 1.0)
        .brightness(hoveringStreak ? 0.02 : 0.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: hoveringStreak)
        .onHover
        { _inside in
            hoveringStreak = _inside
        }
    }
    
    // recent achievement widget - standardized per HIG
    private func achievementWidget(achievement: AchievementInfo) -> some SwiftUI.View
    {
        VStack(spacing: 20)
        {
            ZStack
            {
                Circle()
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .circle)
                    .overlay(Circle().stroke(AppColors.borderColor, lineWidth: 1))
                    .frame(width: 88, height: 88)
                
                Image(systemName: achievement.icon)
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(AppColors.accentColor)
            }
            
            VStack(alignment: .center, spacing: 8)
            {
                Text(achievement.title)
                    .font(.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(AppColors.primaryText)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                
                Text(achievement.description)
                    .font(.caption)
                    .foregroundStyle(AppColors.textOpacity70)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            
            if achievement.points > 0
            {
                Text("\(achievement.points) pts")
                    .font(.caption)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(AppColors.accentColor.opacity(0.12)))
                    .overlay(Capsule().stroke(AppColors.borderColor, lineWidth: 1))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 200)
        .padding(20)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .shadow(
                    color: AppColors.textShadowColor,
                    radius: 20,
                    x: 0,
                    y: 12
                )
        )
        .contentShape(Rectangle())
        .scaleEffect(hoveringAchievement ? 1.02 : 1.0)
        .brightness(hoveringAchievement ? 0.02 : 0.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: hoveringAchievement)
        .onHover
        { _inside in
            hoveringAchievement = _inside
        }
    }
    
    // stats widget (shows questions or time) - standardized per HIG
    private func statsWidget(questions: Int, minutes: Int) -> some SwiftUI.View
    {
        VStack(spacing: 20)
        {
            Image(systemName: "number.circle.fill")
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(AppColors.accentColor)
            
            VStack(spacing: 8)
            {
                Text(formatNumber(questions))
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundStyle(AppColors.primaryText)
                
                Text("Questions")
                    .font(.body)
                    .foregroundStyle(AppColors.textOpacity70)
                
                if minutes > 0
                {
                    Text("\(formatTime(minutes)) played")
                        .font(.caption)
                        .foregroundStyle(AppColors.textOpacity60)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 200)
        .padding(20)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .shadow(
                    color: AppColors.textShadowColor,
                    radius: 20,
                    x: 0,
                    y: 12
                )
        )
        .contentShape(Rectangle())
        .scaleEffect(hoveringQuestions ? 1.02 : 1.0)
        .brightness(hoveringQuestions ? 0.02 : 0.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: hoveringQuestions)
        .onHover
        { _inside in
            hoveringQuestions = _inside
        }
    }
    
    // format large numbers (e.g., 1234 -> "1.2K")
    private func formatNumber(_ number: Int) -> String
    {
        if number >= 1000000
        {
            return String(format: "%.1fM", Double(number) / 1000000.0)
        }
        else if number >= 1000
        {
            return String(format: "%.1fK", Double(number) / 1000.0)
        }
        else
        {
            return "\(number)"
        }
    }
    
    // format minutes to hours and minutes
    private func formatTime(_ minutes: Int) -> String
    {
        if minutes >= 60
        {
            let _hours = minutes / 60
            let _mins = minutes % 60
            if _mins == 0
            {
                return "\(_hours)h"
            }
            else
            {
                return "\(_hours)h \(_mins)m"
            }
        }
        else
        {
            return "\(minutes)m"
        }
    }
    

    
    // quick actions section - improved spacing per HIG
    private var quickActionsSection: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            Text("Quick Actions")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundStyle(AppColors.primaryText)
            
            HStack(spacing: 16)
            {
                quickActionButton(
                    title: "New Set",
                    systemImage: "plus",
                    tint: .blue,
                    action: {
                        withAnimation(.easeInOut(duration: 0.2))
                        {
                            selectedSection = .newSet
                            editingSetForNewSet = nil
                        }
                    }
                )
                
                quickActionButton(
                    title: "All Sets",
                    systemImage: "tray.full",
                    tint: .purple,
                    action: {
                        withAnimation(.easeInOut(duration: 0.2))
                        {
                            selectedSection = .allSets
                        }
                    }
                )
                
                quickActionButton(
                    title: "Stats",
                    systemImage: "chart.bar",
                    tint: .green,
                    action: {
                        withAnimation(.easeInOut(duration: 0.2))
                        {
                            selectedSection = .stats
                        }
                    }
                )
                
                quickActionButton(
                    title: "Achievements",
                    systemImage: "trophy",
                    tint: .yellow,
                    action: {
                        withAnimation(.easeInOut(duration: 0.2))
                        {
                            selectedSection = .achievements
                        }
                    }
                )
                
                Spacer()
            }
        }
    }

    // Button style with press state for quick action buttons
    private struct QuickActionButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some SwiftUI.View {
            configuration.label
                .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
                .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
        }
    }

    // renders a quick action button - no liquid glass effect
    @ViewBuilder
    private func quickActionButton(
        title: String,
        systemImage: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some SwiftUI.View
    {
        Button(action: action)
        {
            HStack(spacing: 10)
            {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .semibold))
                
                Text(title)
                    .font(.body)
                    .fontWeight(.semibold)
            }
            .foregroundStyle(AppColors.primaryText)
            .padding(.vertical, 14)
            .padding(.horizontal, 24)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .fill(tint.opacity(0.15))
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .stroke(tint.opacity(0.3), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(QuickActionButtonStyle())
    }
    
    // recent sets section - improved spacing per HIG
    private var recentSetsSection: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            HStack(alignment: .center)
            {
                Menu
                {
                    ForEach(HomeContentOption.allCases, id: \.self) { option in
                        Button(action: {
                            homeContentDisplay = option
                            settingsManager.settings.homeContentDisplay = option
                            _ = settingsManager.saveSettings()
                            loadDashboardData()
                        })
                        {
                            HStack(spacing: 8)
                            {
                                Text(option.displayName)
                                    .fixedSize()
                                if homeContentDisplay == option
                                {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(AppColors.accentColor)
                                }
                            }
                            .frame(minWidth: 160, alignment: .leading)
                        }
                    }
                }
                label:
                {
                    HStack(spacing: 6)
                    {
                        Text(sectionTitle)
                            .font(.title2)
                            .fontWeight(.semibold)
                    .foregroundStyle(AppColors.primaryText)
                        
                        Image(systemName: "chevron.down")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(AppColors.textOpacity70)
                    }
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                Button
                {
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        selectedSection = .allSets
                    }
                }
                label:
                {
                    Text("View All")
                        .font(.body)
                        .foregroundStyle(AppColors.accentColor)
                }
                .buttonStyle(.plain)
            }
            
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 16),
                    GridItem(.flexible(), spacing: 16),
                    GridItem(.flexible(), spacing: 16)
                ],
                spacing: 16
            )
            {
                ForEach(Array(recentSets.prefix(6)), id: \.id)
                { setInfo in
                    setCard(setInfo: setInfo)
                }
            }
        }
    }
    
    private var sectionTitle: String
    {
        switch homeContentDisplay
        {
        case .recent:
            return "Recent Sets"
        case .recommended:
            return "Recommended Sets"
        case .oldest:
            return "Oldest Sets"
        }
    }
    
    // compact layout for fewer sets (fills available space better)
    private var recentSetsCompactLayout: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            HStack(alignment: .center)
            {
                Menu
                {
                    ForEach(HomeContentOption.allCases, id: \.self) { option in
                        Button(action: {
                            homeContentDisplay = option
                            settingsManager.settings.homeContentDisplay = option
                            _ = settingsManager.saveSettings()
                            loadDashboardData()
                        })
                        {
                            HStack(spacing: 8)
                            {
                                Text(option.displayName)
                                    .fixedSize()
                                if homeContentDisplay == option
                                {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(AppColors.accentColor)
                                }
                            }
                            .frame(minWidth: 160, alignment: .leading)
                        }
                    }
                }
                label:
                {
                    HStack(spacing: 6)
                    {
                        Text(sectionTitle)
                            .font(.title2)
                            .fontWeight(.semibold)
                    .foregroundStyle(AppColors.primaryText)
                        
                        Image(systemName: "chevron.down")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(AppColors.textOpacity70)
                    }
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                Button
                {
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        selectedSection = .allSets
                    }
                }
                label:
                {
                    Text("View All")
                        .font(.body)
                        .foregroundStyle(AppColors.accentColor)
                }
                .buttonStyle(.plain)
            }
            
            HStack(alignment: .top, spacing: 16)
            {
                ForEach(Array(recentSets.prefix(6)), id: \.id)
                { setInfo in
                    setCard(setInfo: setInfo)
                        .frame(height: 140)
                }
                
                // fill remaining space with suggestion card (only if less than 6 sets)
                if min(recentSets.count, 6) == 1
                {
                    createSetCard
                        .frame(height: 140)
                    createSetCard
                        .frame(height: 140)
                }
                else if min(recentSets.count, 6) == 2
                {
                    createSetCard
                        .frame(height: 140)
                }
            }
        }
    }
    
    // card suggesting to create a new set
    private var createSetCard: some SwiftUI.View
    {
        Button
        {
            withAnimation(.easeInOut(duration: 0.2))
            {
                selectedSection = .newSet
                editingSetForNewSet = nil
            }
        }
        label:
        {
            VStack(spacing: 16)
            {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 32, weight: .light))
                    .foregroundStyle(AppColors.textOpacity60)
                
                Text("Create Deck")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppColors.textOpacity80)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 140)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .fill(Color.clear)
                    .glassEffect(
                        .regular,
                        in: .rect(cornerRadius: 18)
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .stroke(AppColors.borderColor.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
                    )
            )
        }
        .buttonStyle(.plain)
    }
    
    
    // empty state when no sets exist - improved per HIG
    private var emptySetsState: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            Text("Recent Sets")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundStyle(AppColors.primaryText)
            
            VStack(spacing: 16)
            {
                Image(systemName: "tray")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(AppColors.textOpacity60)
                
                Text("No sets yet")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundStyle(AppColors.primaryText)
                
                Text("Create your first deck to get started")
                    .font(.body)
                    .foregroundStyle(AppColors.textOpacity70)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            .frame(maxWidth: .infinity, minHeight: 160)
            .padding(.vertical, 20)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .fill(.ultraThinMaterial)
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
            )
        }
    }
    
    // renders a set card in the recent grid - improved per HIG
    @ViewBuilder
    private func setCard(setInfo: SetCardInfo) -> some SwiftUI.View
    {
        SetCardView(setInfo: setInfo, onTap: { navigateToSet(setName: setInfo.name) })
        }
    
    // Set card view with hover state
    private struct SetCardView: SwiftUI.View
    {
        let setInfo: SetCardInfo
        let onTap: () -> Void
        @State private var isHovered = false
        @Environment(\.colorScheme) private var colorScheme
        
        var body: some SwiftUI.View
        {
            Button(action: onTap)
        {
                VStack(alignment: .leading, spacing: 16)
            {
                HStack
                {
                    Text(setInfo.name)
                            .font(.body)
                            .fontWeight(.semibold)
                        .foregroundStyle(AppColors.primaryText)
                        .lineLimit(1)
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppColors.textOpacity60)
                }
                
                HStack(spacing: 12)
                {
                    if setInfo.due > 0
                    {
                        Label("\(setInfo.due) due", systemImage: "clock.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    
                    if setInfo.new > 0
                    {
                        Label("\(setInfo.new) new", systemImage: "sparkles")
                            .font(.caption)
                            .foregroundStyle(.blue)
                    }
                    
                    if setInfo.due == 0 && setInfo.new == 0
                    {
                        Text("Up to date")
                            .font(.caption)
                            .foregroundStyle(AppColors.textOpacity60)
                    }
                }
                
                VStack(alignment: .leading, spacing: 8)
                    {
                        ProgressView(value: setInfo.progress)
                            .tint(AppColors.accentColor)
                            .progressViewStyle(.linear)
                        
                    if setInfo.progress > 0
                    {
                        Text("\(Int(setInfo.progress * 100))% mastered")
                            .font(.caption)
                            .foregroundStyle(AppColors.textOpacity60)
                }
                else
                {
                        Text("0% mastered")
                        .font(.caption)
                        .foregroundStyle(AppColors.textOpacity60)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .fill(Color.clear)
                    .glassEffect(
                        .regular,
                        in: .rect(cornerRadius: 18)
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .stroke(AppColors.borderColor.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
                    )
            )
                .contentShape(Rectangle())
                .scaleEffect(isHovered ? 1.02 : 1.0)
                .brightness(isHovered ? 0.02 : 0.0)
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isHovered)
        }
        .buttonStyle(.plain)
            .contentShape(Rectangle())
            .onHover { hovering in
                isHovered = hovering
            }
        }
    }
    
    // loads sets with due cards for the popup
    private func loadSetsWithDueCards()
    {
        guard let _username = UserSession.currentUsername else { return }
        
        DispatchQueue.global(qos: .userInitiated).async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
                
                guard let _db = try? Connection(DatabaseManager.databaseURL.path) else { return }
                _ = try? _db.run("PRAGMA foreign_keys = ON;")
                
                // get user id
                var _userId: Int64 = 0
                if let _row = (try? _db.prepare("SELECT id FROM users WHERE username = ? LIMIT 1;", [_username]))?.makeIterator().next()
                {
                    if let _id = _row[0] as? Int64
                    {
                        _userId = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _userId = Int64(_id)
                    }
                }
                
                guard _userId != 0 else { return }
                
                // get all sets for this user
                var _allSets: [(id: Int64, name: String)] = []
                if let _stmt = try? _db.prepare("SELECT id, name FROM flashcard_sets WHERE user_id=?;", [_userId])
                {
                    for _row in _stmt
                    {
                        if let _id = _row[0] as? Int64,
                           let _name = _row[1] as? String
                        {
                            _allSets.append((id: _id, name: _name))
                        }
                        else if let _id = _row[0] as? Int,
                                let _name = _row[1] as? String
                        {
                            _allSets.append((id: Int64(_id), name: _name))
                        }
                    }
                }
                
                // for each set, count due cards
                let _now = ISO8601DateFormatter().string(from: Date())
                var _sets: [DueCardSetInfo] = []
                for _set in _allSets
                {
                    // get flashcard IDs for this set
                    var _flashcardIds: [Int64] = []
                    if let _stmt = try? _db.prepare("SELECT id FROM flashcards WHERE set_id=?;", [_set.id])
                    {
                        for _row in _stmt
                        {
                            if let _id = _row[0] as? Int64
                            {
                                _flashcardIds.append(_id)
                            }
                            else if let _id = _row[0] as? Int
                            {
                                _flashcardIds.append(Int64(_id))
                            }
                        }
                    }
                    
                    // count due cards
                    var _dueCount: Int64 = 0
                    for _flashcardId in _flashcardIds
                    {
                        if let _row = (try? _db.prepare("SELECT next_due_at FROM flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;", [_userId, _flashcardId]))?.makeIterator().next()
                        {
                            if let _dueAt = _row[0] as? String
                            {
                                if _dueAt <= _now
                                {
                                    _dueCount += 1
                                }
                            }
                            else
                            {
                                // NULL means card is due
                                _dueCount += 1
                            }
                        }
                        else
                        {
                            // no progress record means card is due
                            _dueCount += 1
                        }
                    }
                    
                    if _dueCount > 0
                    {
                        _sets.append(DueCardSetInfo(id: Int(_set.id), name: _set.name, dueCount: Int(_dueCount)))
                    }
                }
                
                // sort by due_count DESC, then name
                _sets.sort
                {
                    if $0.dueCount != $1.dueCount
                    {
                        return $0.dueCount > $1.dueCount
                    }
                    return $0.name.lowercased() < $1.name.lowercased()
                }
                
                DispatchQueue.main.async
                {
                    self.setsWithDueCards = _sets
                }
            }
            catch
            {
                DispatchQueue.main.async
                {
                    self.setsWithDueCards = []
                }
            }
        }
    }
    
    // navigates to a specific set in AllSetsView
    private func navigateToSet(setName: String)
    {
        guard let _username = UserSession.currentUsername else
        {
            // fallback to just navigating to all sets
            withAnimation(.easeInOut(duration: 0.2))
            {
                selectedSection = .allSets
            }
            return
        }
        
        DispatchQueue.global(qos: .userInitiated).async
        {
            do
            {
                let _index = try SearchIndex(username: _username)
                // search for the set by name to get its node ID
                let _results = try _index.search(query: setName)
                
                // find exact match for a set type
                if let _setResult = _results.first(where: { $0.1 == "set" && $0.2.lowercased() == setName.lowercased() })
                {
                    let _setId = _setResult.0
                    let _ = try _index.pathForNode(id: _setId) // path computed but not used directly
                    
                    // create a search hit and post notification (same as search bar)
                    let _hit = SearchHit(
                        id: _setId,
                        type: "set",
                        name: setName,
                        score: 1.0
                    )
                    
                    SearchNavigationCoordinator.shared.pendingHit = _hit
                    
                    DispatchQueue.main.async
                    {
                        withAnimation(.easeInOut(duration: 0.2))
                        {
                            selectedSection = .allSets
                        }
                        
                        // post notification to trigger navigation
                        NotificationCenter.default.post(
                            name: .navigateToAllSetsRequested,
                            object: _hit
                        )
                    }
                }
                else
                {
                    // fallback: just navigate to all sets
                    DispatchQueue.main.async
                    {
                        withAnimation(.easeInOut(duration: 0.2))
                        {
                            selectedSection = .allSets
                        }
                    }
                }
            }
            catch
            {
                // fallback: just navigate to all sets
                DispatchQueue.main.async
                {
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        selectedSection = .allSets
                    }
                }
            }
        }
    }
    
    // empty state view helper
    private func emptyStateView(message: String) -> some SwiftUI.View
    {
        VStack(spacing: 16)
        {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(AppColors.textOpacity60)
            
            Text(message)
                .font(.title2)
                .foregroundStyle(AppColors.primaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    // shows a compact profile pill in the top bar
    private struct ProfilePill: SwiftUI.View
    {
        let username: String
        @Environment(\.colorScheme) private var colorScheme
        @StateObject private var settingsManager = UserSettingsManager.shared
        @State private var profileImage: NSImage? = nil

        var body: some SwiftUI.View
        {
            HStack(spacing: 10)
            {
                if let profileImage = profileImage
                {
                    Image(nsImage: profileImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 20, height: 20)
                        .clipShape(Circle())
                }
                else
                {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(AppColors.accentColor)
                }
                
                Text(username)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppColors.textOpacity90)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 14)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                    .fill(AppColors.cardBackgroundLight)
                    .glassEffect(.regular, in: .rect(cornerRadius: 16))
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
            .onAppear
            {
                settingsManager.loadSettings()
                loadProfileImage()
            }
            .onChange(of: settingsManager.settings.profilePicPath) { _, _ in
                loadProfileImage()
            }
        }
        
        private func loadProfileImage()
        {
            if let _path = settingsManager.settings.profilePicPath,
               FileOperations.fileExists(at: URL(fileURLWithPath: _path)),
               let _image = NSImage(contentsOf: URL(fileURLWithPath: _path))
            {
                DispatchQueue.main.async
                {
                    self.profileImage = _image
                }
            }
            else
            {
                DispatchQueue.main.async
                {
                    self.profileImage = nil
                }
            }
        }
    }
}

// data models

private struct DashboardStats
{
    let dueToday: Int
    let newCards: Int
    let streak: Int
    let totalQuestions: Int
    let totalMinutes: Int
    let activeDays: Set<String>
}

private struct SetCardInfo: Identifiable
{
    let id: Int
    let name: String
    let due: Int
    let new: Int
    let progress: Double
}

extension Notification.Name
{
    static let navigateToNewSetRequested = Notification.Name(
        "navigateToNewSetRequested"
    )
}

