import Foundation
import SwiftUI
import SQLite3

// main home screen view
struct HomeView: View
{
    @Binding var currentScreen: AppScreen
    @State private var selectedSection: HomeSection = .overview
    @State private var navObserverAdded: Bool = false
    @State private var editingSetForNewCards: FlashcardSet? = nil
    @State private var flashcardSetToPresent: FlashcardSet? = nil
    @State private var reviewingSet: FlashcardSet? = nil
    @State private var quizSession: QuizSession? = nil
    @State private var blocksSet: FlashcardSet? = nil
    @State private var ticTacToeSet: FlashcardSet? = nil

    @State private var showQuizOptions: Bool = false
    @State private var pendingQuizSet: FlashcardSet? = nil
    @State private var quizShuffle: Bool = true
    @State private var quizIncludeTermToDef: Bool = true
    @State private var quizIncludeDefToTerm: Bool = true
    @State private var quizQuestionCountText: String = ""

    @State private var showTicTacToeOptions: Bool = false
    @State private var pendingTicTacToeSet: FlashcardSet? = nil
    @State private var ticTacToeGameMode: TicTacToeGameMode = .playerVsPlayer

    private enum HomeSection
    {
        case overview
        case allDecks
        case newCards
        case stats
        case settings
        case account
        case review
        case quiz
        case blocks
        case ticTacToe
    }

