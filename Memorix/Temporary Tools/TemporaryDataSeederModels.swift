import Foundation
import SwiftUI

// actions available in temporary demo tools
enum TemporarySeedAction: String, CaseIterable, Identifiable
{
    case createSetsAndFolders
    case populateStatistics

    var id: String
    {
        return rawValue
    }

    var title: String
    {
        switch self
        {
        case .createSetsAndFolders:
            return "Create sets + folders"
        case .populateStatistics:
            return "Populate statistics"
        }
    }

    var subtitle: String
    {
        switch self
        {
        case .createSetsAndFolders:
            return "creates folders and flashcard sets with ai-generated cards"
        case .populateStatistics:
            return "adds human-like study sessions and progress from 30 days ago to today"
        }
    }
}

// state for temporary seeder popup
enum TemporarySeedStatus
{
    case idle
    case running
    case complete
    case failed
}

// profile used for temporary study simulation
enum TemporaryLearnerProfile
{
    case averageALevel
}

// run volume used for temporary seeding
enum TemporaryRunVolume
{
    case moderate

    var maxSessionsPerRun: Int
    {
        switch self
        {
        case .moderate:
            return 44
        }
    }
}

// one day plan for human-like study behaviour
struct TemporaryDailyPlan
{
    let day: Date
    let targetSessions: Int
    let shouldSkip: Bool
    let daySkill: Double
    let confidenceTrend: Double
}

// summary returned by each temporary run
struct TemporaryRunSummary
{
    var foldersCreated: Int = 0
    var setsCreated: Int = 0
    var cardsCreated: Int = 0
    var sessionsCreated: Int = 0
    var activeDays: Int = 0
    var skippedDays: Int = 0
    var modeCounts: [String: Int] = [:]
    var warnings: [String] = []
}

// input used when creating one custom folder
struct TemporaryCreateSetsRequest
{
    var descriptionText: String = ""
    var setCount: Int = 4
}

@MainActor
final class TemporarySeedProgressState: ObservableObject
{
    @Published var action: TemporarySeedAction = .createSetsAndFolders
    @Published var status: TemporarySeedStatus = .idle
    @Published var phaseText: String = ""
    @Published var completedSteps: Int = 0
    @Published var totalSteps: Int = 1
    @Published var summaryText: String = ""
    @Published var errorText: String = ""
    @Published var warningLines: [String] = []

    var progressFraction: Double
    {
        if totalSteps <= 0
        {
            return 0.0
        }

        let _fraction = Double(completedSteps) / Double(totalSteps)
        return min(max(_fraction, 0.0), 1.0)
    }

    var isRunning: Bool
    {
        return status == .running
    }

    // resets popup state before starting
    func start(action _action: TemporarySeedAction, totalSteps _totalSteps: Int)
    {
        action = _action
        status = .running
        phaseText = "starting"
        completedSteps = 0
        totalSteps = max(1, _totalSteps)
        summaryText = ""
        errorText = ""
        warningLines = []
    }

    // updates progress text and step values
    func update(phase _phase: String, completed _completed: Int)
    {
        phaseText = _phase
        completedSteps = max(0, min(_completed, totalSteps))
    }

    // stores non-blocking warning text
    func addWarning(_ warning: String)
    {
        warningLines.append(warning)
    }

    // marks action as complete
    func finish(summary _summary: String)
    {
        status = .complete
        completedSteps = totalSteps
        phaseText = "complete"
        summaryText = _summary
        errorText = ""
    }

    // marks action as failed
    func fail(message _message: String)
    {
        status = .failed
        errorText = _message
        if phaseText.isEmpty
        {
            phaseText = "stopped"
        }
    }
}
