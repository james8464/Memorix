import SwiftUI
import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct MemoryLadderStatsView: View
{
    let selectedSetId: Int?

    @State private var analyticsData: MLAnalyticsData?
    @State private var allSessions: [MLSessionSummary] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var showSessionDetail = false
    @State private var selectedSessionDetail: MLSessionDetail?

    private let mlDao = LadderSessionDao.shared

    var body: some View
    {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let error = errorMessage {
                    StatsEmptyStateView(
                        title: "Unable to load analytics",
                        message: error,
                        icon: "exclamationmark.triangle",
                        actionTitle: nil,
                        action: nil
                    )
                } else if let data = analyticsData {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Memory Ladder Analytics")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                        
                        Text("Progress tracking and performance metrics")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal)
                    
                    // Statistics Cards
                    LazyVGrid(
                        columns: [
                            GridItem(.flexible()),
                            GridItem(.flexible())
                        ],
                        spacing: 16
                    )
                    {
                        StatCard(
                            title: "Total Sessions",
                            value: "\(data.totalSessions)",
                            icon: "rectangle.stack",
                            color: .blue
                        )
                        
                        StatCard(
                            title: "Total Rounds",
                            value: "\(data.totalRounds)",
                            icon: "arrow.counterclockwise",
                            color: .green
                        )
                        
                        StatCard(
                            title: "Highest Level",
                            value: "\(data.highestLevelReached)",
                            icon: "arrow.up.circle.fill",
                            color: .yellow
                        )
                        
                        StatCard(
                            title: "Average Level",
                            value: String(format: "%.1f", data.averageLevel),
                            icon: "chart.bar.fill",
                            color: .purple
                        )
                        
                        StatCard(
                            title: "Total Score",
                            value: String(format: "%.0f", data.totalScore),
                            icon: "star.fill",
                            color: .orange
                        )
                        
                        StatCard(
                            title: "Average Score",
                            value: String(format: "%.1f", data.averageScore),
                            icon: "chart.line.uptrend.xyaxis",
                            color: .cyan
                        )
                    }
                    .padding(.horizontal)
                    
                    // Level Progression
                    VStack(alignment: .leading, spacing: 12)
                    {
                        Text("Level Achievement")
                            .font(.title2)
                            .fontWeight(.semibold)
                        .padding(.horizontal)
                        
                        HStack
                        {
                            VStack(alignment: .leading)
                            {
                                Text("Highest Level")
                                    .font(.headline)
                                Text("Level \(data.highestLevelReached)")
                                    .font(.title)
                                    .fontWeight(.bold)
                                    .foregroundColor(.yellow)
                            }
                            
                            Spacer()
                            
                            VStack(alignment: .trailing)
                            {
                                Text("Average Level")
                                    .font(.headline)
                                Text(String(format: "%.1f", data.averageLevel))
                                    .font(.title2)
                                    .fontWeight(.semibold)
                            }
                        }
                        .padding()
                        .background(Color(NSColor.controlBackgroundColor))
                        .cornerRadius(12)
                        .padding(.horizontal)
                    }
                    
                    // All Sessions
                    if !allSessions.isEmpty
                    {
                        VStack(alignment: .leading, spacing: 12)
                        {
                            Text("All Sessions")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .padding(.horizontal)
                            
                            LazyVStack(spacing: 8)
                            {
                                ForEach(allSessions, id: \.sessionId) { session in
                                    Button(action:
                                    {
                                        presentSessionDetail(sessionId: session.sessionId)
                                    })
                                    {
                                        MLSessionRowView(session: session)
                                    }
                                    .buttonStyle(SessionRowButtonStyle())
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                } else {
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
        .scrollIndicators(.hidden)
        .onAppear
        {
            loadAnalyticsData()
        }
        .onChange(of: selectedSetId)
        {
            loadAnalyticsData()
        }
        .sheet(isPresented: $showSessionDetail)
        {
            if let _detail = selectedSessionDetail
            {
                MLSessionDetailView(
                    session: _detail,
                    isPresented: $showSessionDetail
                )
                .frame(width: 800, height: 600)
            }
        }
    }
    
    // loads memory ladder analytics and session summaries for the current user
    private func loadAnalyticsData()
    {
        isLoading = true
        errorMessage = nil
        
        guard let _ids = getUserIdAndSetId() else
        {
            errorMessage = "No user logged in"
            isLoading = false
            return
        }
        
        let _userId = _ids.userId
        let _setScope = selectedSetId ?? 0   // nil means 'All Sets'
        
        DispatchQueue.global(qos: .userInitiated).async
        {
            let _data = mlDao.getAnalyticsData(
                userId: Int(_userId),
                setId: _setScope
            )

            let _sessions = mlDao.getAllSessions(
                userId: Int(_userId),
                setId: _setScope
            )
            
            DispatchQueue.main.async
            {
                analyticsData = _data
                allSessions = _sessions
                isLoading = false
                
                // if there's no content, surface a friendly empty state
                if let _d = _data, _d.totalSessions == 0
                {
                    analyticsData = nil
                    allSessions = []
                    errorMessage = "No analytics data available"
                }
                else if _data == nil
                {
                    errorMessage = "No analytics data available"
                }
            }
        }
    }
    
    // resolves current user id and a set id to scope ladder analytics
    private func getUserIdAndSetId() -> (userId: Int64, setId: Int64)?
    {
        guard let _username = UserSession.currentUsername else { return nil }
        
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()

            var _db: OpaquePointer?
            guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else { return nil }
            defer { sqlite3_close(_db) }
            
            var _userId: Int64 = 0
            var _stmt: OpaquePointer?

            let _userSql = "SELECT id FROM users WHERE username = ? LIMIT 1;"
            if sqlite3_prepare_v2(_db, _userSql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_text(_stmt, 1, _username, -1, SQLITE_TRANSIENT)
                if sqlite3_step(_stmt) == SQLITE_ROW { _userId = sqlite3_column_int64(_stmt, 0) }
                sqlite3_finalize(_stmt)
            }
            
            guard _userId != 0 else { return nil }
            
            // return even if there is no set yet – caller treats 0 as 'All Sets'
            let _setId = selectedSetId ?? 0
            return (userId: _userId, setId: Int64(_setId))
        }
        catch { return nil }
    }
    
    // fetches a ladder session and opens the detail sheet
    private func presentSessionDetail(sessionId: Int64)
    {
        DispatchQueue.global(qos: .userInitiated).async
        {
            let _detail = mlDao.getSessionDetail(sessionId: sessionId)

            DispatchQueue.main.async
            {
                selectedSessionDetail = _detail
                showSessionDetail = true
            }
        }
    }
}

struct MLSessionRowView: View {
    let session: MLSessionSummary
    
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
                Text("Level \(session.highestLevel)")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(AppColors.primaryText)
                
                Text(dateFormatter.string(from: session.sessionDate))
                    .font(.caption)
                    .foregroundColor(AppColors.textOpacity70)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 12) {
                    Label("\(session.totalRounds)", systemImage: "arrow.counterclockwise")
                        .font(.caption)
                        .foregroundColor(AppColors.textOpacity70)
                    
                    Label(String(format: "%.0f", session.totalScore), systemImage: "star")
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
struct MLSessionDetailView: View {
    let session: MLSessionDetail
    @Binding var isPresented: Bool
    
    var body: some View {
        SessionDetailContainer(title: "Memory Ladder Session Details", isPresented: $isPresented) {
            HStack {
                Text("Session ID: \(session.sessionId)")
                    .font(.subheadline)
                    .foregroundColor(AppColors.textOpacity70)
            }
            .padding(.horizontal)
            .padding(.top, 8)
            
            VStack(alignment: .leading, spacing: 12) {
                Text("Performance")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(AppColors.primaryText)
                    .padding(.horizontal)
                
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
                    MetricCard(title: "Highest Level", value: "\(session.highestLevel)", color: .purple)
                    MetricCard(title: "Total Rounds", value: "\(session.totalRounds)", color: .blue)
                    MetricCard(title: "Total Score", value: String(format: "%.1f", session.totalScore), color: .green)
                    MetricCard(title: "Average Score", value: String(format: "%.1f", session.totalScore / Double(session.totalRounds)), color: .orange)
                }
                .padding(.horizontal)
            }
            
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
                    InfoRow(label: "Total Score", value: String(format: "%.1f", session.totalScore))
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
            
            if !session.rounds.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Rounds (\(session.rounds.count))")
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(AppColors.primaryText)
                        .padding(.horizontal)
                    
                    ForEach(session.rounds, id: \.roundId) { round in
                        RoundRowView(round: round)
                            .padding(.horizontal)
                    }
                }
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

fileprivate struct RoundRowView: View {
    let round: MLRoundSummary
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Round \(round.roundId)")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(AppColors.primaryText)
                
                Text("Level: \(round.level) • Accuracy: \(String(format: "%.1f%%", round.accuracy * 100))")
                    .font(.caption)
                    .foregroundColor(round.accuracy >= 0.8 ? AppColors.successColor : round.accuracy >= 0.6 ? AppColors.warningColor : AppColors.errorColor)
            }
            
            Spacer()
            
            if let duration = round.duration {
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
