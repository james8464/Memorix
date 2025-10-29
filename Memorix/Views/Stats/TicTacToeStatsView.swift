import SwiftUI
import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct TicTacToeStatsView: View {
    let selectedSetId: Int?
    @State private var analyticsData: TTTAnalyticsData?
    @State private var allSessions: [TTTSessionSummary] = []
    @State private var errorMessage: String?
    @State private var selectedSessionDetail: TTTSessionDetail? = nil
    
    private let tttDAO = TTTSessionDAO.shared
    
    init(selectedSetId: Int? = nil) {
        self.selectedSetId = selectedSetId
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if analyticsData == nil && errorMessage == nil && allSessions.isEmpty {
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
                        TTTStatCard(
                            title: "Total Sessions",
                            value: "\(data.totalSessions)",
                            icon: "gamecontroller.fill",
                            color: .blue
                        )
                        
                        TTTStatCard(
                            title: "Total Games",
                            value: "\(data.totalGames)",
                            icon: "checkmark.circle.fill",
                            color: .green
                        )
                        
                        TTTStatCard(
                            title: "Wins",
                            value: "\(data.wins)",
                            icon: "crown.fill",
                            color: .yellow
                        )
                        
                        TTTStatCard(
                            title: "Losses",
                            value: "\(data.losses)",
                            icon: "xmark.circle.fill",
                            color: .red
                        )
                        
                        TTTStatCard(
                            title: "Draws",
                            value: "\(data.draws)",
                            icon: "equal.circle.fill",
                            color: .gray
                        )
                        
                        TTTStatCard(
                            title: "Win Rate",
                            value: data.totalGames > 0 ? String(format: "%.1f%%", (Double(data.wins) / Double(data.totalGames)) * 100) : "0%",
                            icon: "percent",
                            color: .purple
                        )
                        
                        TTTStatCard(
                            title: "Avg Accuracy",
                            value: String(format: "%.1f%%", data.averageAccuracy * 100),
                            icon: "target",
                            color: .cyan
                        )
                        
                        TTTStatCard(
                            title: "Avg Moves",
                            value: String(format: "%.1f", data.averageMoves),
                            icon: "arrow.triangle.2.circlepath",
                            color: .orange
                        )
                    }
                    .padding(.horizontal)
                    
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
        .scrollIndicators(.never)
        .onAppear {
            loadAnalyticsData()
        }
        .onChange(of: selectedSetId) { _ in
            loadAnalyticsData()
        }
        .sheet(item: $selectedSessionDetail) { detail in
            TTTSessionDetailView(session: detail, isPresented: Binding(
                get: { selectedSessionDetail != nil },
                set: { if !$0 { selectedSessionDetail = nil } }
            ))
            .frame(width: 800, height: 600)
        }
    }
    
    private func loadAnalyticsData() {
        errorMessage = nil
        
        guard let userId = getUserIdAndSetId()?.userId else {
            errorMessage = "No user logged in"
            return
        }
        
        DispatchQueue.global(qos: .userInitiated).async {
            let setId = self.selectedSetId ?? Int(getUserIdAndSetId()?.setId ?? 0)
            let data = self.tttDAO.getAnalyticsData(userId: Int(userId), setId: setId)
            let sessions = self.tttDAO.getAllSessions(userId: Int(userId), setId: setId)
            
            DispatchQueue.main.async {
                self.analyticsData = data
                self.allSessions = sessions
                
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
            
            let setId = selectedSetId ?? 1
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

fileprivate struct TTTStatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(color)
                    .font(.title2)
                
                Spacer()
            }
            
            Text(title)
                .font(.caption)
                .foregroundColor(AppColors.textOpacity70)
            
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(AppColors.primaryText)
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

// MARK: - Session Detail View
struct TTTSessionDetailView: View {
    let session: TTTSessionDetail
    @Binding var isPresented: Bool
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            AppColors.background
                .edgesIgnoringSafeArea(.all)
            
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text("TicTacToe Session Details")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .foregroundColor(AppColors.primaryText)
                        
                        Text("Detailed performance and game info for this session")
                            .font(.subheadline)
                            .foregroundColor(AppColors.textOpacity70)
                    }
                    .padding(.horizontal)
                    
                    // Calculate metrics outside LazyVGrid for reuse
                    let gamesPlayed = session.games.count
                    let wins = session.games.filter { $0.result == "win" }.count
                    let losses = session.games.filter { $0.result == "loss" }.count
                    let draws = session.games.filter { $0.result == "draw" }.count
                    let winRate = gamesPlayed == 0 ? 0.0 : Double(wins) / Double(gamesPlayed) * 100.0
                    let avgAccuracy = session.games.isEmpty ? 0.0 : session.games.map { $0.humanAccuracy }.reduce(0, +) / Double(session.games.count)
                    let aiDepthString = session.aiDepth.map { String($0) } ?? "N/A"
                    
                    // Stat Cards
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 2), spacing: 16) {
                        TTTStatCard(title: "Games Played", value: "\(gamesPlayed)", icon: "gamecontroller.fill", color: .blue)
                        TTTStatCard(title: "Wins", value: "\(wins)", icon: "crown.fill", color: .yellow)
                        TTTStatCard(title: "Losses", value: "\(losses)", icon: "xmark.circle.fill", color: .red)
                        TTTStatCard(title: "Draws", value: "\(draws)", icon: "equal.circle.fill", color: .gray)
                        TTTStatCard(title: "Win Rate", value: String(format: "%.1f%%", winRate), icon: "percent", color: .purple)
                        TTTStatCard(title: "Avg Accuracy", value: String(format: "%.1f%%", avgAccuracy * 100), icon: "target", color: .cyan)
                        TTTStatCard(title: "AI Depth", value: aiDepthString, icon: "brain", color: .mint)
                    }
                    .padding(.horizontal)
                    
                    // Session Info Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Session Information")
                            .font(.title3)
                            .fontWeight(.semibold)
                            .foregroundColor(AppColors.primaryText)
                            .padding(.horizontal)
                        
                        VStack(spacing: 12) {
                            InfoRowView(label: "Started", value: dateFormatter.string(from: session.startDate))
                            InfoRowView(label: "Ended", value: session.endDate.map(dateFormatter.string) ?? "In Progress")
                            if let duration = session.duration {
                                InfoRowView(label: "Duration", value: durationFormatter.string(from: duration) ?? "")
                            }
                            InfoRowView(label: "AI Depth", value: aiDepthString)
                        }
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .fill(Color.clear)
                                .glassEffect(.regular, in: .rect(cornerRadius: 24))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .stroke(AppColors.borderColor, lineWidth: 1)
                        )
                        .padding(.horizontal)
                    }
                    
                    // Individual Games Section
                    if !session.games.isEmpty {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Games (\(session.games.count))")
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundColor(AppColors.primaryText)
                                .padding(.horizontal)
                            
                            ForEach(session.games, id: \.gameId) { game in
                                GameRow(game: game)
                                    .padding(.horizontal)
                            }
                        }
                    }
                    
                    Spacer(minLength: 20)
                }
                .padding(.vertical, 20)
            }
            
            Button(action: { isPresented = false }) {
                Image(systemName: "xmark")
                    .foregroundColor(AppColors.textOpacity85)
                    .font(.title2)
                    .padding(12)
            }
            .buttonStyle(.plain)
            .padding([.top, .trailing], 12)
        }
        .frame(width: 800, height: 600)
    }
    
    private var dateFormatter: DateFormatter {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }
    
    private var durationFormatter: DateComponentsFormatter {
        let f = DateComponentsFormatter()
        f.allowedUnits = [.minute, .second]
        f.unitsStyle = .abbreviated
        return f
    }
    
    fileprivate struct InfoRowView: View {
        let label: String
        let value: String
        
        var body: some View {
            HStack {
                Text(label)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(AppColors.textOpacity85)
                    .frame(width: 140, alignment: .leading)
                Spacer()
                Text(value)
                    .font(.subheadline)
                    .foregroundColor(AppColors.primaryText)
            }
        }
    }
    
    fileprivate struct GameRow: View {
        let game: TTTGameSummary
        
        private var durationFormatter: DateComponentsFormatter {
            let f = DateComponentsFormatter()
            f.allowedUnits = [.minute, .second]
            f.unitsStyle = .abbreviated
            return f
        }
        
        var body: some View {
            HStack(spacing: 16) {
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
}

// MARK: - TTTSessionDetail Identifiable Conformance
extension TTTSessionDetail: Identifiable {
    var id: Int64 { sessionId }
}
