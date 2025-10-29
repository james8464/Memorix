import SwiftUI
import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct TicTacToeStatsView: View {
    let selectedSetId: Int?
    @State private var analyticsData: TTTAnalyticsData?
    @State private var allSessions: [TTTSessionSummary] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var showSessionDetail = false
    @State private var selectedSessionDetail: TTTSessionDetail? = nil
    
    private let tttDAO = TTTSessionDAO.shared
    
    init(selectedSetId: Int? = nil) {
        self.selectedSetId = selectedSetId
    }
    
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
                    
                    // All Sessions
                    if !allSessions.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("All Sessions")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .padding(.horizontal)
                            
                            LazyVStack(spacing: 8) {
                                ForEach(allSessions, id: \.sessionId) { session in
                                    Button(action: {
                                        presentSessionDetail(sessionId: session.sessionId)
                                    }) {
                                        TTTSessionRowView(session: session)
                                    }
                                    .buttonStyle(SessionRowButtonStyle())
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
        .onChange(of: selectedSetId) { _ in
            loadAnalyticsData()
        }
        .sheet(isPresented: $showSessionDetail) {
            if let detail = selectedSessionDetail {
                TTTSessionDetailView(session: detail, isPresented: $showSessionDetail)
                    .frame(width: 800, height: 600)
            }
        }
    }
    
    private func loadAnalyticsData() {
        isLoading = true
        errorMessage = nil
        
        guard let userId = getUserIdAndSetId()?.userId else {
            errorMessage = "No user logged in"
            isLoading = false
            return
        }
        
        DispatchQueue.global(qos: .userInitiated).async {
            let setId = self.selectedSetId ?? Int(getUserIdAndSetId()?.setId ?? 0)
            let data = self.tttDAO.getAnalyticsData(userId: Int(userId), setId: setId)
            let sessions = self.tttDAO.getAllSessions(userId: Int(userId), setId: setId)
            
            DispatchQueue.main.async {
                self.analyticsData = data
                self.allSessions = sessions
                self.isLoading = false
                
                if data == nil {
                    self.errorMessage = "No analytics data available"
                }
            }
        }
    }
    
    private func presentSessionDetail(sessionId: Int64) {
        DispatchQueue.global(qos: .userInitiated).async {
            let detail = self.tttDAO.getSessionDetail(sessionId: sessionId)
            DispatchQueue.main.async {
                self.selectedSessionDetail = detail
                self.showSessionDetail = true
            }
        }
    }
    
    private func getUserIdAndSetId() -> (userId: Int64, setId: Int64)? {
        guard let username = UserSession.currentUsername else { return nil }
        
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
            var db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else {
                return nil
            }
            defer { sqlite3_close(db) }
            
            var userId: Int64 = 0
            var stmt: OpaquePointer?
            let userSQL = "SELECT id FROM users WHERE username = ? LIMIT 1;"
            if sqlite3_prepare_v2(db, userSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_text(stmt, 1, username, -1, SQLITE_TRANSIENT)
                if sqlite3_step(stmt) == SQLITE_ROW {
                    userId = sqlite3_column_int64(stmt, 0)
                }
                sqlite3_finalize(stmt)
            }
            
            let setId = selectedSetId ?? 1 // Default to set 1 if no specific set selected
            return (userId: userId, setId: Int64(setId))
        } catch {
            return nil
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
                    .foregroundColor(AppColors.primaryText)
                
                Text(dateFormatter.string(from: session.sessionDate))
                    .font(.caption)
                    .foregroundColor(AppColors.textOpacity70)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                if let depth = session.aiDepth {
                    Label("Depth: \(depth)", systemImage: "brain")
                        .font(.caption)
                        .foregroundColor(AppColors.textOpacity70)
                }
                
                if let duration = session.duration {
                    Text(durationFormatter.string(from: duration) ?? "")
                        .font(.caption2)
                        .foregroundColor(AppColors.textOpacity70)
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
}

// MARK: - Session Detail View
struct TTTSessionDetailView: View {
    let session: TTTSessionDetail
    @Binding var isPresented: Bool
    
    var body: some View {
        VStack(spacing: 0) {
            // Header bar
            HStack {
                Text("Session Details")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(AppColors.primaryText)
                
                Spacer()
                
                Button(action: { isPresented = false }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(AppColors.textOpacity70)
                }
                .buttonStyle(.plain)
            }
            .padding()
            .background(AppColors.cardBackground)
            
            Divider()
                .background(AppColors.dividerColor)
            
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Session ID
                    HStack {
                        Text("Session ID: \(session.sessionId)")
                            .font(.subheadline)
                            .foregroundColor(AppColors.textOpacity70)
                    }
                    .padding(.horizontal)
                    .padding(.top, 8)
                    
                    // Performance Metrics
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Performance")
                            .font(.title3)
                            .fontWeight(.semibold)
                            .foregroundColor(AppColors.primaryText)
                            .padding(.horizontal)
                        
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
                            let gamesWon = session.games.filter { $0.result == "win" }.count
                            let gamesLost = session.games.filter { $0.result == "loss" }.count
                            let gamesTied = session.games.filter { $0.result == "draw" }.count
                            let winRate = session.games.isEmpty ? 0.0 : Double(gamesWon) / Double(session.games.count) * 100.0
                            
                            MetricCard(title: "Games Won", value: "\(gamesWon)", color: .green)
                            MetricCard(title: "Games Lost", value: "\(gamesLost)", color: .red)
                            MetricCard(title: "Games Tied", value: "\(gamesTied)", color: .orange)
                            MetricCard(title: "Win Rate", value: String(format: "%.1f%%", winRate), color: .blue)
                        }
                        .padding(.horizontal)
                    }
                    
                    // Session Info
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Session Info")
                            .font(.title3)
                            .fontWeight(.semibold)
                            .foregroundColor(AppColors.primaryText)
                            .padding(.horizontal)
                        
                        VStack(alignment: .leading, spacing: 12) {
                            InfoRow(label: "Started", value: dateFormatter.string(from: session.startDate))
                            InfoRow(label: "Ended", value: session.endDate.map(dateFormatter.string) ?? "In Progress")
                            if let duration = session.duration {
                                InfoRow(label: "Duration", value: durationFormatter.string(from: duration) ?? "")
                            }
                            InfoRow(label: "AI Depth", value: session.aiDepth.map(String.init) ?? "N/A")
                        }
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color.clear)
                                .glassEffect(.regular, in: .rect(cornerRadius: 16))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(AppColors.borderColor, lineWidth: 1)
                        )
                        .padding(.horizontal)
                    }
                    
                    // Individual Games
                    if !session.games.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Games (\(session.games.count))")
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundColor(AppColors.primaryText)
                                .padding(.horizontal)
                            
                            ForEach(session.games, id: \.gameId) { game in
                                GameRowView(game: game)
                                    .padding(.horizontal)
                            }
                        }
                    }
                }
                .padding(.vertical)
            }
        }
        .background(AppColors.background)
    }
    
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
}

// MARK: - Supporting Views
fileprivate struct MetricCard: View {
    let title: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundColor(AppColors.textOpacity70)
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(color)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
}

fileprivate struct InfoRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(AppColors.textOpacity85)
                .frame(width: 100, alignment: .leading)
            Spacer()
            Text(value)
                .font(.subheadline)
                .foregroundColor(AppColors.primaryText)
        }
    }
}

fileprivate struct GameRowView: View {
    let game: TTTGameSummary
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Game \(game.gameId)")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(AppColors.primaryText)
                
                Text("Result: \(game.result.capitalized)")
                    .font(.caption)
                    .foregroundColor(AppColors.textOpacity70)
            }
            
            Spacer()
            
            if let duration = game.duration {
                Text(durationFormatter.string(from: duration) ?? "")
                    .font(.caption)
                    .foregroundColor(AppColors.textOpacity70)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
    
    private var durationFormatter: DateComponentsFormatter {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.minute, .second]
        formatter.unitsStyle = .abbreviated
        return formatter
    }
}
