// humanised

import SwiftUI
import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct TicTacToeStatsView: View
{
    let selectedSetId: Int?
    @State private var analyticsData: TTTAnalyticsData?
    @State private var allSessions: [TTTSessionSummary] = []
    @State private var errorMessage: String?
    @State private var selectedSessionDetail: TTTSessionDetail? = nil
    @State private var isPrimingSession = true
    @ObservedObject private var loginPersistence = LoginPersistenceManager.shared
    
    private let tttDAO = TTTSessionDAO.shared
    
    init(selectedSetId: Int? = nil)
    {
        self.selectedSetId = selectedSetId
    }
    
    var body: some View
    {
        ScrollView
        {
            VStack(alignment: .leading, spacing: 20)
            {
                if let _error = errorMessage
                {
                    StatsEmptyStateView(
                        title: "Unable to load analytics",
                        message: _error,
                        icon: "exclamationmark.triangle",
                        actionTitle: nil,
                        action: nil
                    )
                }
                else if let _data = analyticsData
                {
                    VStack(alignment: .leading, spacing: 24)
                    {
                        StatsHeader(
                            title: "TicTacToe Analytics",
                            subtitle: "Game performance and learning insights"
                        )
                        
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 220), spacing: 16)],
                            spacing: 16
                        )
                    {
                        TTTStatCard(
                            title: "Total Sessions",
                            value: "\(_data.totalSessions)",
                            icon: "gamecontroller.fill",
                            color: .blue
                        )
                        
                        TTTStatCard(
                            title: "Total Games",
                            value: "\(_data.totalGames)",
                            icon: "checkmark.circle.fill",
                            color: .green
                        )
                        
                        TTTStatCard(
                            title: "Wins",
                            value: "\(_data.wins)",
                            icon: "crown.fill",
                            color: .yellow
                        )
                        
                        TTTStatCard(
                            title: "Losses",
                            value: "\(_data.losses)",
                            icon: "xmark.circle.fill",
                            color: .red
                        )
                        
                        TTTStatCard(
                            title: "Draws",
                            value: "\(_data.draws)",
                            icon: "equal.circle.fill",
                            color: .gray
                        )
                        
                        TTTStatCard(
                            title: "Win Rate",
                            value:
                            {
                                let _winRate: String
                                if _data.totalGames > 0
                                {
                                    let _wins = Double(_data.wins)
                                    let _total = Double(_data.totalGames)
                                    let _percentage = (_wins / _total) * 100
                                    _winRate = String(format: "%.1f%%", _percentage)
                                }
                                else
                                {
                                    _winRate = "0%"
                                }
                                return _winRate
                            }(),
                            icon: "percent",
                            color: .purple
                        )
                        
                        TTTStatCard(
                            title: "Avg Accuracy",
                            value: String(format: "%.1f%%", _data.averageAccuracy * 100),
                            icon: "target",
                            color: .cyan
                        )
                        
                        TTTStatCard(
                            title: "Avg Moves",
                            value: String(format: "%.1f", _data.averageMoves),
                            icon: "arrow.triangle.2.circlepath",
                            color: .orange
                        )
                    }
                    
                    if !allSessions.isEmpty
                    {
                            StatsSection(
                                title: "All Sessions",
                                subtitle: "Tap to open details"
                            )
                            {
                                LazyVStack(spacing: 10)
                            {
                                ForEach(allSessions, id: \.sessionId)
                                { _session in
                                    Button(action:
                                    {
                                        presentSessionDetail(sessionId: _session.sessionId)
                                    })
                                    {
                                        TTTSessionRowView(session: _session)
                                    }
                                    .buttonStyle(SessionRowButtonStyle())
                                }
                            }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                }
                else
                {
                    StatsEmptyStateView(
                        title: "Unable to load analytics",
                        message: "No analytics data available",
                        icon: "exclamationmark.triangle",
                        actionTitle: nil,
                        action: nil
                    )
                }
            }
            .padding(.vertical)
        }
        .scrollIndicators(.never)
        .task
        {
            // Retry mechanism to handle initialization timing
            isPrimingSession = true
            await retryLoadAnalytics()
            isPrimingSession = false
        }
        .onChange(of: selectedSetId)
        {
            loadAnalyticsData()
        }
        .onChange(of: loginPersistence.rememberedUsername)
        {
            // Retry loading when user session becomes available
            Task
            {
                isPrimingSession = true
                await retryLoadAnalytics()
                isPrimingSession = false
            }
        }
        .sheet(item: $selectedSessionDetail)
        { _detail in
            TTTSessionDetailView(session: _detail, isPresented: Binding(
                get:
                {
                    selectedSessionDetail != nil
                },
                set:
                { _new in
                    if !_new
                    {
                        selectedSessionDetail = nil
                    }
                }
            ))
            .frame(width: 800, height: 600)
        }
    }
    
    // ensures user session is set if there's a remembered login
    private func ensureUserSession()
    {
        if UserSession.currentUsername == nil,
           loginPersistence.hasValidRememberedLogin,
           let username = loginPersistence.rememberedUsername
        {
            UserSession.setCurrentUsername(username)
        }
    }
    
    // retries loading analytics with exponential backoff until user session is available
    private func retryLoadAnalytics() async
    {
        var attempt = 0
        let maxAttempts = 5
        let baseDelay: TimeInterval = 0.1
        
        while attempt < maxAttempts
        {
            // Ensure user session is set
            ensureUserSession()
            
            // Check if user session is now available
            if UserSession.currentUsername != nil
            {
                // User session is available, load analytics
                await MainActor.run
                {
                    loadAnalyticsData()
                }
                return
            }
            
            // Wait before retrying with exponential backoff
            attempt += 1
            let delay = baseDelay * pow(2.0, Double(attempt - 1))
            do
            {
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            }
            catch
            {
                // if sleep fails, just continue
            }
        }
        
        // After max attempts, try one more time
        await MainActor.run
        {
            ensureUserSession()
            loadAnalyticsData()
        }
    }
    
    private func loadAnalyticsData()
    {
        errorMessage = nil
        
        // Ensure user session is set before checking
        ensureUserSession()
        
        guard let _ids = getUserIdAndSetId() else
        {
            if isPrimingSession
            {
                return
            }
            errorMessage = "No user logged in"
            return
        }
        
        let _userId = _ids.userId
        let _setId = selectedSetId ?? Int(_ids.setId)
        
        DispatchQueue.global(qos: .userInitiated).async
        {
            let _data = self.tttDAO.getAnalyticsData(userId: Int(_userId), setId: _setId)
            let _sessions = self.tttDAO.getAllSessions(userId: Int(_userId), setId: _setId)
            
            DispatchQueue.main.async
            {
                self.analyticsData = _data
                self.allSessions = _sessions
                
                if _data == nil
                {
                    self.errorMessage = "No analytics data available"
                }
            }
        }
    }
    
    private func presentSessionDetail(sessionId: Int64)
    {
        DispatchQueue.global(qos: .userInitiated).async
        {
            let _detail = self.tttDAO.getSessionDetail(sessionId: sessionId)
            DispatchQueue.main.async
            {
                self.selectedSessionDetail = _detail
            }
        }
    }
    
    private func getUserIdAndSetId() -> (userId: Int64, setId: Int64)?
    {
        guard let _username = UserSession.currentUsername else
        {
            return nil
        }
        
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
            var _db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
            {
                return nil
            }
            defer
            {
                sqlite3_close(_db)
            }
            
            var _userId: Int64 = 0
            var _stmt: OpaquePointer?
            let _userSQL = "SELECT id FROM users WHERE username = ? LIMIT 1;"
            if sqlite3_prepare_v2(_db, _userSQL, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_text(_stmt, 1, _username, -1, SQLITE_TRANSIENT)
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    _userId = sqlite3_column_int64(_stmt, 0)
                }
                sqlite3_finalize(_stmt)
            }
            
            let _setId = selectedSetId ?? 1
            return (userId: _userId, setId: Int64(_setId))
        }
        catch
        {
            return nil
        }
    }
}

