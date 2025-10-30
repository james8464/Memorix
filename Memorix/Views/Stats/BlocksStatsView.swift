import SwiftUI
import Foundation
import SQLite3

// provide SQLITE_TRANSIENT for Swift SQLite3 bindings
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// gets the current user id and a sensible set id (0 means none found)
func getUserIdAndSetId() -> (userId: Int64, setId: Int64)?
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
            sqlite3_bind_text(_stmt, 1, (_username as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if sqlite3_step(_stmt) == SQLITE_ROW { _userId = sqlite3_column_int64(_stmt, 0) }
            sqlite3_finalize(_stmt)
        }

        guard _userId != 0 else { return nil }

        var _setId: Int64 = 0
        let _setSql = "SELECT id FROM flashcard_sets WHERE user_id = ? ORDER BY id DESC LIMIT 1;"
        if sqlite3_prepare_v2(_db, _setSql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, _userId)
            if sqlite3_step(_stmt) == SQLITE_ROW { _setId = sqlite3_column_int64(_stmt, 0) }
            sqlite3_finalize(_stmt)
        }

        // return even if there is no set yet – caller treats 0 as ‘All Sets’
        return (_userId, _setId)
    }
    catch { return nil }
}

struct BlocksStatsView: View
{
    let selectedSetId: Int?

    @State private var analyticsData: BlocksAnalyticsData?
    @State private var allSessions: [BlocksSessionSummary] = []
    @State private var errorMessage: String?
    @State private var selectedSessionDetail: BlocksSessionDetail? = nil

    private let blocksDao = BlocksSessionDAO.shared

    init(selectedSetId: Int? = nil)
    {
        self.selectedSetId = selectedSetId
    }
    
    var body: some View {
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
                        Text("Blocks Game Analytics")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                        
                        Text("Performance insights and placement patterns")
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
                            title: "Best Score",
                            value: "\(data.bestScore)",
                            icon: "star.fill",
                            color: .yellow
                        )
                        
                        StatCard(
                            title: "Average Score",
                            value: String(format: "%.1f", data.averageScore),
                            icon: "chart.bar.fill",
                            color: .green
                        )
                        
                        StatCard(
                            title: "Blocks Placed",
                            value: "\(data.totalBlocksPlaced)",
                            icon: "square.grid.3x3.fill",
                            color: .purple
                        )
                        
                        StatCard(
                            title: "Lines Cleared",
                            value: "\(data.totalLinesCleared)",
                            icon: "minus.rectangle.fill",
                            color: .orange
                        )
                        
