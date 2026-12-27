import SwiftUI
import UniformTypeIdentifiers
import AppKit
import AVFoundation

struct NewSetView: SwiftUI.View //OBJECTIVE FC-1.1
{
    var onBack: (() -> Void)? = nil
    let editingSet: FlashcardSet?
    @State private var didLoadEditing = false
    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm: NewSetViewModel

    init(editingSet: FlashcardSet? = nil, onBack: (() -> Void)? = nil)
    {
        self.editingSet = editingSet
        self.onBack = onBack
        _vm = StateObject(wrappedValue: NewSetViewModel(editingSet: editingSet))
    }

    @Environment(\.colorScheme) private var colorScheme

    private var existingImportCards: Set<ImportCardsParser.Card>
    {
        Set(vm.drafts.map { draft in
            ImportCardsParser.Card(String(draft.term.characters), String(draft.definition.characters))
        })
    }

    var body: some SwiftUI.View
    {
        ZStack(alignment: .topLeading)
        {
            AppColours.background.ignoresSafeArea()

            VStack(spacing: 0)
            {
                contentColumns
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
            }
            .padding(.top, 80)

            topBar
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 12)
                .zIndex(1001)
        }
        .ignoresSafeArea(.container, edges: .top)
        .alert("Saved", isPresented: $vm.showSaveSuccess)
        {
            Button("OK", role: .cancel) {}
        }
        message:
        {
            Text(vm.saveMessage.isEmpty ? "Your flashcard set has been saved." : vm.saveMessage)
        }
        .alert("Save Failed", isPresented: $vm.showSaveError)
        {
            Button("OK", role: .cancel) {}
        }
        message:
        {
            Text(vm.saveMessage.isEmpty ? "An unknown error occurred while saving." : vm.saveMessage)
        }
        .confirmationDialog("Clear Game Data", isPresented: $vm.showClearDataConfirmation)
        {
            Button("Clear All Game Data", role: .destructive) { vm.clearGameData() }
            Button("Cancel", role: .cancel) {}
        }
        message:
        {
            Text("This action cannot be undone.")
        }
        .alert("Game Data Cleared", isPresented: $vm.showClearDataResult)
        {
            Button("OK", role: .cancel) {}
        }
        message:
        {
            Text(vm.clearDataMessage)
        }
        .sheet(isPresented: $vm.showImportSheet)
        {
            ImportCardsSheet(isPresented: $vm.showImportSheet, existingCards: existingImportCards)
            { pairs in
                vm.importPairs(pairs)
            }
        }
        .sheet(isPresented: $vm.showSaveLocationSelector)
        {
            if let _root = UserSession.getCurrentUserRoot()
            {
                SaveLocationSelectorView(rootURL: _root, initialFolder: _root, onConfirm:
                { _folder in
                    vm.confirmSaveLocation(_folder)
                }, onCancel:
                {
                    vm.cancelSaveLocation()
                })
            }
            else
            {
                Text("Sign in to choose a save location")
                    .padding()
                    .foregroundStyle(AppColours.primaryText)
            }
        }
        .sheet(isPresented: $vm.showGenerateSheet)
        {
            GenerateCardsSheet(isPresented: $vm.showGenerateSheet)
            { _flashcards in
                vm.handleGeneratedFlashcards(_flashcards)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .saveSetRequested))
        { _ in
            vm.handleSaveRequested()
        }
        .onReceive(NotificationCenter.default.publisher(for: .importSetRequested))
        { _ in
            vm.showImportSheet = true
        }
        .onAppear
        {
            handleAppear()
        }
        .onDisappear
        {
            handleDisappear()
        }
    }

    private func handleAppear()
    {
        if !didLoadEditing
        {
            vm.onAppear()
            didLoadEditing = true
        }
    }

    private func handleDisappear()
    {
        vm.handleExit()
        didLoadEditing = false
    }

    private var contentColumns: some SwiftUI.View
    {
        HStack(alignment: .top, spacing: 20)
        {
            FormattingToolbar(boldActionTick: $vm.boldActionTick, italicActionTick: $vm.italicActionTick, underlineActionTick: $vm.underlineActionTick, strikeActionTick: $vm.strikeActionTick, highlightActionTick: $vm.highlightActionTick, selectedHighlightColor: $vm.selectedHighlightColor, textColorActionTick: $vm.textColorActionTick, selectedTextColor: $vm.selectedTextColor, subscriptActionTick: $vm.subscriptActionTick, superscriptActionTick: $vm.superscriptActionTick)
            .frame(width: 56)
            .frame(maxHeight: .infinity, alignment: .center)
            .offset(y: -60)

            VStack(alignment: .leading, spacing: 24)
            {
                headerRow
                draftsSection
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .frame(maxWidth: .infinity, alignment: .top)
        }
    }

    private var draftsSection: some SwiftUI.View
    {
        ScrollView(.vertical)
        {
            VStack(spacing: 16)
            {
                ForEach(vm.drafts.indices, id: \.self)
                { index in
                    CardDraftRow(term: $vm.drafts[index].term, definition: $vm.drafts[index].definition, termMediaPath: $vm.drafts[index].termMediaPath, defMediaPath: $vm.drafts[index].definitionMediaPath, termStagedURL: $vm.drafts[index].stagedTermSourceURL, defStagedURL: $vm.drafts[index].stagedDefSourceURL, onDelete: { vm.deleteDraft(at: index) }, canDelete: vm.drafts.count > 3, dragID: vm.drafts[index].id, boldActionTrigger: vm.boldActionTick, italicActionTrigger: vm.italicActionTick, underlineActionTrigger: vm.underlineActionTick, strikethroughActionTrigger: vm.strikeActionTick, highlightActionTrigger: vm.highlightActionTick, highlightColor: vm.selectedHighlightColor, textColorActionTrigger: vm.textColorActionTick, textColor: vm.selectedTextColor, subscriptActionTrigger: vm.subscriptActionTick, superscriptActionTrigger: vm.superscriptActionTick, onChanged: { vm.markDirty() }, onAutoAdd: index == vm.drafts.count - 1 ? { vm.autoAddIfNeeded() } : nil, isLastCard: index == vm.drafts.count - 1, isBlank: vm.isBlank)
                    .onDrop(of: [UTType.plainText], isTargeted: nil)
                    { providers in
                        vm.handleDrop(providers: providers, targetIndex: index)
                    }
                }

                Button(action: { vm.addDraft() })
                {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(AppColours.primaryText)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel("Add flashcard")

                Spacer(minLength: 8)
            }
            .padding(.top, 8)
            .frame(maxWidth: .infinity, alignment: .top)
        }
    }

    private var topBar: some SwiftUI.View
    {
        HStack(spacing: 12)
        {
            Button(action:
            {
                if let onBack = onBack
                {
                    onBack()
                }
                else
                {
                    dismiss()
                }
            })
            {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppColours.primaryText)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
                    .background(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true).fill(Color.clear))
            }
            .buttonStyle(.plain)

            AppSearchBar { _ in }
                .frame(maxWidth: 480)

            Spacer()

            GlassPillButton(title: "New set", systemImage: "plus")
            {
                vm.newSet()
            }
        }
    }

    private var headerRow: some SwiftUI.View
    {
        GeometryReader
        { geometry in
            HStack(alignment: .top, spacing: 24)
            {
                VStack(alignment: .leading, spacing: 16)
                {
                    TextField("Untitled Set", text: $vm.setTitle)
                        .textFieldStyle(.plain)
                        .font(.title.weight(.semibold))
                        .foregroundStyle(AppColours.primaryText)
                        .autocorrectionDisabled(true)
                        .onChange(of: vm.setTitle) { _, _ in vm.markDirty() }

                    VStack(alignment: .leading, spacing: 8)
                    {
                        infoRow(label: "Created on", value: "February 06, 2025")
                        infoRow(label: "Number of Flashcards", value: "\(vm.cardCount)")
                        infoRow(label: "Difficulty Level", value: vm.difficultyLevelText)
                    }

                    VStack(alignment: .leading, spacing: 8)
                    {
                        Text("Play Counts")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(AppColours.primaryText)

                        HStack(spacing: 12)
                        {
                            gameModeStatView(mode: "Flashcard", count: vm.gameModePlayCounts["Flashcard"] ?? 0, icon: "square.on.square")
                            gameModeStatView(mode: "Quiz", count: vm.gameModePlayCounts["Quiz"] ?? 0, icon: "questionmark.circle")
                            gameModeStatView(mode: "Blocks", count: vm.gameModePlayCounts["Blocks"] ?? 0, icon: "cube")
                            gameModeStatView(mode: "Memory Ladder", count: vm.gameModePlayCounts["Memory Ladder"] ?? 0, icon: "brain.head.profile")
                            gameModeStatView(mode: "Tic Tac Toe", count: vm.gameModePlayCounts["Tic Tac Toe"] ?? 0, icon: "grid")
                        }
                    }
                    .padding(16)
                    .background(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).fill(.ultraThinMaterial))
                    .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).stroke(AppColours.borderColor, lineWidth: 1))
                }
                .padding(16)
                .frame(width: (geometry.size.width - 24) / 2, alignment: .topLeading)
                .background(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).fill(.ultraThinMaterial))
                .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).stroke(AppColours.borderColor, lineWidth: 1))

                VStack(spacing: 16)
                {
                    VStack(alignment: .leading, spacing: 8)
                    {
                        Text("Game modes")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(AppColours.primaryText)

                        WrapHStack(spacing: 8, lineSpacing: 8)
                        {
                            GlassPillButton(title: "Flashcard", systemImage: "square.on.square") { vm.startGameMode("Flashcard") }
                            GlassPillButton(title: "Quiz", systemImage: "questionmark.circle") { vm.startGameMode("Quiz") }
                            GlassPillButton(title: "Blocks", systemImage: "cube") { vm.startGameMode("Blocks") }
                            GlassPillButton(title: "Memory Ladder", systemImage: "brain.head.profile") { vm.startGameMode("Memory Ladder") }
                            GlassPillButton(title: "Tic Tac Toe", systemImage: "grid") { vm.startGameMode("Tic Tac Toe") }
                        }
                    }
                    .padding(16)
                    .background(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).fill(.ultraThinMaterial))
                    .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).stroke(AppColours.borderColor, lineWidth: 1))

                    VStack(alignment: .leading, spacing: 8)
                    {
                        HStack
                        {
                            Text("Actions")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(AppColours.primaryText)
                            Spacer()
                            Menu
                            {
                                Button("Export", systemImage: "arrow.up.doc") { vm.exportCurrentSet() }
                                Button("Combine", systemImage: "square.stack.3d.up") { vm.combineCurrentSet() }
                                Divider()
                                Button("Clear Game Data", systemImage: "trash", role: .destructive) { vm.showClearDataConfirmation = true }
                            } label:
                            {
                                Image(systemName: "line.3.horizontal")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(AppColours.primaryText)
                                    .frame(width: 32, height: 32)
                                    .background(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true).fill(AppColours.cardBackgroundLight))
                                    .overlay(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true).stroke(AppColours.borderColor, lineWidth: 1))
                                    .accessibilityLabel("More actions")
                            }
                            .menuStyle(.borderlessButton)
                        }

                        WrapHStack(spacing: 8, lineSpacing: 8)
                        {
                            GlassPillButton(title: "Save", systemImage: "square.and.arrow.down")
                            {
                                if vm.savedFileURL == nil
                                {
                                    vm.showSaveLocationSelector = true
                                    return
                                }
                                vm.saveSet()
                            }
                            .disabled(vm.validCards.isEmpty)

                            GlassPillButton(title: "Import", systemImage: "square.and.arrow.down") { vm.showImportSheet = true }
                            GlowingPillButton(title: "Generate", systemImage: "sparkles") { vm.showGenerateSheet = true }
                        }
                        .padding(.bottom, 8)
                    }
                    .padding(16)
                    .background(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).fill(.ultraThinMaterial))
                    .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).stroke(AppColours.borderColor, lineWidth: 1))
                }
            }
        }
        .frame(height: 280)
    }

    private func infoRow(label: String, value: String) -> some SwiftUI.View
    {
        HStack(alignment: .firstTextBaseline, spacing: 8)
        {
            Text("\(label):")
                .font(.subheadline)
                .foregroundStyle(AppColours.textOpacity80)
            Text(value)
                .font(.body.weight(.medium))
                .foregroundStyle(AppColours.primaryText)
        }
        .accessibilityElement(children: .combine)
    }

    private func gameModeStatView(mode: String, count: Int, icon: String) -> some SwiftUI.View
    {
        VStack(spacing: 4)
        {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(AppColours.primaryText)
            Text("\(count)")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppColours.primaryText)
            Text(mode)
                .font(.system(size: 10))
                .foregroundStyle(AppColours.textOpacity70)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - model for a card draft

public struct CardDraft: Identifiable, Hashable
{
    public let id = UUID()
    var term: AttributedString
    var definition: AttributedString
    var termMediaPath: String? = nil
    var definitionMediaPath: String? = nil
    var stagedTermSourceURL: URL? = nil
    var stagedDefSourceURL: URL? = nil
}


// MARK: - row for editing a card draft

private struct CardDraftRow: SwiftUI.View
{
    @SwiftUI.Binding var term: AttributedString
    @SwiftUI.Binding var definition: AttributedString
    @SwiftUI.Binding var termMediaPath: String?
    @SwiftUI.Binding var defMediaPath: String?
    @SwiftUI.Binding var termStagedURL: URL?
    @SwiftUI.Binding var defStagedURL: URL?

    let onDelete: () -> Void
    let canDelete: Bool
    let dragID: UUID

    let boldActionTrigger: Int
    let italicActionTrigger: Int
    let underlineActionTrigger: Int
    let strikethroughActionTrigger: Int
    let highlightActionTrigger: Int
    let highlightColor: Color
    let textColorActionTrigger: Int
    let textColor: Color
    let subscriptActionTrigger: Int
    let superscriptActionTrigger: Int

    var onChanged: (() -> Void)? = nil
    var onAutoAdd: (() -> Void)? = nil
    var isLastCard: Bool = false
    let isBlank: (AttributedString) -> Bool

    @FocusState private var focused: Field?
    private enum Field { case term, def }

    @State private var termSelection = AttributedTextSelection()
    @State private var defSelection = AttributedTextSelection()
    @State private var isHoveringTermMedia: Bool = false
    @State private var isHoveringDefMedia: Bool = false

    var body: some SwiftUI.View
    {
        let termPreviewPath: String? = termStagedURL?.path ?? termMediaPath
        let defPreviewPath: String? = defStagedURL?.path ?? defMediaPath

        HStack(spacing: 0)
        {
            VStack(alignment: .leading, spacing: 8)
            {
                Text("enter term here")
                    .font(.caption)
                    .foregroundStyle(AppColours.textOpacity60)

                TextEditor(text: $term, selection: $termSelection)
                    .frame(minHeight: 28)
                    .font(.system(size: 18))
                    .foregroundStyle(AppColours.primaryText)
                    .focused($focused, equals: .term)
                    .onChange(of: term)
                    { _, newValue in
                        onChanged?()
                        if isLastCard && !isBlank(newValue)
                        {
                            onAutoAdd?()
                        }
                    }
            }
            .padding(16)

            ZStack(alignment: .topTrailing)
            {
                DashedAttachmentBox(onTap: { openMediaPicker(for: "term") }, imagePath: termPreviewPath)
                    .frame(width: 92, height: 64)
                    .id(termPreviewPath ?? "")

                if termPreviewPath != nil
                {
                    mediaDeleteButton(action: { removeMedia(for: "term") })
                        .opacity(isHoveringTermMedia ? 1.0 : 0.0)
                        .animation(.easeInOut(duration: 0.15), value: isHoveringTermMedia)
                        .allowsHitTesting(isHoveringTermMedia)
                        .padding(4)
                }
            }
            .onHover { isHoveringTermMedia = $0 }
            .padding(.horizontal, 12)

            Divider()
                .overlay(AppColours.dividerColor)
                .frame(height: 72)

            VStack(alignment: .leading, spacing: 8)
            {
                Text("enter definition here")
                    .font(.caption)
                    .foregroundStyle(AppColours.textOpacity60)

                TextEditor(text: $definition, selection: $defSelection)
                    .frame(minHeight: 28)
                    .font(.system(size: 18))
                    .foregroundStyle(AppColours.primaryText)
                    .focused($focused, equals: .def)
                    .onChange(of: definition)
                    { _, newValue in
                        onChanged?()
                        if isLastCard && !isBlank(newValue)
                        {
                            onAutoAdd?()
                        }
                    }
            }
            .padding(16)
            .onChange(of: boldActionTrigger)
            { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.toggleBold(text: &term, selection: &termSelection)
                case .def: FormattingToolbar.toggleBold(text: &definition, selection: &defSelection)
                default: break
                }
            }
            .onChange(of: italicActionTrigger)
            { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.toggleItalic(text: &term, selection: &termSelection)
                case .def: FormattingToolbar.toggleItalic(text: &definition, selection: &defSelection)
                default: break
                }
            }
            .onChange(of: underlineActionTrigger)
            { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.toggleUnderline(text: &term, selection: &termSelection)
                case .def: FormattingToolbar.toggleUnderline(text: &definition, selection: &defSelection)
                default: break
                }
            }
            .onChange(of: strikethroughActionTrigger)
            { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.toggleStrikethrough(text: &term, selection: &termSelection)
                case .def: FormattingToolbar.toggleStrikethrough(text: &definition, selection: &defSelection)
                default: break
                }
            }
            .onChange(of: highlightActionTrigger)
            { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.applyHighlight(text: &term, selection: &termSelection, color: highlightColor)
                case .def: FormattingToolbar.applyHighlight(text: &definition, selection: &defSelection, color: highlightColor)
                default: break
                }
            }
            .onChange(of: textColorActionTrigger)
            { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.applyTextColor(text: &term, selection: &termSelection, color: textColor)
                case .def: FormattingToolbar.applyTextColor(text: &definition, selection: &defSelection, color: textColor)
                default: break
                }
            }
            .onChange(of: subscriptActionTrigger)
            { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.toggleSubscript(text: &term, selection: &termSelection)
                case .def: FormattingToolbar.toggleSubscript(text: &definition, selection: &defSelection)
                default: break
                }
            }
            .onChange(of: superscriptActionTrigger)
            { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.toggleSuperscript(text: &term, selection: &termSelection)
                case .def: FormattingToolbar.toggleSuperscript(text: &definition, selection: &defSelection)
                default: break
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 8)
            {
                ZStack(alignment: .topTrailing)
                {
                    DashedAttachmentBox(onTap: { openMediaPicker(for: "definition") }, imagePath: defPreviewPath)
                        .frame(width: 96, height: 64)
                        .id(defPreviewPath ?? "")

                    if defPreviewPath != nil
                    {
                        mediaDeleteButton(action: { removeMedia(for: "definition") })
                            .opacity(isHoveringDefMedia ? 1.0 : 0.0)
                            .animation(.easeInOut(duration: 0.15), value: isHoveringDefMedia)
                            .allowsHitTesting(isHoveringDefMedia)
                            .padding(4)
                    }
                }
                .onHover { isHoveringDefMedia = $0 }

                VStack(spacing: 8)
                {
                    Button(action: onDelete)
                    {
                        Image(systemName: "trash")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppColours.textOpacity85)
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                    .disabled(!canDelete)

                    Button(action:
                    {
                        let _tmp = term
                        term = definition
                        definition = _tmp

                        let _tmpMediaPath = termMediaPath
                        termMediaPath = defMediaPath
                        defMediaPath = _tmpMediaPath

                        let _tmpStagedURL = termStagedURL
                        termStagedURL = defStagedURL
                        defStagedURL = _tmpStagedURL

                        onChanged?()
                    })
                    {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppColours.textOpacity85)
                            .frame(width: 36, height: 36)
                            .accessibilityLabel("Swap term and definition")
                    }
                    .buttonStyle(.plain)

                    Button(action: {})
                    {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppColours.textOpacity85)
                            .frame(width: 36, height: 36)
                            .accessibilityLabel("Reorder")
                    }
                    .buttonStyle(.plain)
                    .onDrag { NSItemProvider(object: NSString(string: dragID.uuidString)) }
                }
            }
            .padding(.trailing, 16)
        }
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
        .background(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).fill(.ultraThinMaterial))
        .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).stroke(AppColours.borderColor, lineWidth: 1))
    }

    private func openMediaPicker(for whereToAttach: String)
    {
        let _box = NSOpenPanel()
        _box.canChooseFiles = true
        _box.canChooseDirectories = false
        _box.allowsMultipleSelection = false

        if #available(macOS 12.0, *)
        {
            _box.allowedContentTypes = [UTType.image, UTType.audio, UTType.movie] //OBJECTIVE FC-4.2, FC-4.3
        }
        else
        {
            _box.allowedFileTypes = ["png", "jpg", "jpeg", "gif", "heic", "mp3", "m4a", "wav", "aiff", "mp4", "mov", "m4v"]
        }

        _box.title = "Choose a media file for the \(whereToAttach)"
        _box.begin
        { response in
            if response == .OK, let picked = _box.url
            {
                if validatePickedFile(picked)
                {
                    DispatchQueue.main.async
                    {
                        if whereToAttach == "term"
                        {
                            termStagedURL = picked
                            termMediaPath = nil
                            onChanged?()
                        }
                        else
                        {
                            defStagedURL = picked
                            defMediaPath = nil
                            onChanged?()
                        }
                    }
                }
            }
        }
    }

    private func validatePickedFile(_ url: URL) -> Bool
    {
        let _ext = url.pathExtension.lowercased()
        let _imageExtensions: Set<String> = ["png", "jpg", "jpeg", "gif", "heic", "heif"]
        let _audioExtensions: Set<String> = ["mp3", "m4a", "wav", "aiff"]
        let _videoExtensions: Set<String> = ["mp4", "mov", "m4v"]

        let _kind: String
        if _imageExtensions.contains(_ext) { _kind = "image" }
        else if _audioExtensions.contains(_ext) { _kind = "audio" }
        else if _videoExtensions.contains(_ext) { _kind = "video" }
        else { _kind = "unknown" }
        
        // so the size of the file they upload isnt too large
        let _maxImageSize = 10 * 1024 * 1024
        let _maxAudioSize = 20 * 1024 * 1024
        let _maxVideoSize = 100 * 1024 * 1024

        var _fileSize = 0
        do
        {
            if let _size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize
            {
                _fileSize = _size
            }
        }
        catch
        {
        }

        if _kind == "image" && _fileSize > _maxImageSize
        {
            showAlert("That image is too big (max 10 MB).")
            return false
        }
        if _kind == "audio" && _fileSize > _maxAudioSize
        {
            showAlert("That audio file is too big (max 20 MB).")
            return false
        }
        if _kind == "video" && _fileSize > _maxVideoSize
        {
            showAlert("That video is too big (max 100 MB).")
            return false
        }
        if _kind == "unknown"
        {
            showAlert("Unsupported file type.")
            return false
        }

        return true
    }

    private func showAlert(_ message: String)
    {
        DispatchQueue.main.async
        {
            let _alert = NSAlert()
            _alert.messageText = message
            _alert.runModal()
        }
    }

    private func mediaDeleteButton(action: @escaping () -> Void) -> some SwiftUI.View
    {
        Button(action: action)
        {
            Image(systemName: "trash")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppColours.primaryText)
                .frame(width: 22, height: 22)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                        .fill(AppColours.cardBackgroundLight)
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                .stroke(AppColours.borderColor, lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
        .help("Remove media")
    }

    private func removeMedia(for whereToAttach: String)
    {
        if whereToAttach == "term"
        {
            if let _staged = termStagedURL
            {
                let _path = _staged.path
                if MediaStore.isUnderStaging(_path) || MediaStore.isUnderAppMedia(_path)
                {
                    MediaStore.deleteFileIfExists(atPath: _path)
                }
                termStagedURL = nil
            }

            if let _path = termMediaPath, MediaStore.isUnderAppMedia(_path)
            {
                MediaStore.deleteFileIfExists(atPath: _path)
            }
            termMediaPath = nil
        }
        else
        {
            if let _staged = defStagedURL
            {
                let _path = _staged.path
                if MediaStore.isUnderStaging(_path) || MediaStore.isUnderAppMedia(_path)
                {
                    MediaStore.deleteFileIfExists(atPath: _path)
                }
                defStagedURL = nil
            }

            if let _path = defMediaPath, MediaStore.isUnderAppMedia(_path)
            {
                MediaStore.deleteFileIfExists(atPath: _path)
            }
            defMediaPath = nil
        }

        onChanged?()
    }
}