    // renders the main home view and handles navigation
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
                        .easeInOut(duration: 0.18),
                        value: selectedSection
                    )
            }
            .padding(.horizontal, 8)
        }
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
        .onAppear
        {
            if selectedSection == .allDecks
            {
                consumePendingSearchIfNeeded()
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
                    title: "Settings",
                    systemImage: "gearshape",
                    target: .settings
                )
                sidebarItem(
                    title: "Account",
                    systemImage: "person.crop.circle",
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
                        AppColors.textOpacity90
                    )

                Text(title)
                    .foregroundStyle(
                        AppColors.primaryText
                    )
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .background(
                RoundedRectangle(
                    cornerRadius: 12,
                    style: .continuous
                )
                .fill(AppColors.cardBackground)
                .background(
                    .ultraThinMaterial.opacity(0.08)
                )
            )
            .overlay(
                RoundedRectangle(
                    cornerRadius: 12,
                    style: .continuous
                )
                .stroke(
                    AppColors.borderColor,
                    lineWidth: 1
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
            VStack(alignment: .leading, spacing: 18)
            {
                HStack(spacing: 12)
                {
                    Text("Dashboard")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(AppColors.primaryText)
                        .accessibilityAddTraits(.isHeader)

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
                        withAnimation(.easeInOut(duration: 0.18))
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
                .zIndex(10)

                greetingCard
                quickActions

                Text("Recent")
                    .font(.headline)
                    .foregroundStyle(AppColors.textOpacity90)
                    .padding(.top, 4)

                recentGrid
                Spacer(minLength: 10)
            }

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
            Text("Stats")
                .font(.title)
                .foregroundStyle(AppColors.primaryText)
                .padding()

        case .settings:
            Text("Settings")
                .font(.title)
                .foregroundStyle(AppColors.primaryText)
                .padding()

        case .account:
            AccountView(currentScreen: $currentScreen)

        case .review:
            if let _set = reviewingSet
            {
                FlashcardReview(
                    set: _set,
                    onBack: {
                        withAnimation(.easeInOut(duration: 0.18))
                        {
                            selectedSection = .allDecks
                            reviewingSet = nil
                        }
                    }
                )
            }
            else
            {
                Text("No set selected")
                    .font(.title)
                    .foregroundStyle(AppColors.primaryText)
                    .padding()
            }

        case .quiz:
            if let _session = quizSession {
                QuizView(
                    session: _session,
                    onBack: {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedSection = .allDecks
                            quizSession = nil
                        }
                    },
                    onDone: {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedSection = .allDecks
                            quizSession = nil
                        }
                    }
                )
            } else {
                Text("No quiz session")
                    .font(.title)
                    .foregroundStyle(AppColors.primaryText)
                    .padding()
            }
            
        case .blocks:
            if let _set = blocksSet {
                BlocksView(
                    set: _set,
                    onBack: {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedSection = .allDecks
                            blocksSet = nil
                        }
                    }
                )
            } else {
                Text("No set selected")
                    .font(.title)
                    .foregroundStyle(AppColors.primaryText)
                    .padding()
            }
            
        case .ticTacToe:
            if let _set = ticTacToeSet {
                TicTacToeView(
                    set: _set,
                    gameMode: ticTacToeGameMode,
                    onBack: {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedSection = .allDecks
                            ticTacToeSet = nil
                        }
                    }
                )
            } else {
                Text("No set selected")
                    .font(.title)
                    .foregroundStyle(AppColors.primaryText)
                    .padding()
            }
        }
    }


    // shows the greeting card with quick stats
    private var greetingCard: some View
    {
        HStack(alignment: .center, spacing: 16)
        {
            ZStack
            {
                Circle()
                    .frame(width: 58, height: 58)
                    .glassEffect(
                        .regular.interactive(),
                        in: .circle
                    )

                Image(systemName: "bolt.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(AppColors.textOpacity90)
            }

            VStack(alignment: .leading, spacing: 4)
            {
                Text("Welcome back")
                    .font(.headline)
                    .foregroundStyle(AppColors.primaryText)

                Text("Let’s pick up where you left off")
                    .foregroundStyle(AppColors.textOpacity75)
            }

            Spacer()

            HStack(spacing: 16)
            {
                statPill(title: "Due Today", value: "12")
                statPill(title: "New", value: "5")
                statPill(title: "Streak", value: "7d")
            }
        }
        .padding(16)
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
    }

    // renders a stat pill for quick stats
    @ViewBuilder
    private func statPill(
        title: String,
        value: String
    ) -> some View
    {
        VStack(spacing: 2)
        {
            Text(value)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(AppColors.primaryText)

            Text(title)
                .font(.caption)
                .foregroundStyle(AppColors.textOpacity80)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AppColors.cardBackgroundLight)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(
                    AppColors.cardBackgroundStrong,
                    lineWidth: 1
                )
        )
    }

    // shows the quick action buttons row
    private var quickActions: some View
    {
        HStack(spacing: 12)
        {
            quickActionButton(
                title: "Review Now",
                systemImage: "play.fill",
                tint: Color.accentColor
            )

            quickActionButton(
                title: "New Deck",
                systemImage: "plus",
                tint: AppColors.gameModeBlue
            )

            quickActionButton(
                title: "Import",
                systemImage: "square.and.arrow.down",
                tint: AppColors.gameModePurple
            )

            Spacer()
        }
    }

    // renders a quick action button
    @ViewBuilder
    private func quickActionButton(
        title: String,
        systemImage: String,
        tint: Color
    ) -> some View
    {
        Button
        {
        }
        label:
        {
            HStack(spacing: 10)
            {
                Image(systemName: systemImage)
                Text(title)
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(AppColors.primaryText)
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .glassEffect(
                .regular.tint(tint),
                in: .rect(cornerRadius: 14)
            )
        }
        .buttonStyle(.plain)
    }

    // shows the recent decks grid of cards
    private var recentGrid: some View
    {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ],
            spacing: 12
        )
        {
            ForEach(sampleDecks, id: \.name)
            { deck in
                VStack(alignment: .leading, spacing: 10)
                {
                    HStack
                    {
                        Text(deck.name)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppColors.primaryText)

                        Spacer()

                        Image(systemName: deck.icon)
                            .foregroundStyle(
                                AppColors.textOpacity90
                            )
                    }

                    Text("Due: \(deck.due) • New: \(deck.new)")
                        .font(.caption)
                        .foregroundStyle(
                            AppColors.textOpacity80
                        )

                    ProgressView(value: deck.progress)
                        .tint(Color.accentColor)
                }
                .padding(14)
                .background(
                    RoundedRectangle(
                        cornerRadius: 18,
                        style: .continuous
                    )
                    .fill(AppColors.clear)
                    .glassEffect(
                        .regular,
                        in: .rect(cornerRadius: 18)
                    )
                )
            }
        }
    }

    // holds mock deck data for the recent grid
    private struct Deck: Identifiable
    {
        let id = UUID()
        let name: String
        let due: Int
        let new: Int
        let progress: Double
        let icon: String
    }

    private var sampleDecks: [Deck]
    {
        [
            Deck(
                name: "Spanish Basics",
                due: 6,
                new: 2,
                progress: 0.45,
                icon: "globe.europe.africa.fill"
            ),
            Deck(
                name: "Biology Terms",
                due: 3,
                new: 1,
                progress: 0.70,
                icon: "leaf.fill"
            ),
            Deck(
                name: "Algorithms",
                due: 2,
                new: 0,
                progress: 0.20,
                icon: "gearshape.2.fill"
            ),
            Deck(
                name: "History Dates",
                due: 1,
                new: 4,
                progress: 0.85,
                icon: "book.fill"
            ),
            Deck(
                name: "French Phrases",
                due: 8,
                new: 3,
                progress: 0.33,
                icon: "bonjour"
            ),
            Deck(
                name: "Chemistry",
                due: 5,
                new: 2,
                progress: 0.56,
                icon: "atom"
            )
        ]
    }

    // shows a compact profile pill in the top bar
    private struct ProfilePill: View
    {
        let username: String

        var body: some View
        {
            HStack(spacing: 10)
            {
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 20))
                    .foregroundStyle(AppColors.primaryText)

                Text(username)
                    .foregroundStyle(AppColors.textOpacity90)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(
                    cornerRadius: 16,
                    style: .continuous
                )
                .fill(AppColors.cardBackgroundLight)
            )
            .overlay(
                RoundedRectangle(
                    cornerRadius: 16,
                    style: .continuous
                )
                .stroke(
                    AppColors.cardBackgroundStrong,
                    lineWidth: 1
                )
            )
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
        guard let root = UserSession.currentUsername.flatMap({ DatabaseManager.userFolderURL(username: $0) }) else { return nil }
        guard let setURL = AllDecksActions.findSetFileURL(named: set.name, under: root) else { return nil }
        guard let data = try? Data(contentsOf: setURL) else { return nil }
        guard let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] else { return nil }
        guard let cardsAny = json["cards"] as? [Any] else { return nil }
        var cards: [Flashcard] = []
        for item in cardsAny {
            if let dict = item as? [String: Any] {
                let termKeys = ["term", "front", "question", "prompt"]
                let defKeys = ["definition", "back", "answer", "response"]
                if let term = termKeys.compactMap({ dict[$0] as? String }).first,
                   let def = defKeys.compactMap({ dict[$0] as? String }).first {
                    cards.append(Flashcard(term: term, definition: def))
                }
            }
        }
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

extension Notification.Name
{
    static let navigateToNewCardsRequested = Notification.Name(
        "navigateToNewCardsRequested"
    )
}

#Preview
{
    HomeView(currentScreen: .constant(.home))
}