struct TTTSessionRowView: View
{
    let session: TTTSessionSummary
    
    private var dateFormatter: DateFormatter
    {
        let _formatter = DateFormatter()
        _formatter.dateStyle = .short
        _formatter.timeStyle = .short
        return _formatter
    }
    
    private var durationFormatter: DateComponentsFormatter
    {
        let _formatter = DateComponentsFormatter()
        _formatter.allowedUnits = [.minute, .second]
        _formatter.unitsStyle = .abbreviated
        return _formatter
    }
    
    var body: some View
    {
        HStack
        {
            VStack(alignment: .leading, spacing: 4)
            {
                Text("\(session.totalGames) games")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(AppColors.primaryText)
                
                Text(dateFormatter.string(from: session.sessionDate))
                    .font(.caption)
                    .foregroundColor(AppColors.textOpacity70)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4)
            {
                if let _depth = session.aiDepth
                {
                    Label("Depth: \(_depth)", systemImage: "brain")
                        .font(.caption)
                        .foregroundColor(AppColors.textOpacity70)
                }
                
                if let _duration = session.duration
                {
                    Text(durationFormatter.string(from: _duration) ?? "")
                        .font(.caption2)
                        .foregroundColor(AppColors.textOpacity70)
                }
            }
        }
        .padding()
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
}

fileprivate struct TTTStatCard: View
{
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View
    {
        VStack(alignment: .leading, spacing: 10)
        {
            HStack
            {
                ZStack
                {
                    Circle()
                        .fill(color.opacity(0.18))
                        .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .foregroundColor(color)
                        .font(.title3.weight(.semibold))
                }
                
                Spacer()
                
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(AppColors.textOpacity70)
            }
            
            Text(value)
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .foregroundColor(AppColors.primaryText)
                .lineLimit(1)
            
            ProgressView(value: 1.0)
                .progressViewStyle(.linear)
                .tint(color.opacity(0.75))
                .opacity(0.35)
        }
        .padding(16)
        .appleGlassBackground(cornerRadius: 18, material: .ultraThinMaterial)
    }
}

// MARK: - Session Detail View
struct TTTSessionDetailView: View
{
    let session: TTTSessionDetail
    @Binding var isPresented: Bool
    
