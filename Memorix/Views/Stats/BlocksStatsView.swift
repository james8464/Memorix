// humanised

import SwiftUI
import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

func getUserIdAndSetId() -> (userId: Int64, setId: Int64)?
{
    guard let _username = UserSession.currentUsername else
    {
        return nil
    }

    do
    {
        _ = try DatabaseManager.ensureDatabaseExists()

        var _db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            return nil
        }
        defer
        {
            sqlite3_close(_db)
        }

        var _userId: Int64 = 0
        var _stmt: OpaquePointer?

        let _userSql = "SELECT id FROM users WHERE username = ? LIMIT 1;"
        if sqlite3_prepare_v2(_db, _userSql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_stmt, 1, (_username as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _userId = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }

        if _userId == 0
        {
            return nil
        }

        var _setId: Int64 = 0
        let _setSql = "SELECT id FROM flashcard_sets WHERE user_id = ? ORDER BY id DESC LIMIT 1;"
        if sqlite3_prepare_v2(_db, _setSql, -1, &_stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(_stmt, 1, _userId)
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _setId = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
        }

        return (_userId, _setId)
    }
    catch
    {
        return nil
    }
}

struct BlocksStatsView: View
{
    let selectedSetId: Int?

    @State private var analyticsData: BlocksAnalyticsData?
    @State private var allSessions: [BlocksSessionSummary] = []
    @State private var errorMessage: String?
    @State private var selectedSessionDetail: BlocksSessionDetail? = nil
    @State private var isPrimingSession = true
    @ObservedObject private var loginPersistence = LoginPersistenceManager.shared

    private let blocksDao = BlocksSessionDAO.shared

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
                // Show loading state during initial priming
                if isPrimingSession && analyticsData == nil && errorMessage == nil
                {
                    VStack(spacing: 16)
                    {
                        ProgressView()
                            .scaleEffect(1.2)
                        Text("Loading analytics...")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding()
                }
                else if let _error = errorMessage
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
                            title: "Blocks Game Analytics",
                            subtitle: "Performance insights and placement patterns"
                        )
                    
