import Foundation
import SwiftUI
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// main home screen view
struct HomeView: View
{
    @Binding var currentScreen: AppScreen
    @Binding var selectedSection: HomeSection
    @Binding var editingSetForNewCards: FlashcardSet?
    @Binding var reviewingSet: FlashcardSet?
    @Binding var quizSession: QuizSession?
    @Binding var blocksSet: FlashcardSet?
    @Binding var ticTacToeSet: FlashcardSet?
    @Binding var memoryLadderSet: FlashcardSet?
    @Binding var testingSet: FlashcardSet?
    @Binding var showQuizOptions: Bool
    @Binding var pendingQuizSet: FlashcardSet?
    @Binding var quizShuffle: Bool
    @Binding var quizIncludeTermToDef: Bool
    @Binding var quizIncludeDefToTerm: Bool
    @Binding var quizAllowTypedAnswers: Bool
    @Binding var quizAllowMultipleChoice: Bool
    @Binding var quizQuestionCountText: String
    @Binding var showTicTacToeOptions: Bool
    @Binding var pendingTicTacToeSet: FlashcardSet?
    @Binding var ticTacToeGameMode: TicTacToeGameMode
    
    @State private var dashboardStats: DashboardStats?
    @State private var recentSets: [SetCardInfo] = []
    @State private var recentAchievement: AchievementInfo?
    
    @State private var showStreakDetail = false
    @State private var showQuestionsDetail = false
    @State private var activeDays: Set<String> = []
    
    @State private var hoveringStreak = false
    @State private var hoveringQuestions = false
    @State private var hoveringAchievement = false
    
    // renders the main home view
    var body: some View
    {
        ZStack
        {
            AppColors.background
                .ignoresSafeArea()

            HStack(spacing: 16)
            {
                sidebar

                mainContent()
                    .id(selectedSection)
                    .contentTransition(.opacity)
                    .frame(
                        maxWidth: .infinity,
                        maxHeight: .infinity,
                        alignment: .topLeading
                    )
                    .padding(.trailing, 16)
                    .animation(
                        .easeInOut(duration: 0.2),
                        value: selectedSection
                    )
            }
            .padding(.horizontal, 8)
        }
        .onAppear
        {
            loadDashboardData()
        }
    }
    
