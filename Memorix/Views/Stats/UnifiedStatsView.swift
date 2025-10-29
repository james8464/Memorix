import SwiftUI
import Foundation

/// Unified Stats View that displays analytics for all game modes
struct UnifiedStatsView: View {
    @State private var selectedTab: GameModeTab = .blocks
    
    enum GameModeTab: String, CaseIterable {
        case blocks = "Blocks"
        case ticTacToe = "TicTacToe"
        case memoryLadder = "Memory Ladder"
        
        var icon: String {
            switch self {
            case .blocks: return "square.grid.3x3"
            case .ticTacToe: return "gamecontroller"
            case .memoryLadder: return "ladder"
            }
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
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
                        .background(selectedTab == tab ? Color.accentColor.opacity(0.2) : Color.clear)
                        .foregroundColor(selectedTab == tab ? .accentColor : .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(8)
            .padding(.horizontal)
            .padding(.top)
            
            Divider()
            
            // Content for selected tab
            Group {
                switch selectedTab {
                case .blocks:
                    BlocksStatsView()
                case .ticTacToe:
                    TicTacToeStatsView()
                case .memoryLadder:
                    MemoryLadderStatsView()
                }
            }
        }
    }
}