// MARK: - dashed box for attachments

private struct DashedAttachmentBox: SwiftUI.View
{
    var onTap: (() -> Void)? = nil
    var imagePath: String? = nil

    @State private var videoThumbnail: NSImage? = nil
    @State private var isLoadingVideo: Bool = false

    private var loadedImage: NSImage?
    {
        guard let _path = imagePath, !_path.isEmpty else { return nil }

        let _fileURL = URL(fileURLWithPath: _path)
        let _fileExtension = _fileURL.pathExtension.lowercased()
        let _imageExtensions = ["png", "jpg", "jpeg", "gif", "heic", "heif"]

        if _imageExtensions.contains(_fileExtension) {return NSImage(contentsOfFile: _path)}

        return nil
    }

    private var isVideoFile: Bool
    {
        guard let _path = imagePath, !_path.isEmpty else { return false }
        let _fileURL = URL(fileURLWithPath: _path)
        let _fileExtension = _fileURL.pathExtension.lowercased()
        let _videoExtensions = ["mp4", "mov", "m4v"]
        return _videoExtensions.contains(_fileExtension)
    }

    private var isAudioFile: Bool
    {
        guard let _path = imagePath, !_path.isEmpty else { return false }
        let _fileURL = URL(fileURLWithPath: _path)
        let _fileExtension = _fileURL.pathExtension.lowercased()
        let _audioExtensions = ["mp3", "m4a", "wav", "aiff"]
        return _audioExtensions.contains(_fileExtension)
    }

