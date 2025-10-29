import SwiftUI
import Foundation

/// Unified Stats View that displays analytics for all game modes
struct UnifiedStatsView: View {
    @State private var selectedTab: GameModeTab = .blocks
    @State private var selectedSetId: Int? = nil
    @State private var availableSets: [FlashcardSetInfo] = []
    @State private var isLoadingSets = true
    
    enum GameModeTab: String, CaseIterable {
        case blocks = "Blocks"
        case ticTacToe = "TicTacToe"
        case memoryLadder = "Memory Ladder"
        
        var icon: String {
            switch self {
            case .blocks: return "square.grid.3x3"
            case .ticTacToe: return "gamecontroller"
            case .memoryLadder: return "brain.head.profile"
            }
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Set selector
            HStack {
                Text("Flashcard Set:")
                    .font(.headline)
                    .foregroundColor(AppColors.primaryText)
                
                Picker("Select Set", selection: $selectedSetId) {
                    Text("All Sets").tag(nil as Int?)
                    ForEach(availableSets, id: \.id) { set in
                        Text(set.name).tag(set.id as Int?)
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: 200)
                
                Spacer()
                
                if isLoadingSets {
                    ProgressView()
                        .scaleEffect(0.8)
                        .tint(AppColors.primaryText)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(AppColors.cardBackground)
            
            Divider()
                .background(AppColors.dividerColor)
            
            // Tab selector
            HStack(spacing: 0) {
                ForEach(GameModeTab.allCases, id: \.self) { tab in
                    Button(action: {
                        selectedTab = tab
                    }) {
                        VStack(spacing: 8) {
                            Image(systemName: tab.icon)
                                .font(.title2)
                            Text(tab.rawValue)
                                .font(.caption)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: selectedTab == tab ? 12 : 0, style: .continuous)
                                .fill(selectedTab == tab ? AppColors.accentColorLight : Color.clear)
                        )
                        .foregroundColor(selectedTab == tab ? AppColors.accentColor : AppColors.textOpacity70)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.top, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 12))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
            .padding(.horizontal)
            
            Divider()
                .background(AppColors.dividerColor)
            
            // Content for selected tab
            Group {
                switch selectedTab {
                case .blocks:
                    BlocksStatsView(selectedSetId: selectedSetId)
                case .ticTacToe:
                    TicTacToeStatsView(selectedSetId: selectedSetId)
                case .memoryLadder:
                    MemoryLadderStatsView(selectedSetId: selectedSetId)
                }
            }
        }
        .onAppear {
            loadAvailableSets()
        }
    }
    
    private func loadAvailableSets() {
        isLoadingSets = true
        DispatchQueue.global(qos: .userInitiated).async {
            let sets = FlashcardSetManager.shared.getAllSets()
            DispatchQueue.main.async {
                self.availableSets = sets
                self.selectedSetId = sets.first?.id
                self.isLoadingSets = false
            }
        }
    }
}
