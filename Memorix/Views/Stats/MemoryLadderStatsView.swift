import SwiftUI
import Foundation

struct MemoryLadderStatsView: View {
    @State private var analyticsData: MLAnalyticsData?
    @State private var isLoading = true
    @State private var errorMessage: String?
    
    private let mlDAO = LadderSessionDao.shared
    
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
                        Text("Memory Ladder Analytics")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                        
                        Text("Progress tracking and performance metrics")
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
                            icon: "ladder",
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
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Level Achievement")
                            .font(.title2)
                            .fontWeight(.semibold)
                        .padding(.horizontal)
                        
                        HStack {
                            VStack(alignment: .leading) {
                                Text("Highest Level")
                                    .font(.headline)
                                Text("Level \(data.highestLevelReached)")
                                    .font(.title)
                                    .fontWeight(.bold)
                                    .foregroundColor(.yellow)
                            }
                            
                            Spacer()
                            
                            VStack(alignment: .trailing) {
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
                    
                    // Recent Sessions
                    if !data.recentSessions.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Recent Sessions")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .padding(.horizontal)
                            
                            LazyVStack(spacing: 8) {
                                ForEach(data.recentSessions.prefix(5), id: \.sessionId) { session in
                                    MLSessionRowView(session: session)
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
            let data = self.mlDAO.getAnalyticsData(userId: Int(ids.userId), setId: Int(ids.setId))
            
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
                
                Text(dateFormatter.string(from: session.sessionDate))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 12) {
                    Label("\(session.totalRounds)", systemImage: "arrow.counterclockwise")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Label(String(format: "%.0f", session.totalScore), systemImage: "star")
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