    private var audioLabel: String
    {
        guard let _path = imagePath, !_path.isEmpty else { return "audio" }

        let _fileURL = URL(fileURLWithPath: _path)
        let _name = _fileURL.deletingPathExtension().lastPathComponent

        if _name.isEmpty { return "audio" }
        return _name
    }

    @ViewBuilder
    var body: some SwiftUI.View
    {
        Group
        {
            if isLoadingVideo
            {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(AppColours.textOpacity60)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            else if let _path = imagePath, !_path.isEmpty, let _image = loadedImage ?? videoThumbnail
            {
                ZStack
                {
                    Image(nsImage: _image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipShape(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true))
                }
            }
            else if isVideoFile
            {
                ZStack
                {
                    Rectangle()
                        .fill(AppColours.cardBackgroundLight)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipShape(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true))

                    Image(systemName: "play.rectangle")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(AppColours.textOpacity60)
                }
                .onAppear { loadVideoThumbnailIfNeeded() }
            }
            else if isAudioFile
            {
                ZStack
                {
                    Rectangle()
                        .fill(AppColours.cardBackgroundLight)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipShape(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true))

                    VStack(spacing: 6)
                    {
                        Image(systemName: "waveform")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(AppColours.textOpacity75)

                        Text(audioLabel)
                            .font(.caption2)
                            .foregroundStyle(AppColours.textOpacity70)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .frame(maxWidth: 80)
                    }
                }
            }
            else
            {
                Button(action: { onTap?() })
                {
                    ZStack
                    {
                        Rectangle()
                            .fill(AppColours.cardBackgroundLight)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .clipShape(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true))

                        Image(systemName: "plus")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(AppColours.textOpacity60)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .onChange(of: imagePath)
        { _, newPath in
            videoThumbnail = nil
            isLoadingVideo = false

            if let _path = newPath, !_path.isEmpty
            {
                let _url = URL(fileURLWithPath: _path)
                let _extension = _url.pathExtension.lowercased()
                let _videoExtensions = ["mp4", "mov", "m4v"]

                if _videoExtensions.contains(_extension)
                {
                    loadVideoThumbnailIfNeeded()
                }
            }
        }
    }

    private func loadVideoThumbnailIfNeeded()
    {
        guard videoThumbnail == nil, !isLoadingVideo, let path = imagePath else { return }

        DispatchQueue.main.async { isLoadingVideo = true }

        let _asset = AVURLAsset(url: URL(fileURLWithPath: path))
        let _generator = AVAssetImageGenerator(asset: _asset)
        _generator.appliesPreferredTrackTransform = true

        let _time = CMTime(seconds: 0.5, preferredTimescale: 600)
        _generator.generateCGImagesAsynchronously(forTimes: [NSValue(time: _time)])
        { _, cgImage, _, _, _ in
            DispatchQueue.main.async
            {
                if let _cgImage = cgImage
                {
                    videoThumbnail = NSImage(cgImage: _cgImage, size: .zero)
                }
                isLoadingVideo = false
            }
        }
    }
}


// MARK: - pill buttons

private struct PillButtonStyle: ButtonStyle
{
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some SwiftUI.View
    {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : (isHovered ? 1.02 : 1.0))
            .brightness(isHovered ? 0.05 : 0.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isHovered)
            .onHover { hovering in isHovered = hovering }
    }
}

private struct GlassPillButton: SwiftUI.View
{
    var title: String
    var systemImage: String
    var action: () -> Void

