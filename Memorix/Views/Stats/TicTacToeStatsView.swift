import SwiftUI
import Foundation
import SQLite3

// provide SQLITE_TRANSIENT for Swift SQLite3 bindings
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct TicTacToeStatsView: View {
    @State private var analyticsData: TTTAnalyticsData?
    @State private var isLoading = true
    @State private var errorMessage: String?
    
    private let tttDAO = TTTSessionDAO.shared
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if isLoading {
                    ProgressView("Loading analytics...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let error = errorMessage {
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 48))
                            .foregroundColor(.orange)
                        Text("Unable to load analytics")
                            .font(.title2)
                            .fontWeight(.semibold)
                        Text(error)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                        Button("Retry") {
                            loadAnalyticsData()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding()
                } else if let data = analyticsData {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text("TicTacToe Analytics")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                        
                        Text("Game performance and learning insights")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal)
                    
                    // Statistics Cards
                    LazyVGrid(columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ], spacing: 16) {
                        StatCard(
                            title: "Total Sessions",
                            value: "\(data.totalSessions)",
                            icon: "gamecontroller.fill",
                            color: .blue
                        )
                        
                        StatCard(
                            title: "Total Games",
                            value: "\(data.totalGames)",
                            icon: "checkmark.circle.fill",
                            color: .green
                        )
                        
                        StatCard(
                            title: "Wins",
                            value: "\(data.wins)",
                            icon: "crown.fill",
                            color: .yellow
                        )
                        
                        StatCard(
                            title: "Losses",
                            value: "\(data.losses)",
                            icon: "xmark.circle.fill",
                            color: .red
                        )
                        
                        StatCard(
                            title: "Draws",
                            value: "\(data.draws)",
                            icon: "equal.circle.fill",
                            color: .gray
                        )
                        
                        StatCard(
                            title: "Win Rate",
                            value: data.totalGames > 0 ? String(format: "%.1f%%", (Double(data.wins) / Double(data.totalGames)) * 100) : "0%",
                            icon: "percent",
                            color: .purple
                        )
                        
                        StatCard(
                            title: "Avg Accuracy",
                            value: String(format: "%.1f%%", data.averageAccuracy * 100),
                            icon: "target",
                            color: .cyan
                        )
                        
                        StatCard(
                            title: "Avg Moves",
                            value: String(format: "%.1f", data.averageMoves),
                            icon: "arrow.triangle.2.circlepath",
                            color: .orange
                        )
                    }
                    .padding(.horizontal)
                    
                    // AI Settings
                    if data.averageAIDepth > 0 {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("AI Difficulty")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .padding(.horizontal)
                            
                            HStack(spacing: 20) {
                                VStack(alignment: .leading) {
                                    Text("Avg Depth")
                                        .font(.headline)
                                    Text(String(format: "%.1f", data.averageAIDepth))
                                        .font(.title)
                                        .fontWeight(.bold)
                                        .foregroundColor(.blue)
                                }
                                
                                Spacer()
                                
                                if data.averageRemediation > 0 {
                                    VStack(alignment: .trailing) {
                                        Text("Remediation")
                                            .font(.headline)
                                        Text(String(format: "%.1f", data.averageRemediation))
                                            .font(.title2)
                                            .fontWeight(.semibold)
                                    }
                                }
                            }
                            .padding()
                            .background(Color(NSColor.controlBackgroundColor))
                            .cornerRadius(12)
                            .padding(.horizontal)
                        }
                    }
                    
                    // Recent Sessions
                    if !data.recentSessions.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Recent Sessions")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .padding(.horizontal)
                            
                            LazyVStack(spacing: 8) {
                                ForEach(data.recentSessions.prefix(5), id: \.sessionId) { session in
                                    TTTSessionRowView(session: session)
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                }
            }
            .padding(.vertical)
        }
        .onAppear {
            loadAnalyticsData()
        }
    }
    
    private func loadAnalyticsData() {
        isLoading = true
        errorMessage = nil
        
        guard let ids = getUserIdAndSetId() else {
            errorMessage = "No user logged in or no sets found"
            isLoading = false
            return
        }
        
        DispatchQueue.global(qos: .userInitiated).async {
            let data = self.tttDAO.getAnalyticsData(userId: Int(ids.userId), setId: Int(ids.setId))
            
            DispatchQueue.main.async {
                self.analyticsData = data
                self.isLoading = false
                
                if data == nil {
                    self.errorMessage = "No analytics data available"
                }
            }
        }
    }
}

struct TTTSessionRowView: View {
    let session: TTTSessionSummary
    
    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter
    }
    
    private var durationFormatter: DateComponentsFormatter {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.minute, .second]
        formatter.unitsStyle = .abbreviated
        return formatter
    }
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(session.totalGames) games")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Text(dateFormatter.string(from: session.sessionDate))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                if let depth = session.aiDepth {
                    Label("Depth: \(depth)", systemImage: "brain")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                if let duration = session.duration {
                    Text(durationFormatter.string(from: duration) ?? "")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
    }
}
