import SwiftUI

// footer mounted in sidebar for temporary demo seeding
struct TemporaryDataSeederFooterView: SwiftUI.View
{
    @StateObject private var _progressState = TemporarySeedProgressState()
    @State private var _showProgressPopup = false

    var body: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 8)
        {
            Text("temporary demo tools")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppColours.textOpacity70)

            TemporaryDataSeederActionButton(title: TemporarySeedAction.createSetsAndFolders.title, subtitle: TemporarySeedAction.createSetsAndFolders.subtitle, systemImage: "folder.badge.plus", isDisabled: _progressState.isRunning)
            {
                startAction(.createSetsAndFolders)
            }

            TemporaryDataSeederActionButton(title: TemporarySeedAction.populateStatistics.title, subtitle: TemporarySeedAction.populateStatistics.subtitle, systemImage: "chart.bar.doc.horizontal", isDisabled: _progressState.isRunning)
            {
                startAction(.populateStatistics)
            }
        }
        .padding(12)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 16), isUniform: true)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 16), isUniform: true)
                .stroke(AppColours.borderColor, lineWidth: 1)
        )
        .sheet(isPresented: $_showProgressPopup)
        {
            TemporaryDataSeederProgressView(state: _progressState)
        }
    }

    // starts selected action in popup
    private func startAction(_ action: TemporarySeedAction)
    {
        if _progressState.isRunning
        {
            return
        }

        _showProgressPopup = true

        Task
        {
            await TemporaryDataSeederService.shared.run(action: action, progress: _progressState)
        }
    }
}

// compact button style used in temporary footer
private struct TemporaryDataSeederActionButton: SwiftUI.View
{
    let title: String
    let subtitle: String
    let systemImage: String
    let isDisabled: Bool
    let action: () -> Void

    var body: some SwiftUI.View
    {
        Button(action: action)
        {
            HStack(spacing: 8)
            {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppColours.textOpacity70)

                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppColours.primaryText)

                Spacer()
            }
            VStack(alignment: .leading, spacing: 0)
            {
                Text(subtitle)
                    .font(.system(size: 10, weight: .regular))
                    .foregroundStyle(AppColours.textOpacity70)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 2)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 12), isUniform: true)
                    .fill(AppColours.cardBackgroundLight)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 12), isUniform: true)
                    .stroke(AppColours.borderColor, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.55 : 1.0)
    }
}

// popup showing progress and result for temporary seeding
struct TemporaryDataSeederProgressView: SwiftUI.View
{
    @ObservedObject var state: TemporarySeedProgressState
    @Environment(\.dismiss) private var dismiss

    var body: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            HStack(alignment: .center)
            {
                Text(state.action.title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppColours.primaryText)

                Spacer()

                statusBadge
            }

            if state.isRunning
            {
                VStack(alignment: .leading, spacing: 8)
                {
                    ProgressView(value: state.progressFraction)
                        .progressViewStyle(.linear)
                        .tint(AppColours.accentColor)

                    Text("phase: \(state.phaseText)")
                        .font(.footnote)
                        .foregroundStyle(AppColours.textOpacity70)

                    Text("\(state.completedSteps)/\(state.totalSteps)")
                        .font(.caption)
                        .foregroundStyle(AppColours.textOpacity70)
                }
            }
            else
            {
                Text("phase: \(state.phaseText)")
                    .font(.footnote)
                    .foregroundStyle(AppColours.textOpacity70)
            }

            if !state.warningLines.isEmpty
            {
                VStack(alignment: .leading, spacing: 6)
                {
                    Text("warnings")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppColours.textOpacity70)

                    ForEach(Array(state.warningLines.enumerated()), id: \.offset)
                    { _, warning in
                        Text("• \(warning)")
                            .font(.footnote)
                            .foregroundStyle(AppColours.textOpacity70)
                    }
                }
            }

            if !state.summaryText.isEmpty
            {
                VStack(alignment: .leading, spacing: 4)
                {
                    Text("summary")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppColours.successColor)

                    Text(state.summaryText)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColours.successColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !state.errorText.isEmpty
            {
                Text(state.errorText)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColours.errorColor)
            }

            HStack
            {
                Spacer()

                Button("Close")
                {
                    if !state.isRunning
                    {
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(state.isRunning)
            }
        }
        .padding(20)
        .frame(width: 520)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(AppColours.popupBackground)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .stroke(AppColours.borderColor, lineWidth: 1)
        )
    }

    // shows current state of seeding run
    private var statusBadge: some SwiftUI.View
    {
        Text(statusText)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(statusColour)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 10), isUniform: true)
                    .fill(statusColour.opacity(0.12))
            )
    }

    // resolves status label text
    private var statusText: String
    {
        switch state.status
        {
        case .idle:
            return "idle"
        case .running:
            return "running"
        case .complete:
            return "complete"
        case .failed:
            return "stopped"
        }
    }

    // resolves status colour
    private var statusColour: Color
    {
        switch state.status
        {
        case .idle:
            return AppColours.textOpacity70
        case .running:
            return AppColours.accentColor
        case .complete:
            return AppColours.successColor
        case .failed:
            return AppColours.errorColor
        }
    }
}