    var body: some SwiftUI.View
    {
        Button(action: action)
        {
            HStack(spacing: 8)
            {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(AppColours.primaryText)
            .padding(.vertical, 10)
            .padding(.horizontal, 16)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                    .fill(AppColours.cardBackgroundLight)
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                            .stroke(AppColours.borderColor, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(PillButtonStyle())
    }
}


private struct GlowingPillButtonStyle: ButtonStyle
{
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some SwiftUI.View
    {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : (isHovered ? 1.02 : 1.0))
            .brightness(isHovered ? 0.05 : 0.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isHovered)
            .onHover { hovering in isHovered = hovering }
    }
}

private struct GlowingPillButton: SwiftUI.View
{
    var title: String
    var systemImage: String = "sparkles"
    var action: () -> Void = {}
    @State private var phase: Double = 0

    var body: some SwiftUI.View
    {
        Button(action: action)
        {
            HStack(spacing: 8)
            {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(AppColours.primaryText)
            .padding(.vertical, 10)
            .padding(.horizontal, 16)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .fill(AppColours.cardBackgroundLight)
                    .background(.ultraThinMaterial.opacity(0.08))
            )
            .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true) .stroke( AngularGradient( gradient: Gradient(colors: [ Color.accentColor, Color.blue, Color.purple, Color.pink, Color.accentColor ]), center: .center, angle: .degrees(phase)), lineWidth: 2.5
                    )
                    .blur(radius: 6)
                    .opacity(0.85)
            )
            .overlay(ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true) .stroke( AngularGradient( gradient: Gradient(colors: [ Color.accentColor.opacity(0.95), Color.blue.opacity(0.95), Color.purple.opacity(0.95), Color.pink.opacity(0.95), Color.accentColor.opacity(0.95) ]), center: .center, angle: .degrees(phase)), lineWidth: 1.2
                    )
            )
            .shadow(color: Color.accentColor.opacity(0.35), radius: 10, x: 0, y: 4)
        }
        .buttonStyle(GlowingPillButtonStyle())
        .onAppear
        {
            withAnimation(.linear(duration: 4).repeatForever(autoreverses: false))
            {
                phase = 360
            }
        }
    }
}


