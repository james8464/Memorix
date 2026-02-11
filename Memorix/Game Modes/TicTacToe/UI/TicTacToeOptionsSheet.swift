import SwiftUI
import Foundation

struct TicTacToeOptionsSheet: SwiftUI.View //OBJECTIVE GM-5.1
{
    let deckName: String
    @Binding var gameMode: TicTacToeGameMode
    @State private var validationError: String? = nil
    var onCancel: () -> Void
    var onStart: () -> Void

    var body: some SwiftUI.View
    {
        VStack(spacing: 16)
        {
            VStack(alignment: .leading, spacing: 2)
            {
                Text("Start Tic Tac Toe")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColours.primaryText)
                if !deckName.isEmpty
                {
                    Text(deckName)
                        .foregroundStyle(AppColours.secondaryText)
                        .font(.subheadline)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)

            VStack(spacing: 0)
            {
                VStack(alignment: .leading, spacing: 8)
                {
                    Text("Game Mode")
                        .font(.headline)
                        .foregroundStyle(AppColours.primaryText)
                        .padding(.horizontal, 12)
                        .padding(.top, 10)

                    Button(action: { gameMode = .playerVsPlayer })
                    {
                        HStack
                        {
                            Image(systemName: "person.2.fill")
                                .foregroundStyle(AppColours.primaryText)
                            VStack(alignment: .leading, spacing: 2)
                            {
                                Text("Player vs Player")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(AppColours.primaryText)
                                Text("Two players take turns on the same device")
                                    .font(.caption)
                                    .foregroundStyle(AppColours.secondaryText)
                            }
                            Spacer()
                            if gameMode == .playerVsPlayer
                            {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(AppColours.accentColor)
                            }
                            else
                            {
                                Image(systemName: "circle")
                                    .foregroundStyle(AppColours.borderColor)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true) .fill(gameMode == .playerVsPlayer ? AppColours.selectionBackground : AppColours.clear))
                        .overlay(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true) .stroke(gameMode == .playerVsPlayer ? AppColours.selectionBorder : AppColours.borderColor, lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    // player vs computer option
                    Button(action: { gameMode = .playerVsComputer })
                    {
                        HStack
                        {
                            Image(systemName: "laptopcomputer")
                                .foregroundStyle(AppColours.primaryText)
                            VStack(alignment: .leading, spacing: 2)
                            {
                                Text("Player vs Computer")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(AppColours.primaryText)
                                Text("Play against an AI opponent")
                                    .font(.caption)
                                    .foregroundStyle(AppColours.secondaryText)
                            }
                            Spacer()
                            if gameMode == .playerVsComputer
                            {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(AppColours.accentColor)
                            }
                            else
                            {
                                Image(systemName: "circle")
                                    .foregroundStyle(AppColours.borderColor)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true) .fill(gameMode == .playerVsComputer ? AppColours.selectionBackground : AppColours.clear))
                        .overlay(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true) .stroke(gameMode == .playerVsComputer ? AppColours.selectionBorder : AppColours.borderColor, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 10)
                }

                if let _validationError = validationError
                {
                    HStack(spacing: 6)
                    {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(AppColours.statusYellow)
                        Text(_validationError)
                    }
                    .font(.caption)
                    .foregroundStyle(AppColours.statusYellow)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
                }
            }

            Spacer()

            // Action buttons - positioned at bottom trailing corner (macOS HIG requirement)
            HStack(spacing: 12)
            {
                Button("Cancel", role: .cancel) { onCancel() }
                    .buttonStyle(.bordered)
                    .foregroundStyle(AppColours.primaryText)

                Button(action:
                {
                    onStart()
                })
                {
                    HStack(spacing: 8)
                    {
                        Image(systemName: "gamecontroller.fill")
                        Text("Start Game")
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppColours.primaryText)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 14)
                    .background(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .fill(AppColours.buttonBackground))
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(20)
        .frame(maxWidth: 400)
        .background(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true) .fill(AppColours.popupBackground))
        .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColours.strongBorderColor, lineWidth: 1))
    }
}

// game mode enum
enum TicTacToeGameMode: String, CaseIterable
{
    case playerVsPlayer = "playerVsPlayer"
    case playerVsComputer = "playerVsComputer"

    var displayName: String
    {
        switch self
        {
        case .playerVsPlayer:
            return "Player vs Player"

        case .playerVsComputer:
            return "Player vs Computer"
        }
    }
}