    // loads dashboard statistics and recent sets from database
    private func loadDashboardData()
    {
        DispatchQueue.global(qos: .userInitiated).async
        {
            let _stats = fetchDashboardStats()
            let _recent = fetchRecentSets()
            let _achievement = fetchRecentAchievement()
            
            DispatchQueue.main.async
            {
                dashboardStats = _stats
                recentSets = _recent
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
            
            var _db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return nil }
            defer { sqlite3_close(_db) }
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
            var _userId: Int64 = 0
            var _stmt: OpaquePointer?
            
            // get user id
            let _userSql = "SELECT id FROM users WHERE username = ? LIMIT 1;"
            if sqlite3_prepare_v2(_db, _userSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_text(_stmt, 1, (_username as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(_stmt) == SQLITE_ROW { _userId = sqlite3_column_int64(_stmt, 0) }
                sqlite3_finalize(_stmt)
            }
            
            guard _userId != 0 else { return nil }
            
            // calculate due cards today (across all sets)
            var _dueToday: Int64 = 0
            let _dueSql = """
                SELECT COUNT(DISTINCT p.flashcard_id)
                FROM flashcard_progress p
                JOIN flashcards f ON f.id = p.flashcard_id
                WHERE p.user_id = ? 
                AND (p.next_due_at IS NULL OR p.next_due_at <= strftime('%Y-%m-%dT%H:%M:%fZ','now'));
            """
            if sqlite3_prepare_v2(_db, _dueSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _userId)
                if sqlite3_step(_stmt) == SQLITE_ROW { _dueToday = sqlite3_column_int64(_stmt, 0) }
                sqlite3_finalize(_stmt)
            }
            
            // calculate new cards (never reviewed)
            var _newCards: Int64 = 0
            let _newSql = """
                SELECT COUNT(DISTINCT f.id)
                FROM flashcards f
                LEFT JOIN flashcard_progress p ON p.flashcard_id = f.id AND p.user_id = ?
                WHERE f.set_id IN (SELECT id FROM flashcard_sets WHERE user_id = ?)
                AND p.flashcard_id IS NULL;
            """
            if sqlite3_prepare_v2(_db, _newSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _userId)
                sqlite3_bind_int64(_stmt, 2, _userId)
                if sqlite3_step(_stmt) == SQLITE_ROW { _newCards = sqlite3_column_int64(_stmt, 0) }
                sqlite3_finalize(_stmt)
            }
            
            // calculate streak (consecutive days with sessions)
            let _streak = StreakTracker.shared.getStreak(userId: Int(_userId))
            
            // calculate total questions answered (across all game modes)
            var _totalQuestions: Int64 = 0
            let _questionsSql = """
                SELECT (
                    IFNULL((SELECT SUM(questions_total) FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL), 0) +
                    IFNULL((SELECT SUM(cards_reviewed) FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL), 0) +
                    IFNULL((SELECT SUM(questions_total) FROM blocks_sessions WHERE user_id=? AND ended_at IS NOT NULL), 0)
                ) as total;
            """
            if sqlite3_prepare_v2(_db, _questionsSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _userId)
                sqlite3_bind_int64(_stmt, 2, _userId)
                sqlite3_bind_int64(_stmt, 3, _userId)
                if sqlite3_step(_stmt) == SQLITE_ROW { _totalQuestions = sqlite3_column_int64(_stmt, 0) }
                sqlite3_finalize(_stmt)
            }
            
            // calculate total minutes played
            var _totalMinutes: Double = 0.0
            let _minutesSql = """
                SELECT (
                    IFNULL((SELECT SUM(duration_sec) FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL), 0) +
                    IFNULL((SELECT SUM(duration_sec) FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL), 0)
                ) / 60.0 as minutes;
            """
            if sqlite3_prepare_v2(_db, _minutesSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _userId)
                sqlite3_bind_int64(_stmt, 2, _userId)
                if sqlite3_step(_stmt) == SQLITE_ROW { _totalMinutes = sqlite3_column_double(_stmt, 0) }
                sqlite3_finalize(_stmt)
            }
            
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
            
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return nil }
            defer { sqlite3_close(db) }
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
            var userId: Int64 = 0
            var stmt: OpaquePointer?
            
            let userSql = "SELECT id FROM users WHERE username = ? LIMIT 1;"
            if sqlite3_prepare_v2(db, userSql, -1, &stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(stmt) == SQLITE_ROW { userId = sqlite3_column_int64(stmt, 0) }
                sqlite3_finalize(stmt)
            }
            
            return userId != 0 ? Int(userId) : nil
        }
        catch
        {
            return nil
        }
    }
    
    // fetches recent flashcard sets from database
    private func fetchRecentSets() -> [SetCardInfo]
    {
        guard let _username = UserSession.currentUsername else { return [] }
        
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
            
            var _db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return [] }
            defer { sqlite3_close(_db) }
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
            var _userId: Int64 = 0
            var _stmt: OpaquePointer?
            
            // get user id
            let _userSql = "SELECT id FROM users WHERE username = ? LIMIT 1;"
            if sqlite3_prepare_v2(_db, _userSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_text(_stmt, 1, (_username as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(_stmt) == SQLITE_ROW { _userId = sqlite3_column_int64(_stmt, 0) }
                sqlite3_finalize(_stmt)
            }
            
            guard _userId != 0 else { return [] }
            
            // get recent sets with their stats
            var _sets: [SetCardInfo] = []
            let _setsSql = """
                SELECT 
                    s.id,
                    s.name,
                    s.updated_at,
                    COALESCE(sp.cards_due_today, 0) as due_today,
                    COALESCE(sp.total_attempts, 0) as total_cards,
                    (SELECT COUNT(*) FROM flashcards WHERE set_id = s.id) as card_count,
                    (SELECT COUNT(*) FROM flashcard_progress p 
                     JOIN flashcards f ON f.id = p.flashcard_id 
                     WHERE f.set_id = s.id AND p.user_id = ? AND p.flashcard_id IS NOT NULL) as reviewed_count
                FROM flashcard_sets s
                LEFT JOIN set_progress sp ON sp.set_id = s.id AND sp.user_id = ?
                WHERE s.user_id = ?
                ORDER BY s.updated_at DESC
                LIMIT 6;
            """
            
            if sqlite3_prepare_v2(_db, _setsSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _userId)
                sqlite3_bind_int64(_stmt, 2, _userId)
                sqlite3_bind_int64(_stmt, 3, _userId)
                
                while sqlite3_step(_stmt) == SQLITE_ROW
                {
                    let _setId = sqlite3_column_int64(_stmt, 0)
                    let _name = String(cString: sqlite3_column_text(_stmt, 1))
                    let _due = sqlite3_column_int64(_stmt, 3)
                    let _ = sqlite3_column_int64(_stmt, 4) // total_attempts - not used
                    let _cardCount = sqlite3_column_int64(_stmt, 5)
                    let _reviewed = sqlite3_column_int64(_stmt, 6)
                    
                    let _new = _cardCount > _reviewed ? _cardCount - _reviewed : 0
                    let _progress = _cardCount > 0 ? Double(_reviewed) / Double(_cardCount) : 0.0
                    
                    _sets.append(SetCardInfo(
                        id: Int(_setId),
                        name: _name,
                        due: Int(_due),
                        new: Int(_new),
                        progress: _progress
                    ))
                }
                sqlite3_finalize(_stmt)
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
            
            var _db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return nil }
            defer { sqlite3_close(_db) }
            _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            
            var _userId: Int64 = 0
            var _stmt: OpaquePointer?
            
            // get user id
            let _userSql = "SELECT id FROM users WHERE username = ? LIMIT 1;"
            if sqlite3_prepare_v2(_db, _userSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_text(_stmt, 1, (_username as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(_stmt) == SQLITE_ROW { _userId = sqlite3_column_int64(_stmt, 0) }
                sqlite3_finalize(_stmt)
            }
            
            guard _userId != 0 else { return nil }
            
            // get most recent achievement
            let _achievementSql = """
                SELECT a.key, a.title, a.description, a.icon, a.points
                FROM achievements a
                JOIN user_achievements ua ON ua.achievement_id = a.id
                WHERE ua.user_id = ?
                ORDER BY ua.unlocked_at DESC
                LIMIT 1;
            """
            
            if sqlite3_prepare_v2(_db, _achievementSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, _userId)
                
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    let _key = String(cString: sqlite3_column_text(_stmt, 0))
                    let _title = String(cString: sqlite3_column_text(_stmt, 1))
                    let _rawDesc = String(cString: sqlite3_column_text(_stmt, 2))
                    let _description = capitaliseFirst(_rawDesc)
                    let _icon = String(cString: sqlite3_column_text(_stmt, 3))
                    let _points = Int(sqlite3_column_int64(_stmt, 4))
                    
                    sqlite3_finalize(_stmt)
                    
                    return AchievementInfo(
                        key: _key,
                        title: _title,
                        description: _description,
                        icon: _icon,
                        points: _points
                    )
                }
                sqlite3_finalize(_stmt)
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

    // renders the sidebar navigation for the home screen
    private var sidebar: some View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            HStack(spacing: 10)
            {
                Image(systemName: "square.grid.2x2")
                    .imageScale(.large)
                    .foregroundStyle(AppColors.textOpacity90)

                Button
                {
                    withAnimation(.easeInOut(duration: 0.18))
                    {
                        selectedSection = .overview
                    }
                }
                label:
                {
                    Text("Home")
                        .font(.headline)
                        .foregroundStyle(AppColors.primaryText)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 8)

            Divider()
                .overlay(AppColors.highlightBackground)

            VStack(alignment: .leading, spacing: 10)
            {
                sidebarItem(
                    title: "All Decks",
                    systemImage: "tray.full",
                    target: .allDecks
                )
                sidebarItem(
                    title: "New Cards",
                    systemImage: "sparkles",
                    target: .newCards
                )
                sidebarItem(
                    title: "Stats",
                    systemImage: "chart.bar",
                    target: .stats
                )
                sidebarItem(
                    title: "Achievements",
                    systemImage: "trophy",
                    target: .achievements
                )
                sidebarItem(
                    title: "Settings",
                    systemImage: "gearshape",
                    target: .account
                )
            }
            .font(.subheadline)

            Spacer()
        }
            .padding(16)
        .frame(maxHeight: .infinity, alignment: .top)
        .frame(width: 240, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppColors.clear)
                .glassEffect(
                    .regular,
                    in: .rect(cornerRadius: 20)
                )
                .shadow(
                    color: AppColors.textShadowColor,
                    radius: 20,
                    x: 0,
                    y: 12
                )
        )
        .padding(.vertical, 20)
        .padding(.leading, 10)
    }

    // renders a sidebar navigation item
    @ViewBuilder
    private func sidebarItem(
        title: String,
        systemImage: String,
        target: HomeSection
    ) -> some View
    {
        Button
        {
            withAnimation(.easeInOut(duration: 0.18))
            {
                selectedSection = target
            }
        }
        label:
        {
            HStack(spacing: 10)
            {
                Image(systemName: systemImage)
                    .foregroundStyle(
                        selectedSection == target
                            ? AppColors.accentColor
                            : AppColors.textOpacity90
                    )

                Text(title)
                    .foregroundStyle(
                        selectedSection == target
                            ? AppColors.primaryText
                            : AppColors.textOpacity80
                    )
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .background(
                RoundedRectangle(
                    cornerRadius: 12,
                    style: .continuous
                )
                .fill(
                    selectedSection == target
                        ? AppColors.selectionBackground
                        : AppColors.cardBackground
                )
            )
            .overlay(
                RoundedRectangle(
                    cornerRadius: 12,
                    style: .continuous
                )
                .stroke(
                    selectedSection == target
                        ? AppColors.accentColor.opacity(0.4)
                        : AppColors.borderColor,
                    lineWidth: selectedSection == target ? 1.5 : 1
                )
            )
        }
        .buttonStyle(.plain)
    }

    // renders the main content area for the selected section
    @ViewBuilder
    private func mainContent() -> some View
    {
        switch selectedSection
        {
        case .overview:
            overviewContent

        case .allDecks:
            AllDecksView()

        case .newCards:
            NewCardsView(
                editingSet: editingSetForNewCards,
                onBack: {
                    withAnimation(.easeInOut(duration: 0.18))
                    {
                        selectedSection = .allDecks
                        editingSetForNewCards = nil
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
                            selectedSection = .allDecks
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
                            selectedSection = .allDecks
                            quizSession = nil
                        }
                    },
                    onDone: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedSection = .allDecks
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
                            selectedSection = .allDecks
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
                            selectedSection = .allDecks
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
                            selectedSection = .allDecks
                            memoryLadderSet = nil
                        }
                    }
                )
            } else {
                emptyStateView(message: "No set selected")
            }
        }
    }
    
    // overview dashboard content
    private var overviewContent: some View
    {
        ScrollView
        {
            VStack(alignment: .leading, spacing: 24)
            {
                // header with search and profile
                HStack(spacing: 16)
                {
                    VStack(alignment: .leading, spacing: 4)
                    {
                        Text("Dashboard")
                            .font(.system(size: 36, weight: .bold))
                            .foregroundStyle(AppColors.primaryText)
                            .accessibilityAddTraits(.isHeader)
                        
                        if let _username = UserSession.currentUsername
                        {
                            Text("Welcome back, \(_username)")
                                .font(.subheadline)
                                .foregroundStyle(AppColors.textOpacity70)
                        }
                    }
                    
                    Spacer()
                    
                    AppSearchBar
                    { _hit in
                        #if DEBUG
                        print(
                            "[HomeView] Selected search hit: \(_hit.name) [\(_hit.type)] score=\(_hit.score)"
                        )
                        #endif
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
                .padding(.top, 0)
                
                // greeting card (thin, compact)
                if isLoadingStats
                {
                    greetingCardPlaceholder
                }
                else if let _stats = dashboardStats
                {
                    greetingCard(stats: _stats)
                }
                else
                {
                    greetingCardPlaceholder
                }
                
                // quick actions
                quickActionsSection
                
                // recent sets
                if isLoadingStats
                {
                    recentSetsPlaceholder
                }
                else if recentSets.isEmpty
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
                
                // widgets section (streak, questions, recent achievement)
                if isLoadingStats
                {
                    widgetsPlaceholder
                }
                else if let _stats = dashboardStats
                {
                    widgetsSection(stats: _stats)
                }
                else
                {
                    widgetsPlaceholder
                }
                
                Spacer(minLength: 24)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .scrollIndicators(.never)
    }
    
    // greeting card with quick stats (compact, thin version)
    private func greetingCard(stats: DashboardStats) -> some View
    {
        HStack(alignment: .center, spacing: 16)
        {
            // greeting icon
            ZStack
            {
                Circle()
                    .frame(width: 58, height: 58)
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
            
            // greeting text
            VStack(alignment: .leading, spacing: 4)
            {
                Text(greetingText)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                
                Text("Let's keep your learning streak going")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textOpacity70)
            }
            
            Spacer()
            
            // compact stat pills
            HStack(spacing: 16)
            {
                statPill(
                    title: "Due Today",
                    value: "\(stats.dueToday)",
                    icon: "clock.fill",
                    color: .orange
                )
                
                statPill(
                    title: "New",
                    value: "\(stats.newCards)",
                    icon: "sparkles",
                    color: .blue
                )
                
                statPill(
                    title: "Streak",
                    value: stats.streak > 0 ? "\(stats.streak)d" : "0d",
                    icon: "flame.fill",
                    color: stats.streak > 0 ? .red : AppColors.textOpacity60
                )
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.clear)
                .glassEffect(
                    .regular,
                    in: .rect(cornerRadius: 20)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .shadow(
                    color: AppColors.textShadowColor,
                    radius: 20,
                    x: 0,
                    y: 12
                )
        )
    }
    
    // placeholder for greeting card while loading
    private var greetingCardPlaceholder: some View
    {
        HStack(alignment: .center, spacing: 16)
        {
            Circle()
                .frame(width: 58, height: 58)
                .foregroundStyle(AppColors.cardBackgroundMedium)
            
            VStack(alignment: .leading, spacing: 6)
            {
                RoundedRectangle(cornerRadius: 8)
                    .frame(width: 200, height: 18)
                    .foregroundStyle(AppColors.cardBackgroundMedium)
                
                RoundedRectangle(cornerRadius: 8)
                    .frame(width: 180, height: 14)
                    .foregroundStyle(AppColors.cardBackgroundLight)
            }
            
            Spacer()
            
            HStack(spacing: 16)
            {
                RoundedRectangle(cornerRadius: 12)
                    .frame(width: 100, height: 60)
                    .foregroundStyle(AppColors.cardBackgroundMedium)
                
                RoundedRectangle(cornerRadius: 12)
                    .frame(width: 100, height: 60)
                    .foregroundStyle(AppColors.cardBackgroundMedium)
                
                RoundedRectangle(cornerRadius: 12)
                    .frame(width: 100, height: 60)
                    .foregroundStyle(AppColors.cardBackgroundMedium)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.clear)
                .glassEffect(
                    .regular,
                    in: .rect(cornerRadius: 20)
                )
        )
    }
    
    // widgets section (streak, questions, recent achievement)
    private func widgetsSection(stats: DashboardStats) -> some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            Text("Overview")
                .font(.system(size: 22, weight: .semibold))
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
                else
                {
                    achievementWidgetPlaceholder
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
    }
    
    // placeholder for widgets while loading
    private var widgetsPlaceholder: some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            RoundedRectangle(cornerRadius: 8)
                .frame(width: 120, height: 24)
                .foregroundStyle(AppColors.cardBackgroundMedium)
            
            HStack(spacing: 16)
            {
                RoundedRectangle(cornerRadius: 20)
                    .frame(height: 180)
                    .foregroundStyle(AppColors.cardBackgroundMedium)
                
                RoundedRectangle(cornerRadius: 20)
                    .frame(height: 180)
                    .foregroundStyle(AppColors.cardBackgroundMedium)
                
                RoundedRectangle(cornerRadius: 20)
                    .frame(height: 180)
                    .foregroundStyle(AppColors.cardBackgroundMedium)
            }
        }
    }
    
    // prominent streak widget
    private func streakWidget(days: Int) -> some View
    {
        VStack(spacing: 12)
        {
            Image(systemName: "flame.fill")
                .font(.system(size: 48, weight: .bold))
                .foregroundStyle(days > 0 ? .red : AppColors.textOpacity60)
            
            VStack(spacing: 4)
            {
                Text("\(days)")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(AppColors.primaryText)
                
                Text(days == 1 ? "Day" : "Days")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppColors.textOpacity70)
                
                Text("Streak")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AppColors.textOpacity60)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 180)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.clear)
                .glassEffect(
                    .regular,
                    in: .rect(cornerRadius: 20)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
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
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: hoveringStreak)
        .onHover
        { _inside in
            hoveringStreak = _inside
        }
    }
    
    // recent achievement widget (styled like achievement card)
    private func achievementWidget(achievement: AchievementInfo) -> some View
    {
        VStack(spacing: 12)
        {
            ZStack
            {
                Circle()
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .circle)
                    .overlay(Circle().stroke(AppColors.borderColor, lineWidth: 1))
                    .frame(width: 100, height: 100)
                
                Image(systemName: achievement.icon)
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(AppColors.accentColor)
            }
            
            VStack(alignment: .center, spacing: 4)
            {
                Text(achievement.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                
                Text(achievement.description)
                    .font(.system(size: 10, weight: .regular))
                    .foregroundStyle(AppColors.textOpacity70)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            
            if achievement.points > 0
            {
                Text("\(achievement.points) pts")
                    .font(.footnote)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(AppColors.accentColor.opacity(0.12)))
                    .overlay(Capsule().stroke(AppColors.borderColor, lineWidth: 1))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 180)
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.clear)
                .glassEffect(
                    .regular,
                    in: .rect(cornerRadius: 20)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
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
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: hoveringAchievement)
        .onHover
        { _inside in
            hoveringAchievement = _inside
        }
    }
    
    // placeholder for achievement widget
    private var achievementWidgetPlaceholder: some View
    {
        VStack(spacing: 12)
        {
            Circle()
                .frame(width: 48, height: 48)
                .foregroundStyle(AppColors.cardBackgroundMedium)
            
            VStack(spacing: 4)
            {
                RoundedRectangle(cornerRadius: 6)
                    .frame(width: 120, height: 16)
                    .foregroundStyle(AppColors.cardBackgroundMedium)
                
                RoundedRectangle(cornerRadius: 6)
                    .frame(width: 100, height: 12)
                    .foregroundStyle(AppColors.cardBackgroundLight)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 180)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.clear)
                .glassEffect(
                    .regular,
                    in: .rect(cornerRadius: 20)
                )
        )
    }
    
    // stats widget (shows questions or time)
    private func statsWidget(questions: Int, minutes: Int) -> some View
    {
        VStack(spacing: 12)
        {
            Image(systemName: "number.circle.fill")
                .font(.system(size: 48, weight: .bold))
                .foregroundStyle(AppColors.accentColor)
            
            VStack(spacing: 4)
            {
                Text(formatNumber(questions))
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(AppColors.primaryText)
                
                Text("Questions")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppColors.textOpacity70)
                
                if minutes > 0
                {
                    Text("\(formatTime(minutes)) played")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(AppColors.textOpacity60)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 180)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.clear)
                .glassEffect(
                    .regular,
                    in: .rect(cornerRadius: 20)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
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
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: hoveringQuestions)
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
    
    // time-based greeting text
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

    // renders a stat pill for quick stats
    @ViewBuilder
    private func statPill(
        title: String,
        value: String,
        icon: String,
        color: Color
    ) -> some View
    {
        VStack(spacing: 6)
        {
            HStack(spacing: 6)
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
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(AppColors.cardBackgroundLight)
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    // quick actions section
    private var quickActionsSection: some View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            Text("Quick Actions")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(AppColors.primaryText)
            
            HStack(spacing: 12)
            {
                quickActionButton(
                    title: "Review Now",
                    systemImage: "play.fill",
                    tint: AppColors.accentColor,
                    action: {
                        withAnimation(.easeInOut(duration: 0.2))
                        {
                            selectedSection = .allDecks
                        }
                    }
                )
                
                quickActionButton(
                    title: "New Deck",
                    systemImage: "plus",
                    tint: AppColors.gameModeBlue,
                    action: {
                        withAnimation(.easeInOut(duration: 0.2))
                        {
                            selectedSection = .newCards
                            editingSetForNewCards = nil
                        }
                    }
                )
                
                quickActionButton(
                    title: "Import",
                    systemImage: "square.and.arrow.down",
                    tint: AppColors.gameModePurple,
                    action: {
                        NotificationCenter.default.post(
                            name: .navigateToNewCardsRequested,
                            object: nil
                        )
                    }
                )
                
                Spacer()
            }
        }
    }

    // renders a quick action button
    @ViewBuilder
    private func quickActionButton(
        title: String,
        systemImage: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View
    {
        Button(action: action)
        {
            HStack(spacing: 10)
            {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .semibold))
                
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(AppColors.primaryText)
            .padding(.vertical, 12)
            .padding(.horizontal, 20)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(tint.opacity(0.15))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(tint.opacity(0.3), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
    
    // recent sets section
    private var recentSetsSection: some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            HStack
            {
                Text("Recent Sets")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                
                Spacer()
                
                Button
                {
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        selectedSection = .allDecks
                    }
                }
                label:
                {
                    Text("View All")
                        .font(.subheadline)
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
                ForEach(recentSets, id: \.id)
                { setInfo in
                    setCard(setInfo: setInfo)
                }
            }
        }
    }
    
    // compact layout for fewer sets (fills available space better)
    private var recentSetsCompactLayout: some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            HStack
            {
                Text("Recent Sets")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                
                Spacer()
                
                Button
                {
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        selectedSection = .allDecks
                    }
                }
                label:
                {
                    Text("View All")
                        .font(.subheadline)
                        .foregroundStyle(AppColors.accentColor)
                }
                .buttonStyle(.plain)
            }
            
            HStack(alignment: .top, spacing: 16)
            {
                ForEach(recentSets, id: \.id)
                { setInfo in
                    setCard(setInfo: setInfo)
                        .frame(height: 140) // Match createSetCard height
                }
                
                // fill remaining space with suggestion card
                if recentSets.count == 1
                {
                    createSetCard
                        .frame(height: 140)
                    createSetCard
                        .frame(height: 140)
                }
                else if recentSets.count == 2
                {
                    createSetCard
                        .frame(height: 140)
                }
            }
        }
    }
    
    // card suggesting to create a new set
    private var createSetCard: some View
    {
        Button
        {
            withAnimation(.easeInOut(duration: 0.2))
            {
                selectedSection = .newCards
                editingSetForNewCards = nil
            }
        }
        label:
        {
            VStack(spacing: 12)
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
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(
                        .regular,
                        in: .rect(cornerRadius: 18)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(AppColors.borderColor.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
                    )
            )
        }
        .buttonStyle(.plain)
    }
    
    // placeholder for recent sets while loading
    private var recentSetsPlaceholder: some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            RoundedRectangle(cornerRadius: 8)
                .frame(width: 120, height: 24)
                .foregroundStyle(AppColors.cardBackgroundMedium)
            
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 16),
                    GridItem(.flexible(), spacing: 16),
                    GridItem(.flexible(), spacing: 16)
                ],
                spacing: 16
            )
            {
                ForEach(0..<6, id: \.self)
                { _ in
                    RoundedRectangle(cornerRadius: 18)
                        .frame(height: 140)
                        .foregroundStyle(AppColors.cardBackgroundMedium)
                }
            }
        }
    }
    
    // empty state when no sets exist
    private var emptySetsState: some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            Text("Recent Sets")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(AppColors.primaryText)
            
            VStack(spacing: 16)
            {
                Image(systemName: "tray")
                    .font(.system(size: 48, weight: .light))
                    .foregroundStyle(AppColors.textOpacity60)
                
                Text("No sets yet")
                    .font(.headline)
                    .foregroundStyle(AppColors.textOpacity80)
                
                Text("Create your first deck to get started")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textOpacity60)
                
                Button
                {
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        selectedSection = .newCards
                        editingSetForNewCards = nil
                    }
                }
                label:
                {
                    Text("Create Deck")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppColors.primaryText)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 20)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(AppColors.accentColor.opacity(0.2))
                                .glassEffect(.regular, in: .rect(cornerRadius: 14))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(AppColors.accentColor.opacity(0.5), lineWidth: 1.5)
                        )
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 48)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 20))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
            )
        }
    }
    
    // renders a set card in the recent grid
    @ViewBuilder
    private func setCard(setInfo: SetCardInfo) -> some View
    {
        Button
        {
            navigateToSet(setName: setInfo.name)
        }
        label:
        {
            VStack(alignment: .leading, spacing: 10)
            {
                HStack
                {
                    Text(setInfo.name)
                        .font(.system(size: 16, weight: .semibold))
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
                
                if setInfo.progress > 0
                {
                    VStack(alignment: .leading, spacing: 4)
                    {
                        ProgressView(value: setInfo.progress)
                            .tint(AppColors.accentColor)
                            .progressViewStyle(.linear)
                        
                        Text("\(Int(setInfo.progress * 100))% mastered")
                            .font(.caption2)
                            .foregroundStyle(AppColors.textOpacity60)
                    }
                }
                else
                {
                    Text("Not started")
                        .font(.caption)
                        .foregroundStyle(AppColors.textOpacity60)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(
                        .regular,
                        in: .rect(cornerRadius: 18)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
    
    // navigates to a specific set in AllDecksView
    private func navigateToSet(setName: String)
    {
        guard let _username = UserSession.currentUsername else
        {
            // fallback to just navigating to all decks
            withAnimation(.easeInOut(duration: 0.2))
            {
                selectedSection = .allDecks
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
                            selectedSection = .allDecks
                        }
                        
                        // post notification to trigger navigation
                        NotificationCenter.default.post(
                            name: .navigateToAllDecksRequested,
                            object: _hit
                        )
                    }
                }
                else
                {
                    // fallback: just navigate to all decks
                    DispatchQueue.main.async
                    {
                        withAnimation(.easeInOut(duration: 0.2))
                        {
                            selectedSection = .allDecks
                        }
                    }
                }
            }
            catch
            {
                // fallback: just navigate to all decks
                DispatchQueue.main.async
                {
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        selectedSection = .allDecks
                    }
                }
            }
        }
    }
    
    // empty state view helper
    private func emptyStateView(message: String) -> some View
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
    private struct ProfilePill: View
    {
        let username: String

        var body: some View
        {
            HStack(spacing: 10)
            {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(AppColors.accentColor)
                
                Text(username)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppColors.textOpacity90)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(AppColors.cardBackgroundLight)
                    .glassEffect(.regular, in: .rect(cornerRadius: 16))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
        }
    }
}

// MARK: - Data Models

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
    static let navigateToNewCardsRequested = Notification.Name(
        "navigateToNewCardsRequested"
    )
}