                        StatCard(
                            title: "Hints Used",
                            value: "\(data.totalHintsUsed)",
                            icon: "lightbulb.fill",
                            color: .cyan
                        )
                    }
                    .padding(.horizontal)
                    
                    // Heat Map Section
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Text("Placement Heat Map")
                                .font(.title2)
                                .fontWeight(.semibold)
                            
                            Spacer()
                            
                            Text("Cumulative across all sessions")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal)
                        
                        HeatMapView(heatMapData: data.heatMapData)
                            .padding(.horizontal)
                        
                        // Heat Map Legend
                        HStack {
                            Text("Low")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Rectangle()
                                .fill(
                                    LinearGradient(
                                        colors: [.blue.opacity(0.3), .yellow.opacity(0.6), .red.opacity(0.8)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(height: 20)
                                .cornerRadius(10)
                            
                            Text("High")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal)
                    }
                    
                    // Question Performance
                    if data.totalQuestionsAsked > 0
                    {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Question Performance")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .padding(.horizontal)
                            
                            HStack(spacing: 20) {
                                VStack(alignment: .leading) {
                                    Text("Accuracy")
                                        .font(.headline)
                                    Text("\(Int((Double(data.totalQuestionsCorrect) / Double(data.totalQuestionsAsked)) * 100))%")
                                        .font(.title)
                                        .fontWeight(.bold)
                                        .foregroundColor(.green)
                                }
                                
                                Spacer()
                                
                                VStack(alignment: .trailing) {
                                    Text("Questions")
                                        .font(.headline)
                                    Text("\(data.totalQuestionsCorrect)/\(data.totalQuestionsAsked)")
                                        .font(.title2)
                                        .fontWeight(.semibold)
                                }
                            }
                            .padding()
                            .background(Color(NSColor.controlBackgroundColor))
                            .cornerRadius(12)
                            .padding(.horizontal)
                        }
                    }
                    
                    // Score Progression Chart
                    if data.scoreProgression.count > 1
                    {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Score Progression")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .padding(.horizontal)
                            
                            ScoreProgressionChart(scores: data.scoreProgression)
                                .padding(.horizontal)
                        }
                    }
                    
                    // All Sessions
                    if !allSessions.isEmpty
                    {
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
                                        SessionRowView(session: session)
                                    }
                                    .buttonStyle(SessionRowButtonStyle())
                                    .contentShape(Rectangle())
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
        .scrollIndicators(.never)
        .onAppear
        {
            loadAnalytics()
        }
        .onChange(of: selectedSetId)
        {
            loadAnalytics()
        }
        .sheet(item: $selectedSessionDetail) { detail in
            BlocksSessionDetailView(sessionDetail: detail, isPresented: Binding(
                get: { selectedSessionDetail != nil },
                set: { if !$0 { selectedSessionDetail = nil } }
            ))
            .frame(width: 800, height: 600)
        }
    }
    
    // loads blocks analytics and recent sessions for a user and set scope
    private func loadAnalytics()
    {
        errorMessage = nil   // quick reset, we’ll replace with a fresh one

        guard let _ids = getUserIdAndSetId() else {
            errorMessage = "No user logged in"
            return
        }

        let _userId = _ids.userId
        let _setScope = selectedSetId ?? 0   // nil means ‘All Sets’

        DispatchQueue.global(qos: .userInitiated).async
        {
            let _data = blocksDao.getAnalyticsData(userId: Int(_userId), setId: _setScope)
            let _sessions = blocksDao.getAllSessions(userId: Int(_userId), setId: _setScope)

            DispatchQueue.main.async
            {
                analyticsData = _data
                allSessions = _sessions

                // if there’s no content, surface a friendly empty state
                if let _d = _data, _d.totalSessions == 0 {
                    analyticsData = nil
                    allSessions = []
                    errorMessage = "No analytics data available"
                } else if _data == nil {
                    errorMessage = "No analytics data available"
                }
            }
        }
    }
    
    // fetches a specific blocks session and opens the detail sheet
    private func presentSessionDetail(sessionId: Int64)
    {
        DispatchQueue.global(qos: .userInitiated).async
        {
            let _detail = blocksDao.getSessionDetail(sessionId: sessionId)
            DispatchQueue.main.async
            {
                selectedSessionDetail = _detail
            }
        }
    }
}

// MARK: - Supporting Views

// simple press feedback for list rows
struct SessionRowButtonStyle: ButtonStyle
{
    func makeBody(configuration: Configuration) -> some View
    {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(AppColors.selectionBackground)
                    .opacity(configuration.isPressed ? 0.08 : 0.0)
            )
    }
}

// small stat card used across the blocks dashboard
struct StatCard: View
{
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View
    {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(color)
                    .font(.title2)
                
                Spacer()
            }
            
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(AppColors.primaryText)
            
            Text(title)
                .font(.caption)
                .foregroundColor(AppColors.textOpacity70)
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

// renders a simple 10x10 heat map for placement density
struct HeatMapView: View
{
    let heatMapData: [[Int]]

    private let gridSize = 10
    private let cellSize: CGFloat = 25
    private let spacing: CGFloat = 2

    private var maxValue: Int
    {
        heatMapData.flatMap { $0 }.max() ?? 1
    }

