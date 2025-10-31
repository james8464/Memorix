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
    @State private var isLoadingStats = true
    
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
        isLoadingStats = true
        
        DispatchQueue.global(qos: .userInitiated).async
        {
            let _stats = fetchDashboardStats()
            let _recent = fetchRecentSets()
            
            DispatchQueue.main.async
            {
                dashboardStats = _stats
                recentSets = _recent
                isLoadingStats = false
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
            let _streak = computeStreak(db: _db, userId: Int(_userId))
            
            return DashboardStats(
                dueToday: Int(_dueToday),
                newCards: Int(_newCards),
                streak: _streak
            )
        }
        catch
        {
            return nil
        }
    }
    
    // computes streak days from session data
    private func computeStreak(db: OpaquePointer?, userId: Int) -> Int
    {
        guard let _db = db else { return 0 }
        
        var _days = 0
        let _fmt = DateFormatter()
        _fmt.timeZone = TimeZone(secondsFromGMT: 0)
        _fmt.dateFormat = "yyyy-MM-dd"
        
        // collect distinct days with any ended session
        let _sql = """
            SELECT DISTINCT date(ended_at) as session_date
            FROM (
                SELECT ended_at FROM quiz_sessions WHERE user_id=? AND ended_at IS NOT NULL
                UNION ALL SELECT ended_at FROM flashcard_review_sessions WHERE user_id=? AND ended_at IS NOT NULL
                UNION ALL SELECT ended_at FROM blocks_sessions WHERE user_id=? AND ended_at IS NOT NULL
                UNION ALL SELECT ended_at FROM ladder_sessions WHERE user_id=? AND ended_at IS NOT NULL
                UNION ALL SELECT ended_at FROM ttt_sessions WHERE user_id=? AND ended_at IS NOT NULL
            )
            ORDER BY session_date DESC;
        """
        
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK else { return 0 }
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
        sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
        sqlite3_bind_int64(_stmt, 3, sqlite3_int64(userId))
        sqlite3_bind_int64(_stmt, 4, sqlite3_int64(userId))
        sqlite3_bind_int64(_stmt, 5, sqlite3_int64(userId))
        defer { sqlite3_finalize(_stmt) }
        
        let _today = Calendar.current.startOfDay(for: Date())
        var _expectedDate = _today
        var _consecutive = true
        
        while sqlite3_step(_stmt) == SQLITE_ROW, _consecutive
        {
            if let _txt = sqlite3_column_text(_stmt, 0)
            {
                let _dayStr = String(cString: _txt)
                if let _dayDate = _fmt.date(from: _dayStr),
                   let _sessionDay = Calendar.current.date(bySettingHour: 0, minute: 0, second: 0, of: _dayDate)
                {
                    if Calendar.current.isDate(_sessionDay, inSameDayAs: _expectedDate)
                    {
                        _days += 1
                        _expectedDate = Calendar.current.date(byAdding: .day, value: -1, to: _expectedDate) ?? _expectedDate
                    }
                    else
                    {
                        _consecutive = false
                    }
                }
            }
        }
        
        return _days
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
                    let _totalCards = sqlite3_column_int64(_stmt, 4)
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
        .frame(width: 200, alignment: .top)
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
                .padding(.top, 8)
                
                // stats card
                if isLoadingStats
                {
                    statsCardPlaceholder
                }
                else if let _stats = dashboardStats
                {
                    statsCard(stats: _stats)
                }
                else
                {
                    statsCardPlaceholder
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
                else
                {
                    recentSetsSection
                }
                
                Spacer(minLength: 24)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .scrollIndicators(.never)
    }
    
    // stats card with real data
    private func statsCard(stats: DashboardStats) -> some View
    {
        HStack(alignment: .center, spacing: 20)
        {
            // greeting icon
            ZStack
            {
                Circle()
                    .frame(width: 64, height: 64)
                    .glassEffect(
                        .regular.interactive(),
                        in: .circle
                    )
                    .overlay(
                        Circle()
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
                
                Image(systemName: "sparkles")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(AppColors.accentColor)
            }
            
            // greeting text
            VStack(alignment: .leading, spacing: 6)
            {
                Text(greetingText)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                
                Text("Let's keep your learning streak going")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textOpacity70)
            }
            
            Spacer()
            
            // stat pills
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
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.clear)
                .glassEffect(
                    .regular,
                    in: .rect(cornerRadius: 24)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .shadow(
                    color: AppColors.textShadowColor,
                    radius: 24,
                    x: 0,
                    y: 16
                )
        )
    }
    
    // placeholder for stats card while loading
    private var statsCardPlaceholder: some View
    {
        HStack(alignment: .center, spacing: 20)
        {
            Circle()
                .frame(width: 64, height: 64)
                .foregroundStyle(AppColors.cardBackgroundMedium)
            
            VStack(alignment: .leading, spacing: 6)
            {
                RoundedRectangle(cornerRadius: 8)
                    .frame(width: 200, height: 20)
                    .foregroundStyle(AppColors.cardBackgroundMedium)
                
                RoundedRectangle(cornerRadius: 8)
                    .frame(width: 180, height: 16)
                    .foregroundStyle(AppColors.cardBackgroundLight)
            }
            
            Spacer()
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.clear)
                .glassEffect(
                    .regular,
                    in: .rect(cornerRadius: 24)
                )
        )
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
                    .fill(Color.clear)
                    .glassEffect(
                        .regular.tint(tint.opacity(0.2)),
                        in: .rect(cornerRadius: 16)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(tint.opacity(0.4), lineWidth: 1.5)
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
            withAnimation(.easeInOut(duration: 0.2))
            {
                selectedSection = .allDecks
            }
        }
        label:
        {
            VStack(alignment: .leading, spacing: 12)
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
            .frame(maxWidth: .infinity, alignment: .leading)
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