// MARK: - wrap layout

private struct WrapHStack<Content: SwiftUI.View>: SwiftUI.View
{
    let spacing: CGFloat
    let lineSpacing: CGFloat
    @ViewBuilder let content: Content

    init(spacing: CGFloat = 8, lineSpacing: CGFloat = 8, @ViewBuilder content: () -> Content)
    {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
        self.content = content()
    }

    var body: some SwiftUI.View
    {
        FlowLayout(spacing: spacing, lineSpacing: lineSpacing)
        {
            content
        }
    }
}


private struct FlowLayout: Layout
{
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    init(spacing: CGFloat = 8, lineSpacing: CGFloat = 8)
    {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize
    {
        let _maxWidth = proposal.width ?? .infinity
        var _x: CGFloat = 0
        var _y: CGFloat = 0
        var _lineHeight: CGFloat = 0

        for _subview in subviews
        {
            let _size = _subview.sizeThatFits(.unspecified)
            if _x > 0 && _x + _size.width > _maxWidth
            {
                _x = 0
                _y += _lineHeight + lineSpacing
                _lineHeight = 0
            }
            _x += _size.width + (_x > 0 ? spacing : 0)
            _lineHeight = max(_lineHeight, _size.height)
        }

        _y += _lineHeight
        return CGSize(width: _maxWidth.isFinite ? _maxWidth : _x, height: _y)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ())
    {
        var _x = bounds.minX
        var _y = bounds.minY
        var _lineHeight: CGFloat = 0

        for _subview in subviews
        {
            let _size = _subview.sizeThatFits(.unspecified)
            if _x > bounds.minX && _x + _size.width > bounds.maxX
            {
                _x = bounds.minX
                _y += _lineHeight + lineSpacing
                _lineHeight = 0
            }

            let _proposed = ProposedViewSize(width: _size.width, height: _size.height)
            _subview.place(at: CGPoint(x: _x, y: _y), proposal: _proposed)

            _x += _size.width + spacing
            _lineHeight = max(_lineHeight, _size.height)
        }
    }
}