    var body: some View
    {
        SessionDetailContainer(title: "TicTacToe Session Details", isPresented: $isPresented)
        {
            let _gamesPlayed = session.games.count
            let _wins = session.games.filter
            {
                $0.result == "win"
            }.count
            let _losses = session.games.filter
            {
                $0.result == "loss"
            }.count
            let _draws = session.games.filter
            {
                $0.result == "draw"
            }.count
            let _winRate = _gamesPlayed == 0 ? 0.0 : Double(_wins) / Double(_gamesPlayed) * 100.0
            let _avgAccuracy = session.games.isEmpty ? 0.0 : session.games.map
            {
                $0.humanAccuracy
            }.reduce(0, +) / Double(session.games.count)
            let _aiDepthString = session.aiDepth.map
            {
                String($0)
            } ?? "N/A"
            
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 2), spacing: 16)
            {
                TTTStatCard(title: "Games Played", value: "\(_gamesPlayed)", icon: "gamecontroller.fill", color: .blue)
                TTTStatCard(title: "Wins", value: "\(_wins)", icon: "crown.fill", color: .yellow)
                TTTStatCard(title: "Losses", value: "\(_losses)", icon: "xmark.circle.fill", color: .red)
                TTTStatCard(title: "Draws", value: "\(_draws)", icon: "equal.circle.fill", color: .gray)
                TTTStatCard(title: "Win Rate", value: String(format: "%.1f%%", _winRate), icon: "percent", color: .purple)
                TTTStatCard(title: "Avg Accuracy", value: String(format: "%.1f%%", _avgAccuracy * 100), icon: "target", color: .cyan)
                TTTStatCard(title: "AI Depth", value: _aiDepthString, icon: "brain", color: .mint)
            }
            .padding(.horizontal)
            
            VStack(alignment: .leading, spacing: 16)
            {
                Text("Session Information")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(AppColors.primaryText)
                    .padding(.horizontal)
                
                VStack(spacing: 12)
                {
                    InfoRowView(label: "Started", value: dateFormatter.string(from: session.startDate))
                    InfoRowView(label: "Ended", value: session.endDate.map(dateFormatter.string) ?? "In Progress")
                    if let _duration = session.duration
                    {
                        InfoRowView(label: "Duration", value: durationFormatter.string(from: _duration) ?? "")
                    }
                    InfoRowView(label: "AI Depth", value: _aiDepthString)
                }
                .padding()
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .padding(.horizontal)
            }
            
            if !session.games.isEmpty
            {
                VStack(alignment: .leading, spacing: 16)
                {
                    Text("Games (\(session.games.count))")
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(AppColors.primaryText)
                        .padding(.horizontal)
                    
                    ForEach(session.games, id: \.gameId)
                    { _game in
                        GameRow(game: _game)
                            .padding(.horizontal)
                    }
                }
            }
        }
        .frame(width: 800, height: 600)
    }
    
    private var dateFormatter: DateFormatter
    {
        let _f = DateFormatter()
        _f.dateStyle = .short
        _f.timeStyle = .short
        return _f
    }
    
    private var durationFormatter: DateComponentsFormatter
    {
        let _f = DateComponentsFormatter()
        _f.allowedUnits = [.minute, .second]
        _f.unitsStyle = .abbreviated
        return _f
    }
    
    fileprivate struct InfoRowView: View
    {
        let label: String
        let value: String
        
        var body: some View
        {
            HStack
            {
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
    
    fileprivate struct GameRow: View
    {
        let game: TTTGameSummary
        
        private var durationFormatter: DateComponentsFormatter
        {
            let _f = DateComponentsFormatter()
            _f.allowedUnits = [.minute, .second]
            _f.unitsStyle = .abbreviated
            return _f
        }
        
        var body: some View
        {
            HStack(spacing: 16)
            {
                VStack(alignment: .leading, spacing: 4)
                {
                    Text("Game \(game.gameId)")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(AppColors.primaryText)
                    Text("Result: \(game.result.capitalized)")
                        .font(.caption)
                        .foregroundColor(AppColors.textOpacity70)
                }
                
                Spacer()
                
                if let _duration = game.duration
                {
                    Text(durationFormatter.string(from: _duration) ?? "")
                        .font(.caption)
                        .foregroundColor(AppColors.textOpacity70)
                }
            }
            .padding()
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .fill(.ultraThinMaterial)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
        }
    }
}

// MARK: - TTTSessionDetail Identifiable Conformance
extension TTTSessionDetail: Identifiable
{
    var id: Int64
    {
        sessionId
    }
}
