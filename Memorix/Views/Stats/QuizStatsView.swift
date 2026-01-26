// QuizStatsView.swift

import SwiftUI
import Foundation

struct QuizStatsView: View
{
    let selectedSetId: Int?
    @StateObject private var viewModel: QuizStatsViewModel
    @ObservedObject private var loginPersistence = LoginPersistenceManager.shared

    init(selectedSetId: Int?)
    {
        self.selectedSetId = selectedSetId
        _viewModel = StateObject(wrappedValue: QuizStatsViewModel())
    }

    var body: some View
    {
        ScrollView
        {
            VStack(alignment: .leading, spacing: 20)
            {
                if let _error = viewModel.errorMessage
                {
                    StatsEmptyStateView(
                        title: "Unable to load analytics",
                        message: _error,
                        icon: "exclamationmark.triangle",
                        actionTitle: nil,
                        action: nil
                    )
                }
                else if let _data = viewModel.analyticsData
                {
                    VStack(alignment: .leading, spacing: 24)
                    {
                        StatsHeader(
                            title: "Quiz Analytics",
                            subtitle: "Session performance and learning insights"
                        )

                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 220), spacing: 16)],
                            spacing: 16
                        )
                        {
                            StatCard(title: "Total Sessions", value: "\(_data.totalSessions)", icon: "doc.on.clipboard", color: .blue)
                            StatCard(title: "Total Questions", value: "\(_data.totalQuestions)", icon: "list.number", color: .green)
                            StatCard(title: "Correct", value: "\(_data.totalCorrect)", icon: "checkmark.circle.fill", color: .teal)
                            StatCard(title: "Avg Accuracy", value: String(format: "%.1f%%", _data.averageAccuracy * 100), icon: "target", color: .purple)
                        }

                        if !viewModel.allSessions.isEmpty
                        {
                            StatsSection(
                                title: "All Sessions",
                                subtitle: "Tap to open details"
                            )
                            {
                                LazyVStack(spacing: 10)
                                {
                                    ForEach(viewModel.allSessions, id: \.sessionId)
                                    { _session in
                                        Button(action:
                                        {
                                            viewModel.presentSessionDetail(sessionId: _session.sessionId)
                                        })
                                        {
                                            HStack
                                            {
                                                VStack(alignment: .leading, spacing: 4)
                                                {
                                                    Text("\(_session.questionsTotal) questions")
                                                        .font(.headline)
                                                        .fontWeight(.semibold)
                                                        .foregroundColor(AppColors.primaryText)
                                                    Text(DateFormatter.shortDateTime.string(from: _session.sessionDate))
                                                        .font(.caption)
                                                        .foregroundColor(AppColors.textOpacity70)
                                                }
                                                Spacer()
                                                Text(sessionAccuracyText(for: _session))
                                                    .font(.caption)
                                                    .foregroundColor(AppColors.textOpacity70)
                                            }
                                            .padding()
                                            .background(
                                                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                                                    .fill(.ultraThinMaterial)
                                            )
                                            .overlay(
                                                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                                                    .stroke(AppColors.borderColor, lineWidth: 1)
                                            )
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
            // primes user session and then loads analytics
            viewModel.updateSelectedSetId(selectedSetId)
            await viewModel.primeAndRetryLoad()
        }
        .onChange(of: selectedSetId)
        { _, _newSetId in
            viewModel.updateSelectedSetId(_newSetId)
        }
        .onChange(of: loginPersistence.rememberedUsername)
        { _, _ in
            // reloads when a remembered session becomes available
            Task
            {
                await viewModel.primeAndRetryLoad()
            }
        }
        .sheet(item: $viewModel.selectedSessionDetail)
        { _detail in
            QuizSessionDetailView(
                session: _detail,
                isPresented: Binding(
                    get:
                    {
                        viewModel.selectedSessionDetail != nil
                    },
                    set:
                    { _new in
                        if !_new
                        {
                            viewModel.selectedSessionDetail = nil
                        }
                    }
                )
            )
            .frame(width: 800, height: 600)
        }
    }

    // builds the accuracy label for a session row
    private func sessionAccuracyText(for session: QuizSessionSummary) -> String
    {
        if session.questionsTotal <= 0
        {
            return "0%"
        }

        let _correct = Double(session.questionsCorrect)
        let _total = Double(session.questionsTotal)
        let _accuracy = (_correct / _total) * 100
        return String(format: "%.0f%%", _accuracy)
    }
}

extension QuizSessionDetail: Identifiable
{
    var id: Int64
    {
        sessionId
    }
}

private extension DateFormatter
{
    static let shortDateTime: DateFormatter =
    {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }()
}

struct QuizSessionDetailView: View
{
    let session: QuizSessionDetail
    @Binding var isPresented: Bool

    var body: some View
    {
        SessionDetailContainer(title: "Quiz Session Details", isPresented: $isPresented)
        {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 2), spacing: 16)
            {
                StatCard(title: "Questions", value: "\(session.questionsTotal)", icon: "list.number", color: .blue)
                StatCard(title: "Correct", value: "\(session.questionsCorrect)", icon: "checkmark.circle.fill", color: .green)
                StatCard(title: "Mode", value: session.mode.capitalized, icon: "text.cursor", color: .mint)
                StatCard(title: "Typed Answers", value: "\(session.typedAnswers)", icon: "keyboard", color: .orange)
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
                    InfoRow(label: "Started", value: DateFormatter.shortDateTime.string(from: session.startedAt))
                    InfoRow(label: "Ended", value: session.endedAt.map(DateFormatter.shortDateTime.string) ?? "In Progress")

                    if let _duration = session.duration
                    {
                        InfoRow(label: "Duration", value: DateComponentsFormatter.abbrev.string(from: _duration) ?? "")
                    }

                    InfoRow(label: "Almost Accepted", value: "\(session.almostAccepted)")
                }
                .padding()
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .padding(.horizontal)
            }
        }
    }

    private struct InfoRow: View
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
}

private extension DateComponentsFormatter
{
    static let abbrev: DateComponentsFormatter =
    {
        let f = DateComponentsFormatter()
        f.allowedUnits = [.hour, .minute, .second]
        f.unitsStyle = .abbreviated
        return f
    }()
}
