import SwiftUI

import Foundation

struct UnifiedStatsView: View
{
    @State private var selectedTab: GameModeTab = .flashcardReview
    @State private var selectedSetId: Int? = nil
    @State private var availableSets: [FlashcardSetInfo] = []
    @State private var isLoadingSets = true
    
    enum GameModeTab: String, CaseIterable
    {
        case flashcardReview = "Review"
        case quiz = "Quiz"
        case blocks = "Blocks"
        case memoryLadder = "Memory Ladder"
        case ticTacToe = "TicTacToe"
        
        var icon: String
        {
            switch self
            {
            case .flashcardReview:
                return "rectangle.stack"
            case .quiz:
                return "doc.on.clipboard"
            case .blocks:
                return "square.grid.3x3"
            case .memoryLadder:
                return "brain.head.profile"
            case .ticTacToe:
                return "gamecontroller"
            }
        }
    }
    
    var body: some View
    {
        VStack(spacing: 16)
        {
            HStack(spacing: 12)
            {
                SetPickerPill(availableSets: availableSets,
                              selectedSetId: $selectedSetId,
                              isLoading: isLoadingSets)
                
                Spacer(minLength: 8)
                
                LiquidGlassTabBar(selection: $selectedTab, tabs: GameModeTab.allCases)
            }
            .padding(.horizontal)
            
            Group
            {
                switch selectedTab
                {
                case .flashcardReview:
                    FlashcardReviewStatsView(selectedSetId: selectedSetId)
                case .quiz:
                    QuizStatsView(selectedSetId: selectedSetId)
                case .blocks:
                    BlocksStatsView(selectedSetId: selectedSetId)
                case .memoryLadder:
                    MemoryLadderStatsView(selectedSetId: selectedSetId)
                case .ticTacToe:
                    TicTacToeStatsView(selectedSetId: selectedSetId)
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
        .onAppear { loadAvailableSets() }
    }
    
    private func loadAvailableSets()
    {
        isLoadingSets = true
        DispatchQueue.global(qos: .userInitiated).async
        {
            let sets = FlashcardSetManager.shared.getAllSets()
            DispatchQueue.main.async
            {
                availableSets = sets
                selectedSetId = nil
                isLoadingSets = false
            }
        }
    }
}

private struct SetPickerPill: View
{
    let availableSets: [FlashcardSetInfo]
    @Binding var selectedSetId: Int?
    let isLoading: Bool
    
    var body: some View
    {
        HStack(spacing: 8)
        {
            Image(systemName: "square.stack.3d.up").font(.headline).foregroundColor(AppColors.textOpacity85)
            
            let animatedSelection = Binding<Int?>(get: { selectedSetId }, set: { newValue in withAnimation(.easeInOut(duration: 0.22)) { selectedSetId = newValue } })
            
            Picker("Select Set", selection: animatedSelection)
            {
                Text("All Sets").tag(nil as Int?)
                ForEach(availableSets, id: \.id) { set in
                    Text(set.name).tag(set.id as Int?)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(minWidth: 160)
            
            if isLoading
            {
                ProgressView().controlSize(.small).tint(AppColors.textOpacity85)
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

private struct LiquidGlassTabBar: View
{
    @Binding var selection: UnifiedStatsView.GameModeTab
    let tabs: [UnifiedStatsView.GameModeTab]
    
    var body: some View
    {
        GeometryReader
        { proxy in
            let width = proxy.size.width
            let segment = max((width - 12) / CGFloat(max(tabs.count, 1)), 44)
            let index = CGFloat(tabs.firstIndex(of: selection) ?? 0)
            
            ZStack(alignment: .leading)
            {
                Capsule(style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
                
                Capsule(style: .continuous)
                    .fill(AppColors.accentColorLight)
                    .frame(width: segment - 8, height: 32)
                    .offset(x: 6 + index * segment)
                    .shadow(color: AppColors.accentColor.opacity(0.12), radius: 8, x: 0, y: 2)
                    .animation(.interpolatingSpring(stiffness: 220, damping: 24), value: selection)
                
                HStack(spacing: 0)
                {
                    ForEach(Array(tabs.enumerated()), id: \.offset) { item in
                        let tab = item.element
                        Button {
                            withAnimation(.easeInOut(duration: 0.22)) { selection = tab }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: tab.icon).font(.body)
                                Text(tab.rawValue).font(.callout)
                            }
                            .frame(width: segment, height: 44)
                            .contentShape(Rectangle())
                            .foregroundColor(selection == tab ? AppColors.accentColor : AppColors.textOpacity85)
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
