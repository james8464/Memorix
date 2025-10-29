import SwiftUI
import Foundation
import SQLite3

// provide SQLITE_TRANSIENT for Swift SQLite3 bindings
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Helper function to get userId and setId from database
func getUserIdAndSetId() -> (userId: Int64, setId: Int64)? {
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
            sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if sqlite3_step(stmt) == SQLITE_ROW {
                userId = sqlite3_column_int64(stmt, 0)
            }
            sqlite3_finalize(stmt)
        }
        
        guard userId != 0 else { return nil }
        
        var setId: Int64 = 0
        let setSQL = "SELECT id FROM flashcard_sets WHERE user_id = ? ORDER BY id DESC LIMIT 1;"
        if sqlite3_prepare_v2(db, setSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, userId)
            if sqlite3_step(stmt) == SQLITE_ROW {
                setId = sqlite3_column_int64(stmt, 0)
            }
            sqlite3_finalize(stmt)
        }
        
        guard setId != 0 else { return nil }
        
        return (userId, setId)
    } catch {
        return nil
    }
}

struct BlocksStatsView: View {
    let selectedSetId: Int?
    @State private var analyticsData: BlocksAnalyticsData?
    @State private var allSessions: [BlocksSessionSummary] = []
    @State private var errorMessage: String?
    @State private var selectedSessionDetail: BlocksSessionDetail? = nil
    
    private let blocksDAO = BlocksSessionDAO.shared
    
    init(selectedSetId: Int? = nil) {
        self.selectedSetId = selectedSetId
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if analyticsData == nil && errorMessage == nil && allSessions.isEmpty && (selectedSessionDetail == nil) && errorMessage == nil && analyticsData == nil && allSessions.isEmpty {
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
                    if data.totalQuestionsAsked > 0 {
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
                    if data.scoreProgression.count > 1 {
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
                                        SessionRowView(session: session)
                                    }
                                    .buttonStyle(SessionRowButtonStyle())
                                    .contentShape(Rectangle())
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
            BlocksSessionDetailView(sessionDetail: detail, isPresented: Binding(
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
            let data = self.blocksDAO.getAnalyticsData(userId: Int(userId), setId: setId)
            let sessions = self.blocksDAO.getAllSessions(userId: Int(userId), setId: setId)
            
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
            let detail = self.blocksDAO.getSessionDetail(sessionId: sessionId)
            DispatchQueue.main.async {
                self.selectedSessionDetail = detail
            }
        }
    }
}

// MARK: - Supporting Views

struct SessionRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .opacity(configuration.isPressed ? 0.8 : 1.0)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(configuration.isPressed ? AppColors.selectionBackground : Color.clear)
                    .opacity(configuration.isPressed ? 1.0 : 0.0)
            )
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct StatCard: View {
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

struct HeatMapView: View {
    let heatMapData: [[Int]]
    private let gridSize = 10
    private let cellSize: CGFloat = 25
    private let spacing: CGFloat = 2
    
    private var maxValue: Int {
        heatMapData.flatMap { $0 }.max() ?? 1
    }
    
    var body: some View {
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
                        let value = heatMapData[row][col]
                        let intensity = maxValue > 0 ? Double(value) / Double(maxValue) : 0.0
                        
                        Rectangle()
                            .fill(heatMapColor(intensity: intensity))
                            .frame(width: cellSize, height: cellSize)
                            .cornerRadius(2)
                            .overlay(
                                Text(value > 0 ? "\(value)" : "")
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
    
    private func heatMapColor(intensity: Double) -> Color {
        if intensity == 0.0 {
            return Color(NSColor.controlColor)
        } else if intensity < 0.3 {
            return Color.blue.opacity(0.3)
        } else if intensity < 0.6 {
            return Color.yellow.opacity(0.6)
        } else {
            return Color.red.opacity(0.8)
        }
    }
}

struct ScoreProgressionChart: View {
    let scores: [Int]
    
    private var maxScore: Int {
        scores.max() ?? 1
    }
    
    private var minScore: Int {
        scores.min() ?? 0
    }
    
    var body: some View {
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
            
            GeometryReader { geometry in
                Path { path in
                    guard scores.count > 1 else { return }
                    
                    let width = geometry.size.width
                    let height = geometry.size.height
                    let stepX = width / CGFloat(scores.count - 1)
                    
                    let points = scores.enumerated().map { index, score in
                        let x = CGFloat(index) * stepX
                        let y = height - (CGFloat(score - minScore) / CGFloat(maxScore - minScore)) * height
                        return CGPoint(x: x, y: y)
                    }
                    
                    path.move(to: points[0])
                    for point in points.dropFirst() {
                        path.addLine(to: point)
                    }
                }
                .stroke(Color.blue, lineWidth: 2)
                
                // Add data points
                ForEach(scores.indices, id: \.self) { index in
                    let score = scores[index]
                    let x = CGFloat(index) / CGFloat(scores.count - 1) * geometry.size.width
                    let y = geometry.size.height - (CGFloat(score - minScore) / CGFloat(maxScore - minScore)) * geometry.size.height
                    
                    Circle()
                        .fill(Color.blue)
                        .frame(width: 6, height: 6)
                        .position(x: x, y: y)
                }
            }
            .frame(height: 120)
        }
        .padding()
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(12)
    }
}

struct SessionRowView: View {
    let session: BlocksSessionSummary
    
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

struct BlocksSessionDetailView: View {
    let sessionDetail: BlocksSessionDetail
    @Binding var isPresented: Bool
    
    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }
    
    private var durationFormatter: DateComponentsFormatter {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute, .second]
        formatter.unitsStyle = .abbreviated
        return formatter
    }
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Session ID (subtle, small text)
                    HStack {
                        Text("Session ID: \(sessionDetail.sessionId)")
                            .font(.subheadline)
                            .foregroundColor(AppColors.textOpacity70)
                    }
                    .padding(.horizontal)
                    .padding(.top, 8)
                    
                    // Basic Stats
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
                    
                // Session Info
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
                
                // Placement Heat Map (if available)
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
                                
                                // Heat Map Legend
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
                .padding(.vertical)
            }
            .scrollIndicators(.never)
            
            // Close button (top-right)
            Button(action: { isPresented = false }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundColor(AppColors.textOpacity70)
                    .background(Circle().fill(AppColors.cardBackground).glassEffect(.regular))
            }
            .buttonStyle(.plain)
            .padding()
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

