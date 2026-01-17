import SwiftUI
// humanised

import Foundation

struct UnifiedStatsView: View
{
    @State private var selectedTab: GameModeTab = .blocks
    @State private var selectedSetId: Int? = nil
    @State private var availableSets: [FlashcardSetInfo] = []
    @State private var isLoadingSets = true
    
    enum GameModeTab: String, CaseIterable
    {
        case blocks = "Blocks"
        case ticTacToe = "TicTacToe"
        case memoryLadder = "Memory Ladder"
        case quiz = "Quiz"
        case flashcardReview = "Review"
        
        var icon: String
        {
            switch self
            {
            case .blocks:
                return "square.grid.3x3"
            case .ticTacToe:
                return "gamecontroller"
            case .memoryLadder:
                return "brain.head.profile"
            case .quiz:
                return "doc.on.clipboard"
            case .flashcardReview:
                return "rectangle.stack"
            }
        }
    }
    
    var body: some View
    {
        VStack(spacing: 16)
        {
            // toolbar area
            HStack(spacing: 12)
            {
                SetPickerPill(availableSets: availableSets,
                              selectedSetId: $selectedSetId,
                              isLoading: isLoadingSets)
                
                Spacer(minLength: 8)
                
                LiquidGlassTabBar(selection: $selectedTab, tabs: GameModeTab.allCases)
            }
            .padding(.horizontal)
            
            // content for selected tab
            Group
            {
                switch selectedTab
                {
                case .blocks:
                    BlocksStatsView(selectedSetId: selectedSetId)
                case .ticTacToe:
                    TicTacToeStatsView(selectedSetId: selectedSetId)
                case .memoryLadder:
                    MemoryLadderStatsView(selectedSetId: selectedSetId)
                case .quiz:
                    QuizStatsView(selectedSetId: selectedSetId)
                case .flashcardReview:
                    FlashcardReviewStatsView(selectedSetId: selectedSetId)
                }
            }
            .id("\(selectedTab.rawValue)-\(selectedSetId?.description ?? "all")")
            .transition(.opacity)
            .contentTransition(.opacity)
            .animation(.easeInOut(duration: 0.22), value: selectedTab)
            .animation(.easeInOut(duration: 0.22), value: selectedSetId)
        }
        .padding(.top, 24)
        .ignoresSafeArea(.container, edges: .top)
        .onAppear
        {
            loadAvailableSets()
        }
    }
    
    // gets the available sets then defaults the picker to All Sets
    private func loadAvailableSets()
    {
        isLoadingSets = true
        DispatchQueue.global(qos: .userInitiated).async
        {
            let _sets = FlashcardSetManager.shared.getAllSets()
            DispatchQueue.main.async
            {
                self.availableSets = _sets
                // default to "All Sets" (nil)
                self.selectedSetId = nil
                self.isLoadingSets = false
            }
        }
    }
}

// MARK: - Set Picker Pill
private struct SetPickerPill: View
{
    let availableSets: [FlashcardSetInfo]
    @Binding var selectedSetId: Int?
    let isLoading: Bool
    
    var body: some View
    {
        HStack(spacing: 8)
        {
            Image(systemName: "square.stack.3d.up")
                .font(.headline)
                .foregroundColor(AppColors.textOpacity85)
            
            // wrap picker mutations in an explicit animation so content crossfades
            let _animatedSelection = Binding<Int?>(
                get:
                {
                    selectedSetId
                },
                set:
                { _new in
                    withAnimation(.easeInOut(duration: 0.22))
                    {
                        selectedSetId = _new
                    }
                }
            )

            Picker("Select Set", selection: _animatedSelection)
            {
                Text("All Sets").tag(nil as Int?)
                ForEach(availableSets, id: \.id)
                { _set in
                    Text(_set.name).tag(_set.id as Int?)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(minWidth: 160)
            
            if isLoading
            {
                ProgressView()
                    .controlSize(.small)
                    .tint(AppColors.textOpacity85)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
}

// MARK: - Liquid Glass Tab Bar
private struct LiquidGlassTabBar: View
{
    @Binding var selection: UnifiedStatsView.GameModeTab
    let tabs: [UnifiedStatsView.GameModeTab]
    
    var body: some View
    {
        GeometryReader
        { _proxy in
            let _width = _proxy.size.width
            let _segment = max((_width - 12) / CGFloat(max(tabs.count, 1)), 44)
            let _index = CGFloat(tabs.firstIndex(of: selection) ?? 0)
            
            ZStack(alignment: .leading)
            {
                // tab bar container
                Capsule(style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
                
                // animated selection pill
                Capsule(style: .continuous)
                    .fill(AppColors.accentColorLight)
                    .frame(width: _segment - 8, height: 32)
                    .offset(x: 6 + _index * _segment)
                    .shadow(color: AppColors.accentColor.opacity(0.12), radius: 8, x: 0, y: 2)
                    .animation(.interpolatingSpring(stiffness: 220, damping: 24), value: selection)
                
                // tabs
                HStack(spacing: 0)
                {
                    ForEach(Array(tabs.enumerated()), id: \.offset)
                    { _item in
                        let _tab = _item.element
                        Button
                        {
                            withAnimation(.easeInOut(duration: 0.22))
                            {
                                selection = _tab
                            }
                        }
                        label:
                        {
                            HStack(spacing: 6)
                            {
                                Image(systemName: _tab.icon)
                                    .font(.body)
                                Text(_tab.rawValue)
                                    .font(.callout)
                            }
                            .frame(width: _segment, height: 44)
                            .contentShape(Rectangle())
                            .foregroundColor(selection == _tab ? AppColors.accentColor : AppColors.textOpacity85)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(height: 44)
        .padding(6)
    }
}
