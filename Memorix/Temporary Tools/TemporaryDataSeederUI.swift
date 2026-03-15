import SwiftUI

// sheet mode used by temporary footer
private enum TemporarySeederSheetMode
{
    case createInput
    case progress
}

// footer mounted in sidebar for temporary demo seeding
struct TemporaryDataSeederFooterView: SwiftUI.View
{
    @StateObject private var _progressState = TemporarySeedProgressState()
    @State private var _showSheet: Bool = false
    @State private var _sheetMode: TemporarySeederSheetMode = .createInput
    @State private var _createRequest = TemporaryCreateSetsRequest()

    var body: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 8)
        {
            Text("temporary demo tools")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppColours.textOpacity70)

            TemporaryDataSeederActionButton(title: TemporarySeedAction.createSetsAndFolders.title, subtitle: "plans one folder and ai-generated sets from a description", systemImage: "folder.badge.plus", isDisabled: _progressState.isRunning)
            {
                openCreateInput()
            }

            TemporaryDataSeederActionButton(title: TemporarySeedAction.populateStatistics.title, subtitle: TemporarySeedAction.populateStatistics.subtitle, systemImage: "chart.bar.doc.horizontal", isDisabled: _progressState.isRunning)
            {
                startStatisticsAction()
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
        .sheet(isPresented: $_showSheet)
        {
            if _sheetMode == .createInput
            {
                TemporaryCreateSetsInputView(request: $_createRequest, isRunning: _progressState.isRunning, onCancel:
                {
                    _showSheet = false
                }, onCreate:
                {
                    startCreateAction()
                })
            }
            else
            {
                TemporaryDataSeederProgressView(state: _progressState)
            }
        }
    }

    // opens the setup sheet for custom creation
    private func openCreateInput()
    {
        if _progressState.isRunning
        {
            return
        }

        _sheetMode = .createInput
        _showSheet = true
    }

    // starts the create action from sheet input
    private func startCreateAction()
    {
        if _progressState.isRunning
        {
            return
        }

        let _description = _createRequest.descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
        if _description.isEmpty
        {
            return
        }

        _sheetMode = .progress

        Task
        {
            await TemporaryDataSeederService.shared.runCreateSetsAndFolders(description: _description, setCount: _createRequest.setCount, progress: _progressState)
        }
    }

    // starts statistics seeding in the progress sheet
    private func startStatisticsAction()
    {
        if _progressState.isRunning
        {
            return
        }

        _sheetMode = .progress
        _showSheet = true

        Task
        {
            await TemporaryDataSeederService.shared.run(action: .populateStatistics, progress: _progressState)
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
            VStack(alignment: .leading, spacing: 2)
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

                Text(subtitle)
                    .font(.system(size: 10, weight: .regular))
                    .foregroundStyle(AppColours.textOpacity70)
                    .padding(.leading, 19)
            }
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

// setup popup used before custom generation starts
private struct TemporaryCreateSetsInputView: SwiftUI.View
{
    @Binding var request: TemporaryCreateSetsRequest
    let isRunning: Bool
    let onCancel: () -> Void
    let onCreate: () -> Void

    var body: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 18)
        {
            HStack(alignment: .center)
            {
                VStack(alignment: .leading, spacing: 4)
                {
                    Text("Create sets + folders")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(AppColours.primaryText)

                    Text("Describe one study topic and choose how many sets should be made inside one ai-named folder")
                        .font(.footnote)
                        .foregroundStyle(AppColours.textOpacity70)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()
            }

            VStack(alignment: .leading, spacing: 8)
            {
                Text("Description")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColours.textOpacity70)

                ZStack(alignment: .topLeading)
                {
                    if trimmedDescription.isEmpty
                    {
                        Text("eg a-level computer science on databases, sql, normalisation, and exam-style recall")
                            .font(.system(size: 13))
                            .foregroundStyle(AppColours.textOpacity70)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                    }

                    TextEditor(text: $request.descriptionText)
                        .font(.system(size: 13))
                        .scrollContentBackground(.hidden)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(Color.clear)
                }
                .frame(height: 140)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 18), isUniform: true)
                        .fill(AppColours.cardBackgroundLight)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 18), isUniform: true)
                        .stroke(AppColours.borderColor, lineWidth: 1)
                )
            }

            VStack(alignment: .leading, spacing: 8)
            {
                Text("Number of sets")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColours.textOpacity70)

                HStack
                {
                    Stepper(value: $request.setCount, in: 1...10)
                    {
                        Text("\(request.setCount) set\(request.setCount == 1 ? "" : "s")")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppColours.primaryText)
                    }

                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 18), isUniform: true)
                        .fill(AppColours.cardBackgroundLight)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 18), isUniform: true)
                        .stroke(AppColours.borderColor, lineWidth: 1)
                )
            }

            Text("The ai will choose one folder name, then create only those sets in that folder")
                .font(.footnote)
                .foregroundStyle(AppColours.textOpacity70)

            HStack(spacing: 12)
            {
                Button("Cancel")
                {
                    onCancel()
                }
                .buttonStyle(.plain)
                .foregroundStyle(AppColours.textOpacity90)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 16), isUniform: true)
                        .fill(AppColours.cardBackgroundLight)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 16), isUniform: true)
                        .stroke(AppColours.borderColor, lineWidth: 1)
                )
                .keyboardShortcut(.cancelAction)
                .disabled(isRunning)

                Spacer()

                Button("Create")
                {
                    onCreate()
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 16), isUniform: true)
                        .fill(canCreate ? AppColours.accentColor : AppColours.cardBackgroundStrong)
                )
                .keyboardShortcut(.defaultAction)
                .disabled(!canCreate || isRunning)
            }
        }
        .padding(20)
        .frame(width: 560)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(AppColours.popupBackground)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .stroke(AppColours.borderColor, lineWidth: 1)
        )
    }

    // checks if the description has useful input
    private var canCreate: Bool
    {
        return !trimmedDescription.isEmpty
    }

    // trims the description for validation
    private var trimmedDescription: String
    {
        return request.descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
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