                    // statistics cards
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 220), spacing: 16)],
                            spacing: 16
                        )
                    {
                        StatCard(
                            title: "Total Sessions",
                            value: "\(_data.totalSessions)",
                            icon: "gamecontroller.fill",
                            color: .blue
                        )
                        
                        StatCard(
                            title: "Best Score",
                            value: "\(_data.bestScore)",
                            icon: "star.fill",
                            color: .yellow
                        )
                        
                        StatCard(
                            title: "Average Score",
                            value: String(format: "%.1f", _data.averageScore),
                            icon: "chart.bar.fill",
                            color: .green
                        )
                        
                        StatCard(
                            title: "Blocks Placed",
                            value: "\(_data.totalBlocksPlaced)",
                            icon: "square.grid.3x3.fill",
                            color: .purple
                        )
                        
                        StatCard(
                            title: "Lines Cleared",
                            value: "\(_data.totalLinesCleared)",
                            icon: "minus.rectangle.fill",
                            color: .orange
                        )
                        
                        StatCard(
                            title: "Hints Used",
                            value: "\(_data.totalHintsUsed)",
                            icon: "lightbulb.fill",
                            color: .cyan
                        )
                    }
                        
                        StatsSection(
                            title: "Placement Heat Map",
                            subtitle: "Cumulative across all sessions"
                        )
                        {
                            VStack(alignment: .leading, spacing: 12)
                    {
                        HeatMapView(heatMapData: _data.heatMapData)
                        
                        // heat map legend - Apple-style gradient
                        HeatMapLegendView()
                            }
                    }
                    
                    // question performance
                    if _data.totalQuestionsAsked > 0
                    {
                            StatsSection(
                                title: "Question Performance",
                                subtitle: "Accuracy across prompts"
                            )
                        {
                            HStack(spacing: 20)
                            {
                                    VStack(alignment: .leading, spacing: 4)
                                {
                                    Text("Accuracy")
                                        .font(.headline)
                                            .foregroundColor(AppColors.textOpacity70)
                                    Text("\(Int((Double(_data.totalQuestionsCorrect) / Double(_data.totalQuestionsAsked)) * 100))%")
                                            .font(.system(size: 34, weight: .bold))
                                        .foregroundColor(.green)
                                }
                                
                                    Spacer(minLength: 12)
                                
                                    VStack(alignment: .trailing, spacing: 4)
                                {
                                    Text("Questions")
                                        .font(.headline)
                                            .foregroundColor(AppColors.textOpacity70)
                                    Text("\(_data.totalQuestionsCorrect)/\(_data.totalQuestionsAsked)")
                                            .font(.title3.weight(.semibold))
                                            .foregroundColor(AppColors.primaryText)
                                }
                            }
                        }
                    }
                    
                    // score progression chart
                    if _data.scoreProgression.count > 1
                    {
                            StatsSection(
                                title: "Score Progression",
                                subtitle: "Trend over recent sessions"
                            )
                        {
                            ScoreProgressionChart(scores: _data.scoreProgression)
                        }
                    }
                    
                    // all sessions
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
                                        SessionRowView(session: _session)
                                    }
                                    .buttonStyle(SessionRowButtonStyle())
                                    .contentShape(Rectangle())
                                }
                            }
                        }
                    }
                }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                }
                else if !isPrimingSession
                {
                    // Only show error if we're not still priming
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
            // Note: isPrimingSession starts as true, so we don't need to set it here
            // It will be set to false after analytics load completes
            await retryLoadAnalytics()
            // isPrimingSession will be set to false in loadAnalytics after data is loaded
        }
        .onChange(of: selectedSetId)
        {
            loadAnalytics()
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
            BlocksSessionDetailView(sessionDetail: _detail, isPresented: Binding(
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
                    loadAnalytics()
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
            loadAnalytics()
        }
    }
    
    // loads blocks analytics and recent sessions for a user and set scope
    private func loadAnalytics()
    {
        errorMessage = nil   // quick reset, we'll replace with a fresh one

        // Ensure user session is set before checking
        ensureUserSession()

        guard let _ids = getUserIdAndSetId() else
        {
            // During initial priming, suppress the transient error
            if isPrimingSession
            {
                // Keep isPrimingSession true so loading state continues to show
                return
            }
            errorMessage = "No user logged in"
            isPrimingSession = false  // Stop showing loading state
            return
        }

        let _userId = _ids.userId
        let _setScope = selectedSetId ?? 0   // nil means 'All Sets'

        DispatchQueue.global(qos: .userInitiated).async
        {
            let _data = blocksDao.getAnalyticsData(userId: Int(_userId), setId: _setScope)
            let _sessions = blocksDao.getAllSessions(userId: Int(_userId), setId: _setScope)

            DispatchQueue.main.async
            {
                analyticsData = _data
                allSessions = _sessions

                // Clear priming flag now that we have a result
                isPrimingSession = false

                // if there's no content, surface a friendly empty state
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
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .fill(AppColors.selectionBackground)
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
            
            // Custom progress bar to avoid ProgressView constraint issues
            GeometryReader { geometry in
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .fill(color.opacity(0.75 * 0.35))
                    .frame(width: geometry.size.width, height: 4)
            }
            .frame(height: 4)
        }
        .padding(16)
        .appleGlassBackground(cornerRadius: 18, material: .ultraThinMaterial)
    }
}

// renders a simple 10x10 heat map for placement density
struct HeatMapView: View
{
    let heatMapData: [[Int]]

    private let gridSize = 10
    private let cellSize: CGFloat = 28
    private let spacing: CGFloat = 4

    private var maxValue: Int
    {
        heatMapData.flatMap
        {
            $0
        }.max() ?? 1
    }
    
    @Environment(\.colorScheme) private var colorScheme
    
    private var heatMapLegendColors: [Color]
    {
        Self.legendColors(for: colorScheme)
    }
    
    static func legendColors(for colorScheme: ColorScheme) -> [Color]
    {
        let isLight = colorScheme == .light
        return [
            // Blue (low)
            isLight 
                ? Color(red: 0.0, green: 0.48, blue: 1.0).opacity(0.15)
                : Color(red: 0.0, green: 0.48, blue: 1.0).opacity(0.25),
            // Cyan-blue
            isLight
                ? Color(red: 0.0, green: 0.65, blue: 0.9).opacity(0.25)
                : Color(red: 0.0, green: 0.65, blue: 0.9).opacity(0.35),
            // Green-cyan
            isLight
                ? Color(red: 0.0, green: 0.78, blue: 0.33).opacity(0.3)
                : Color(red: 0.0, green: 0.78, blue: 0.33).opacity(0.4),
            // Yellow-green
            isLight
                ? Color(red: 1.0, green: 0.8, blue: 0.0).opacity(0.4)
                : Color(red: 1.0, green: 0.8, blue: 0.0).opacity(0.5),
            // Orange
            isLight
                ? Color(red: 1.0, green: 0.58, blue: 0.0).opacity(0.5)
                : Color(red: 1.0, green: 0.58, blue: 0.0).opacity(0.6),
            // Red-orange (high)
            isLight
                ? Color(red: 1.0, green: 0.27, blue: 0.23).opacity(0.6)
                : Color(red: 1.0, green: 0.27, blue: 0.23).opacity(0.7)
        ]
    }

    var body: some View
    {
        VStack(spacing: spacing)
        {
            // column numbers
            HStack(spacing: spacing)
            {
                Spacer()
                    .frame(width: 24) // space for row numbers
                
                ForEach(0..<gridSize, id: \.self)
                { _col in
                    Text("\(_col)")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(AppColors.tertiaryText)
                        .frame(width: cellSize, height: cellSize)
                }
            }
            
            // grid with row numbers
            ForEach(0..<gridSize, id: \.self)
            { _row in
                HStack(spacing: spacing)
                {
                    // row number
                    Text("\(_row)")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(AppColors.tertiaryText)
                        .frame(width: 24, height: cellSize)
                    
                    // heat map cells
                    ForEach(0..<gridSize, id: \.self)
                    { _col in
                        let _value = heatMapData[_row][_col]
                        let _intensity = maxValue > 0
                            ? Double(_value) / Double(maxValue)
                            : 0.0
                        
                        ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)                            .fill(heatMapColor(intensity: _intensity))
                            .frame(width: cellSize, height: cellSize)
                            .overlay(
                                Group
                                {
                                    if _value > 0
                                    {
                                        Text("\(_value)")
                                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                                            .foregroundStyle(textColorForIntensity(_intensity))
                                    }
                                }
                            )
                    }
                }
            }
        }
        .padding(20)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColors.borderColor.opacity(0.5), lineWidth: 0.5)
        )
    }
    
    private func heatMapColor(intensity: Double) -> Color
    {
        if intensity == 0.0
        {
            // Empty cells use a subtle background that adapts to appearance
            return AppColors.cardBackground
        }
        
        // Apple-style gradient: subtle blue → cyan → green → yellow → orange → red
        // Using system colors that adapt to light/dark mode
        let isLight = colorScheme == .light
        
        if intensity < 0.15
        {
            // Very low: subtle blue
            return isLight 
                ? Color(red: 0.0, green: 0.48, blue: 1.0).opacity(0.15)
                : Color(red: 0.0, green: 0.48, blue: 1.0).opacity(0.25)
        }
        else if intensity < 0.3
        {
            // Low: cyan-blue
            return isLight
                ? Color(red: 0.0, green: 0.65, blue: 0.9).opacity(0.25)
                : Color(red: 0.0, green: 0.65, blue: 0.9).opacity(0.35)
        }
        else if intensity < 0.5
        {
            // Medium-low: green-cyan
            return isLight
                ? Color(red: 0.0, green: 0.78, blue: 0.33).opacity(0.3)
                : Color(red: 0.0, green: 0.78, blue: 0.33).opacity(0.4)
        }
        else if intensity < 0.7
        {
            // Medium: yellow-green
            return isLight
                ? Color(red: 1.0, green: 0.8, blue: 0.0).opacity(0.4)
                : Color(red: 1.0, green: 0.8, blue: 0.0).opacity(0.5)
        }
        else if intensity < 0.85
        {
            // Medium-high: orange
            return isLight
                ? Color(red: 1.0, green: 0.58, blue: 0.0).opacity(0.5)
                : Color(red: 1.0, green: 0.58, blue: 0.0).opacity(0.6)
        }
        else
        {
            // High: red-orange
            return isLight
                ? Color(red: 1.0, green: 0.27, blue: 0.23).opacity(0.6)
                : Color(red: 1.0, green: 0.27, blue: 0.23).opacity(0.7)
        }
    }
    
    private func textColorForIntensity(_ intensity: Double) -> Color
    {
        // For high-intensity (bright) cells, use contrasting text color
        // In dark mode: use light text, in light mode: use dark text
        if intensity > 0.5
        {
            // High intensity cells need high contrast text
            // Use system label which adapts, but ensure it contrasts with bright colors
            if colorScheme == .dark
            {
                // In dark mode, bright cells need light text
                return Color(NSColor.labelColor)
            }
            else
            {
                // In light mode, bright cells may need dark text for contrast
                // But since cells are semi-transparent, use label color
                return Color(NSColor.labelColor)
            }
        }
        else
        {
            // Low intensity cells use primary text
            return AppColors.primaryText
        }
    }
}

