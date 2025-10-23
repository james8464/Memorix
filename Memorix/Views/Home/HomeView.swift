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
                        withAnimation(.easeInOut(duration: 0.2)) {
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
                        withAnimation(.easeInOut(duration: 0.2)) {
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
                Text("No set selected")
                    .font(.title)
                    .foregroundStyle(AppColors.primaryText)
                    .padding()
            }
            
        case .testing:
            if let _set = testingSet {
                TestingView(
                    session: TestingSession(
                        deckName: _set.name,
                        setName: _set.name,
                        userId: nil,
                        cards: loadTestingCards(from: _set)
                    ),
                    onBack: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedSection = .allDecks
                            testingSet = nil
                        }
                    },
                    onDone: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedSection = .allDecks
                            testingSet = nil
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
    
    // Load flashcards for testing mode
    private func loadTestingCards(from set: FlashcardSet) -> [TestingFlashcard] {
        guard let setURL = UserSession.getSetURL(for: set.name) else { return [] }
        
        let loadedCards = MarkupParser.loadFlashcardsWithMarkup(fileURL: setURL)
        
        // Get flashcard IDs from database
        var flashcardIds: [String: Int] = [:]
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return [] }
            defer { sqlite3_close(db) }
            
            // Get set ID first
            guard let username = UserSession.currentUsername else { return [] }
            var setId: Int64 = 0
            var stmt: OpaquePointer?
            let setSQL = "SELECT id FROM flashcard_sets WHERE user_id=(SELECT id FROM users WHERE username=?) AND file_path=? LIMIT 1;"
            if sqlite3_prepare_v2(db, setSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 2, (setURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if sqlite3_step(stmt) == SQLITE_ROW {
                    setId = sqlite3_column_int64(stmt, 0)
                }
                sqlite3_finalize(stmt)
            }
            
            if setId != 0 {
                // Get flashcard IDs
                let flashcardSQL = "SELECT id, term, definition FROM flashcards WHERE set_id=?;"
                if sqlite3_prepare_v2(db, flashcardSQL, -1, &stmt, nil) == SQLITE_OK {
                    sqlite3_bind_int64(stmt, 1, setId)
                    while sqlite3_step(stmt) == SQLITE_ROW {
                        let id = Int(sqlite3_column_int64(stmt, 0))
                        if let termCString = sqlite3_column_text(stmt, 1),
                           let defCString = sqlite3_column_text(stmt, 2) {
                            let term = String(cString: termCString)
                            let definition = String(cString: defCString)
                            let key = "\(term)|\(definition)"
                            flashcardIds[key] = id
                        }
                    }
                    sqlite3_finalize(stmt)
                }
            }
        } catch {
            // If database fails, continue without IDs
        }
        
        return loadedCards.map { card in
            let term = String(card.0.characters)
            let definition = String(card.1.characters)
            let key = "\(term)|\(definition)"
            let flashcardId = flashcardIds[key]
            
            return TestingFlashcard(
                term: term,
                definition: definition,
                flashcardId: flashcardId
            )
        }
    }
}

extension Notification.Name
{
    static let navigateToNewCardsRequested = Notification.Name(
        "navigateToNewCardsRequested"
    )
}


