
import SwiftUI
import Foundation
import SQLite
import Combine

struct SetDetailView: SwiftUI.View //OBJECTIVE FS-2.1
{
    let set: FlashcardSet
    let selectionPath: [Node]
    @StateObject private var model = SetDetailModel()
    @State private var showDeleteConfirm = false
    @State private var showLadderError = false
    
    init(set: FlashcardSet, selectionPath: [Node] = [])
    {
        self.set = set
        self.selectionPath = selectionPath
    }

    @Environment(\.colorScheme) private var colorScheme
    
    private func forceForegroundColor(_ input: AttributedString, to color: Color) -> AttributedString
    {
        var _result = input
        for _run in _result.runs
        {
            _result[_run.range].foregroundColor = color
        }
        return _result
    }
    
    private var previewText: Color
    {
        return Color(NSColor.labelColor)
    }
    
    private var previewSecondary: Color
    {
        return Color(NSColor.secondaryLabelColor)
    }
    
    private var isSetLocked: Bool
    {
        guard let _username = UserSession.currentUsername else
        {
            return false
        }
        return ItemLockManager.isLocked(itemType: "set", itemName: set.name, username: _username)
    }

    var body: some SwiftUI.View
    {
        VStack(alignment: .leading, spacing: 18)
        {
            HStack(spacing: 10)
            {
                Image(systemName: "rectangle.stack")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColours.primaryText)
                Text(set.name)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppColours.primaryText)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                
                if let _username = UserSession.currentUsername
                {
                    let _isLocked = ItemLockManager.isLocked(itemType: "set", itemName: set.name, username: _username)
                    if _isLocked
                    {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppColours.secondaryText)
                    }
                }
                Spacer()
                HStack(spacing: 10)
                {
                    Button(action:
                    {
                        guard let _username = UserSession.currentUsername else
                        {
                            return
                        }
                        AllSetsActions.requireUnlockIfLocked(itemType: "set", itemName: set.name, username: _username)
                        {
                            AllSetsActions.rename(.set(set))
                        }
                    })
                    {
                        Label("Rename", systemImage: "pencil")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AppColours.primaryText)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 12)
                            .liquidGlassPill(cornerRadius: 12, fallbackMaterial: .ultraThinMaterial)
                    }
                    .buttonStyle(.plain)
                    Button(action:
                    {
                        guard let _username = UserSession.currentUsername else
                        {
                            return
                        }
                        AllSetsActions.requireUnlockIfLocked(itemType: "set", itemName: set.name, username: _username)
                    {
                        NotificationCenter.default.post(name: .navigateToNewSetRequested, object: set)
                        }
                    })
                    {
                        Label("Edit", systemImage: "square.and.pencil")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AppColours.primaryText)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 12)
                            .liquidGlassPill(cornerRadius: 12, fallbackMaterial: .ultraThinMaterial)
                    }
                    .buttonStyle(.plain)
                    Button(action:
                    {
                        guard let _username = UserSession.currentUsername else
                        {
                            return
                        }
                        AllSetsActions.requireUnlockIfLocked(itemType: "set", itemName: set.name, username: _username)
                        {
                            showDeleteConfirm = true
                        }
                    })
                    {
                        Image(systemName: "trash")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AppColours.primaryText)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 12)
                            .liquidGlassPill(cornerRadius: 12, fallbackMaterial: .ultraThinMaterial, tint: Color.red.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                }
                .fixedSize(horizontal: true, vertical: true)
            }
            ZStack
            {
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                            .stroke(AppColours.borderColor, lineWidth: 1)
                    )
                VStack(spacing: 10)
                {
                    if isSetLocked
                    {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(previewSecondary)
                        Text("This set is protected")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(previewSecondary)
                    }
                    else if let _term = model.firstTerm, let _def = model.firstDefinition, (model.cardsCount ?? 0) > 0
                    {
                        Text(forceForegroundColor(_term, to: previewText))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(previewText)
                        Text(forceForegroundColor(_def, to: previewSecondary))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(previewSecondary)
                    }
                    else if (model.cardsCount ?? 0) == 0
                    {
                        Text("Empty set")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(previewSecondary)
                    }
                    else
                    {
                        Text("Preview unavailable")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(previewSecondary)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 260)
            VStack(alignment: .leading, spacing: 8)
            {
                Text("Flashcard Set: \(set.name)")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColours.primaryText)
                HStack(spacing: 18)
                {
                    if let _created = model.createdAt
                    {
                        HStack(spacing: 6)
                        {
                            Image(systemName: "calendar")
                            Text("Created: \(_created)")
                        }
                        .foregroundStyle(AppColours.secondaryText)
                    }
                    if let _count = model.cardsCount
                    {
                        HStack(spacing: 6)
                        {
                            Image(systemName: "square.grid.2x2")
                            Text("Cards: \(_count)")
                        }
                        .foregroundStyle(AppColours.secondaryText)
                    }
                }
                .font(.subheadline)
            }
            let _gameModes = ["Flashcard", "Quiz", "Blocks", "Memory Ladder", "Tic Tac Toe"]
            LazyVGrid(columns: [ GridItem(.flexible(minimum: 120), spacing: 12), GridItem(.flexible(minimum: 120), spacing: 12), GridItem(.flexible(minimum: 120), spacing: 12) ], spacing: 12)
            {
                ForEach(_gameModes, id: \.self)
                { _title in
                    Button(action:
                    {
                        guard let _username = UserSession.currentUsername else
                        {
                            return
                        }
                        
                        // check if set is locked and require password before proceeding
                        AllSetsActions.requireUnlockIfLocked(itemType: "set", itemName: set.name, username: _username)
                        {
                            // unlocked or not locked, proceed with game mode
                        if _title == "Flashcard"
                        {
                            NotificationCenter.default.post(name: .startFlashcardMode, object: set)
                        }
                        else if _title == "Quiz"
                        {
                            NotificationCenter.default.post(name: .startQuizMode, object: set)
                        }
                        else if _title == "Blocks"
                        {
                            NotificationCenter.default.post(name: .startBlocksMode, object: set)
                        }
                        else if _title == "Tic Tac Toe"
                        {
                            NotificationCenter.default.post(name: .startTicTacToeMode, object: set)
                        }
                        else if _title == "Memory Ladder"
                        {
                            // check if set has at least 15 flashcards
                            if let _count = model.cardsCount, _count >= 15
                            {
                                NotificationCenter.default.post(name: .startMemoryLadderMode, object: set)
                            }
                            else
                            {
                                // play error sound if system sounds are enabled
                                Sound.error()
                                
                                // show error message
                                showLadderError = true
                                }
                            }
                        }
                    })
                    {
                        Text(_title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AppColours.primaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .liquidGlassPill(cornerRadius: 14, fallbackMaterial: .ultraThinMaterial)
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 0)
        }
        .padding()
        .onAppear
        {
            model.load(for: set)
        }
        .onChange(of: set.id)
        { _, _ in
            model.load(for: set)
        }
        .onReceive(NotificationCenter.default.publisher(for: .allSetsDataDidChange))
        { _ in
            model.load(for: set)
        }
        .confirmationDialog("Delete this set?", isPresented: $showDeleteConfirm, titleVisibility: .visible)
        {
            Button("Delete", role: .destructive)
            {
                // password check is already done in the button that triggers showDeleteConfirm
                AllSetsActions.delete(.set(set), selectionPath: selectionPath, skipPasswordCheck: true)
            }
            Button("Cancel", role: .cancel) {}
        } message:
        {
            Text("This action cannot be undone.")
        }
        .alert("Insufficient Flashcards", isPresented: $showLadderError)
        {
            Button("OK", role: .cancel) { }
        } message:
        {
            Text("Memory Ladder requires at least 15 flashcards. This set only has \(model.cardsCount ?? 0) flashcards.")
        }
    }

    // displays a metadata row for the set
    @ViewBuilder
    private func metaRow(label: String, value: String) -> some SwiftUI.View
    {
        HStack
        {
            Text(label)
                .foregroundStyle(AppColours.primaryText)
            Spacer()
            Text(value)
                .foregroundStyle(AppColours.secondaryText)
                .multilineTextAlignment(.trailing)
        }
    }
}