// Apple-style legend for heat map
struct HeatMapLegendView: View
{
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View
    {
        HStack(spacing: 12)
        {
            Text("Less")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(AppColors.tertiaryText)
            
            GeometryReader
            { geometry in
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                    .fill(
                        LinearGradient(
                            colors: HeatMapView.legendColors(for: colorScheme),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 12)
            }
            .frame(height: 12)
            
            Text("More")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(AppColors.tertiaryText)
        }
        .padding(.horizontal, 4)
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
        VStack(alignment: .leading, spacing: 12)
        {
            HStack
            {
                Text("Last \(scores.count) sessions")
                    .font(.caption)
                    .foregroundColor(AppColors.textOpacity70)
                
                Spacer()
                
                Text("Range: \(minScore) - \(maxScore)")
                    .font(.caption)
                    .foregroundColor(AppColors.textOpacity70)
            }
            
            GeometryReader
            { _geo in
                ZStack
                {
                    // subtle grid lines
                    Path
                    { _path in
                        let _height = _geo.size.height
                        for _i in 0...4
                        {
                            let _y = _height * CGFloat(_i) / 4.0
                            _path.move(to: CGPoint(x: 0, y: _y))
                            _path.addLine(to: CGPoint(x: _geo.size.width, y: _y))
                        }
                    }
                    .stroke(AppColors.borderColor.opacity(0.2), lineWidth: 0.5)
                    
                    // main line
                Path
                { _path in
                    guard scores.count > 1 else
                    {
                        return
                    }

                    let _width = _geo.size.width
                    let _height = _geo.size.height
                    let _stepX = _width / CGFloat(scores.count - 1)

                    let _points = scores.enumerated().map
                    { _idx, _score in
                        let _x = CGFloat(_idx) * _stepX
                        let _y = _height - (CGFloat(_score - minScore) / CGFloat(maxScore - minScore)) * _height
                        return CGPoint(x: _x, y: _y)
                    }

                    _path.move(to: _points[0])
                    for _pt in _points.dropFirst()
                    {
                        _path.addLine(to: _pt)
                    }
                }
                    .stroke(AppColors.accentColor, lineWidth: 2.5)

                    // data points
                ForEach(scores.indices, id: \.self)
                { _i in
                    let _s = scores[_i]
                    let _x = CGFloat(_i) / CGFloat(scores.count - 1) * _geo.size.width
                    let _y = _geo.size.height - (CGFloat(_s - minScore) / CGFloat(maxScore - minScore)) * _geo.size.height

                    Circle()
                            .fill(AppColors.accentColor)
                            .frame(width: 7, height: 7)
                            .overlay(
                                Circle()
                                    .stroke(AppColors.borderColor, lineWidth: 1.5)
                            )
                        .position(x: _x, y: _y)
                }
            }
            }
            .frame(height: 140)
        }
        .padding(16)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .fill(AppColors.cardBackground.opacity(0.12))
                .glassEffect(.regular, in: .rect(cornerRadius: 14))
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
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
        HStack
        {
            VStack(alignment: .leading, spacing: 4)
            {
                Text("Score: \(session.score)")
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
                HStack(spacing: 12)
                {
                    Label("\(session.blocksPlaced)", systemImage: "square.grid.3x3")
                        .font(.caption)
                        .foregroundColor(AppColors.textOpacity70)
                    
                    Label("\(session.linesCleared)", systemImage: "minus.rectangle")
                        .font(.caption)
                        .foregroundColor(AppColors.textOpacity70)
                    
                    if session.hintsUsed > 0
                    {
                        Label("\(session.hintsUsed)", systemImage: "lightbulb")
                            .font(.caption)
                            .foregroundColor(AppColors.textOpacity70)
                    }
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
        SessionDetailContainer(title: "Blocks Session Details", isPresented: $isPresented)
        {
            HStack
            {
                Text("Session ID: \(sessionDetail.sessionId)")
                    .font(.subheadline)
                    .foregroundColor(AppColors.textOpacity70)
            }
            .padding(.horizontal)
            .padding(.top, 8)
            
            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ], spacing: 12)
            {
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
            
            VStack(alignment: .leading, spacing: 12)
            {
                Text("Session Information")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(AppColors.primaryText)
                    .padding(.horizontal)
                
                VStack(alignment: .leading, spacing: 12)
                {
                    InfoRowView(label: "Started", value: dateFormatter.string(from: sessionDetail.startDate))
                    
                    if let _endDate = sessionDetail.endDate
                    {
                        InfoRowView(label: "Ended", value: dateFormatter.string(from: _endDate))
                    }
                    
                    if let _duration = sessionDetail.duration
                    {
                        InfoRowView(label: "Duration", value: durationFormatter.string(from: _duration) ?? "")
                    }
                    
                    InfoRowView(label: "Questions", value: "\(sessionDetail.questionsCorrect)/\(sessionDetail.questionsTotal)")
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
            
            if let _placementDataJSON = sessionDetail.placementData, !_placementDataJSON.isEmpty
            {
                if let _tracker = PlacementTracker.fromJSON(_placementDataJSON)
                {
                    let _heatMapData = _tracker.getHeatMapData()
                    let _maxValue = _heatMapData.flatMap
                    {
                        $0
                    }.max() ?? 1
                    
                    if _maxValue > 0
                    {
                        VStack(alignment: .leading, spacing: 12)
                        {
                            Text("Placement Heat Map")
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundColor(AppColors.primaryText)
                                .padding(.horizontal)
                            
                            HeatMapView(heatMapData: _heatMapData)
                                .padding(.horizontal)
                            
                            HStack(spacing: 8)
                            {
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
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                .fill(Color.clear)
                                .glassEffect(.regular, in: .rect(cornerRadius: 16))
                        )
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                .stroke(AppColors.borderColor, lineWidth: 1)
                        )
                        .padding(.horizontal)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .background(AppColors.background)
    }
    
    private struct InfoRowView: View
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