    var body: some View
    {
        VStack(spacing: spacing) { // Changed spacing here to use spacing property
            // Column numbers
            HStack(spacing: spacing) {
                Spacer()
                    .frame(width: 20) // Space for row numbers
                
                ForEach(0..<gridSize, id: \.self) { col in
                    Text("\(col)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .frame(width: cellSize, height: 20)
                }
            }
            
            // Grid with row numbers
            ForEach(0..<gridSize, id: \.self) { row in
                HStack(spacing: spacing) {
                    // Row number
                    Text("\(row)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .frame(width: 20, height: cellSize)
                    
                    // Heat map cells
                    ForEach(0..<gridSize, id: \.self) { col in
                        let _value = heatMapData[row][col]
                        let _intensity = maxValue > 0
                            ? Double(_value) / Double(maxValue)
                            : 0.0
                        
                        Rectangle()
                            .fill(heatMapColor(intensity: _intensity))
                            .frame(width: cellSize, height: cellSize)
                            .cornerRadius(2)
                            .overlay(
                                Text(_value > 0 ? "\(_value)" : "")
                                    .font(.caption2)
                                    .foregroundColor(.white)
                                    .fontWeight(.medium)
                            )
                    }
                }
            }
        }
        .padding()
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(12)
    }
    
    private func heatMapColor(intensity: Double) -> Color
    {
        if intensity == 0.0
        {
            return Color(NSColor.controlColor)
        }

        if intensity < 0.3
        {
            return Color.blue.opacity(0.3)
        }

        if intensity < 0.6
        {
            return Color.yellow.opacity(0.6)
        }

        return Color.red.opacity(0.8)
    }
}

// draws a simple line chart for score progression over time
struct ScoreProgressionChart: View
{
    let scores: [Int]

    private var maxScore: Int
    {
        scores.max() ?? 1
    }

    private var minScore: Int
    {
        scores.min() ?? 0
    }

    var body: some View
    {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Last \(scores.count) sessions")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Text("Range: \(minScore) - \(maxScore)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            GeometryReader { _geo in
                Path { _path in
                    guard scores.count > 1 else { return }

                    let _width = _geo.size.width
                    let _height = _geo.size.height
                    let _stepX = _width / CGFloat(scores.count - 1)

                    let _points = scores.enumerated().map { _idx, _score in
                        let _x = CGFloat(_idx) * _stepX
                        let _y = _height - (CGFloat(_score - minScore) / CGFloat(maxScore - minScore)) * _height
                        return CGPoint(x: _x, y: _y)
                    }

                    _path.move(to: _points[0])
                    for _pt in _points.dropFirst() { _path.addLine(to: _pt) }
                }
                .stroke(Color.blue, lineWidth: 2)

                // quick dots for legibility
                ForEach(scores.indices, id: \.self) { _i in
                    let _s = scores[_i]
                    let _x = CGFloat(_i) / CGFloat(scores.count - 1) * _geo.size.width
                    let _y = _geo.size.height - (CGFloat(_s - minScore) / CGFloat(maxScore - minScore)) * _geo.size.height

                    Circle()
                        .fill(Color.blue)
                        .frame(width: 6, height: 6)
                        .position(x: _x, y: _y)
                }
            }
            .frame(height: 120)
        }
        .padding()
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(12)
    }
}

// shows a compact summary row for a blocks session
struct SessionRowView: View
{
    let session: BlocksSessionSummary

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

