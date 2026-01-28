
import Foundation
import SwiftUI

struct HomeView: View
{
    @Binding var currentScreen: AppScreen
    @Binding var selectedSection: HomeSection
    @Binding var editingSetForNewSet: FlashcardSet?
    @Binding var reviewingSet: FlashcardSet?
    @Binding var quizSession: QuizSession?
    @Binding var blocksSet: FlashcardSet?
    @Binding var ticTacToeSet: FlashcardSet?
    @Binding var memoryLadderSet: FlashcardSet?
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
    
    @StateObject private var vm: HomeViewModel = HomeViewModel()

    @State private var showStreakDetail = false
    @State private var showQuestionsDetail = false
    @State private var showDueCardsDetail = false
    
    @State private var hoveringStreak = false
    @State private var hoveringQuestions = false
    @State private var hoveringAchievement = false
    
    @StateObject private var settingsManager = UserSettingsManager.shared
    @State private var homeContentDisplay: HomeContentOption = .recent
    @State private var isFirstAppearance: Bool = true
    @Environment(\.colorScheme) private var colorScheme
    
    private var animatedSelectedSection: Binding<HomeSection>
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
    
    var body: some View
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
            vm.loadDashboardData(option: homeContentDisplay)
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
                vm.loadDashboardData(option: homeContentDisplay)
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
    

    @ViewBuilder
    private func mainContent() -> some View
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
    
    private var searchContent: some View
    {
        SearchView(username: UserSession.currentUsername)
        { hit in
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
        .onReceive(NotificationCenter.default.publisher(for: .navigateToAchievementsRequested))
        { _ in
            withAnimation(.easeInOut(duration: 0.2))
            {
                selectedSection = .achievements
            }
        }
    }
    
    private var overviewContent: some View
    {
        ZStack(alignment: .topLeading)
        {
            ScrollView
            {
                VStack(alignment: .leading, spacing: 32)
                {
                    if let _stats = vm.dashboardStats
                    {
                        greetingCard(stats: _stats)
                    }

                    quickActionsSection

                    if vm.recentSets.isEmpty
                    {
                        emptySetsState
                    }
                    else if vm.recentSets.count < 3
                    {
                        recentSetsCompactLayout
                    }
                    else
                    {
                        recentSetsSection
                    }

                    if let _stats = vm.dashboardStats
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
    
    private func greetingCard(stats: DashboardStats) -> some View
    {
        HStack(alignment: .center, spacing: 24)
        {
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

            HStack(spacing: 16)
            {
                Button
                {
                    vm.loadSetsWithDueCards()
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

    @ViewBuilder
    private func statPill(
        title: String,
        value: String,
        icon: String,
        color: Color
    ) -> some View
    {
        StatPillView(
            title: title,
            value: value,
            icon: icon,
            color: color
        )
    }
    
    private func widgetsSection(stats: DashboardStats) -> some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            Text("Overview")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundStyle(AppColors.primaryText)

            HStack(spacing: 16)
            {
                Button
                {
                    showStreakDetail = true
                }
                label:
                {
                    streakWidget(days: stats.streak)
                }
                .buttonStyle(.plain)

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

                if let _achievement = vm.recentAchievement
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
            StreakDetailView(activeDays: vm.activeDays, streak: stats.streak)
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
            DueCardsDetailView(sets: vm.setsWithDueCards) { setName in
                showDueCardsDetail = false
                vm.navigateToSet(setName: setName) { hit in
                    SearchNavigationCoordinator.shared.pendingHit = hit
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        selectedSection = .allSets
                    }
                    NotificationCenter.default.post(name: .navigateToAllSetsRequested, object: hit)
                } onFallback: {
                    withAnimation(.easeInOut(duration: 0.2))
                    {
                        selectedSection = .allSets
                    }
                }
            }
        }
    }
    
    
    private func streakWidget(days: Int) -> some View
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
    
    private func achievementWidget(achievement: AchievementInfo) -> some View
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
    
    private func statsWidget(questions: Int, minutes: Int) -> some View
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
    

    
    private var quickActionsSection: some View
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

    private struct QuickActionButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
                .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
        }
    }

    private struct StatPillView: View
    {
        let title: String
        let value: String
        let icon: String
        let color: Color
        @State private var isHovered: Bool = false

        var body: some View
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
            .contentShape(Rectangle())
            .scaleEffect(isHovered ? 1.02 : 1.0)
            .brightness(isHovered ? 0.02 : 0.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isHovered)
            .onHover
            { hovering in
                isHovered = hovering
            }
        }
    }

    private struct QuickActionButtonView: View
    {
        let title: String
        let systemImage: String
        let tint: Color
        @State private var isHovered: Bool = false

        var body: some View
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
            .contentShape(Rectangle())
            .scaleEffect(isHovered ? 1.02 : 1.0)
            .brightness(isHovered ? 0.02 : 0.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isHovered)
            .onHover
            { hovering in
                isHovered = hovering
            }
        }
    }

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
            QuickActionButtonView(
                title: title,
                systemImage: systemImage,
                tint: tint
            )
        }
        .buttonStyle(QuickActionButtonStyle())
    }
    
    private var recentSetsSection: some View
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
                            vm.loadDashboardData(option: homeContentDisplay)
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
                ForEach(Array(vm.recentSets.prefix(6)), id: \.id)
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
    
    private var recentSetsCompactLayout: some View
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
                            vm.loadDashboardData(option: homeContentDisplay)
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
                ForEach(Array(vm.recentSets.prefix(6)), id: \.id)
                { setInfo in
                    setCard(setInfo: setInfo)
                        .frame(height: 140)
                }

                if min(vm.recentSets.count, 6) == 1
                {
                    createSetCard
                        .frame(height: 140)
                    createSetCard
                        .frame(height: 140)
                }
                else if min(vm.recentSets.count, 6) == 2
                {
                    createSetCard
                        .frame(height: 140)
                }
            }
        }
    }
    
    private var createSetCard: some View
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
                        in: .rect(cornerRadius: 20)
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .stroke(AppColors.borderColor.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
                    )
            )
        }
        .buttonStyle(.plain)
    }
    
    
    private var emptySetsState: some View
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
    
    @ViewBuilder
    private func setCard(setInfo: SetCardInfo) -> some View
    {
        SetCardView(setInfo: setInfo, onTap: {
            vm.navigateToSet(setName: setInfo.name) { hit in
                SearchNavigationCoordinator.shared.pendingHit = hit
                withAnimation(.easeInOut(duration: 0.2))
                {
                    selectedSection = .allSets
                }
                NotificationCenter.default.post(name: .navigateToAllSetsRequested, object: hit)
            } onFallback: {
                withAnimation(.easeInOut(duration: 0.2))
                {
                    selectedSection = .allSets
                }
            }
        })
    }
    
    private struct SetCardView: View
    {
        let setInfo: SetCardInfo
        let onTap: () -> Void
        @State private var isHovered = false
        @Environment(\.colorScheme) private var colorScheme
        
        var body: some View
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
                        in: .rect(cornerRadius: 20)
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

    private struct ProfilePill: View
    {
        let username: String
        @Environment(\.colorScheme) private var colorScheme
        @StateObject private var settingsManager = UserSettingsManager.shared
        @State private var profileImage: NSImage? = nil

        var body: some View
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
                    .glassEffect(.regular, in: .rect(cornerRadius: 14))
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                    .stroke(AppColors.borderColor, lineWidth: 1)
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


extension Notification.Name
{
    static let navigateToNewSetRequested = Notification.Name(
        "navigateToNewSetRequested"
    )
}