    var body: some View
    {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Score: \(session.score)")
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
                    Label("\(session.blocksPlaced)", systemImage: "square.grid.3x3")
                        .font(.caption)
                        .foregroundColor(AppColors.textOpacity70)
                    
                    Label("\(session.linesCleared)", systemImage: "minus.rectangle")
                        .font(.caption)
                        .foregroundColor(AppColors.textOpacity70)
                    
                    if session.hintsUsed > 0 {
                        Label("\(session.hintsUsed)", systemImage: "lightbulb")
                            .font(.caption)
                            .foregroundColor(AppColors.textOpacity70)
                    }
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

// MARK: - Session Detail Views

// shows a fuller breakdown of a blocks session with contextual metrics
struct BlocksSessionDetailView: View
{
    let sessionDetail: BlocksSessionDetail
    @Binding var isPresented: Bool

    private var dateFormatter: DateFormatter
    {
        let _f = DateFormatter()
        _f.dateStyle = .medium
        _f.timeStyle = .short
        return _f
    }

    private var durationFormatter: DateComponentsFormatter
    {
        let _f = DateComponentsFormatter()
        _f.allowedUnits = [.hour, .minute, .second]
        _f.unitsStyle = .abbreviated
        return _f
    }

    var body: some View
    {
        SessionDetailContainer(title: "Blocks Session Details", isPresented: $isPresented) {
            HStack {
                Text("Session ID: \(sessionDetail.sessionId)")
                    .font(.subheadline)
                    .foregroundColor(AppColors.textOpacity70)
            }
            .padding(.horizontal)
            .padding(.top, 8)
            
            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ], spacing: 12) {
                StatCard(
                    title: "Score",
                    value: "\(sessionDetail.score)",
                    icon: "star.fill",
                    color: .yellow
                )
                
                StatCard(
                    title: "Blocks Placed",
                    value: "\(sessionDetail.blocksPlaced)",
                    icon: "square.grid.3x3.fill",
                    color: .purple
                )
                
                StatCard(
                    title: "Lines Cleared",
                    value: "\(sessionDetail.linesCleared)",
                    icon: "minus.rectangle.fill",
                    color: .orange
                )
                
                StatCard(
                    title: "Hints Used",
                    value: "\(sessionDetail.hintsUsed)",
                    icon: "lightbulb.fill",
                    color: .cyan
                )
                
                StatCard(
                    title: "Accuracy",
                    value: String(format: "%.1f%%", sessionDetail.accuracy * 100),
                    icon: "target",
                    color: .purple
                )
                
                StatCard(
                    title: "Hints Efficiency",
                    value: String(format: "%.2f", sessionDetail.hintsEfficiency),
                    icon: "chart.bar.fill",
                    color: .cyan
                )
            }
            .padding(.horizontal)
            
            VStack(alignment: .leading, spacing: 12) {
                Text("Session Information")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(AppColors.primaryText)
                    .padding(.horizontal)
                
                VStack(alignment: .leading, spacing: 12) {
                    InfoRowView(label: "Started", value: dateFormatter.string(from: sessionDetail.startDate))
                    
                    if let endDate = sessionDetail.endDate {
                        InfoRowView(label: "Ended", value: dateFormatter.string(from: endDate))
                    }
                    
                    if let duration = sessionDetail.duration {
                        InfoRowView(label: "Duration", value: durationFormatter.string(from: duration) ?? "")
                    }
                    
                    InfoRowView(label: "Questions", value: "\(sessionDetail.questionsCorrect)/\(sessionDetail.questionsTotal)")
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
            
            if let placementDataJSON = sessionDetail.placementData, !placementDataJSON.isEmpty {
                if let tracker = PlacementTracker.fromJSON(placementDataJSON) {
                    let heatMapData = tracker.getHeatMapData()
                    let maxValue = heatMapData.flatMap { $0 }.max() ?? 1
                    
                    if maxValue > 0 {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Placement Heat Map")
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundColor(AppColors.primaryText)
                                .padding(.horizontal)
                            
                            HeatMapView(heatMapData: heatMapData)
                                .padding(.horizontal)
                            
                            HStack(spacing: 8) {
                                Text("Low")
                                    .font(.caption)
                                    .foregroundColor(AppColors.textOpacity70)
                                
                                Rectangle()
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                Color.blue.opacity(0.3),
                                                Color.yellow.opacity(0.6),
                                                Color.red.opacity(0.8)
                                            ],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(height: 16)
                                    .cornerRadius(8)
                                
                                Text("High")
                                    .font(.caption)
                                    .foregroundColor(AppColors.textOpacity70)
                            }
                            .padding(.horizontal)
                            .padding(.bottom, 8)
                        }
                        .padding(.vertical, 8)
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
                }
            }
        }
        .frame(maxWidth: .infinity)
        .background(AppColors.background)
    }
    
    private struct InfoRowView: View {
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
}

// MARK: - BlocksSessionDetail Identifiable Conformance
extension BlocksSessionDetail: Identifiable {
    var id: Int64 { sessionId }
}

#Preview {
    BlocksStatsView()
}

