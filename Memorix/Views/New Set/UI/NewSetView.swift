import SwiftUI
import UniformTypeIdentifiers
import AppKit
import AVFoundation

struct NewSetView: SwiftUI.View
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

    var body: some SwiftUI.View
    {
        ZStack(alignment: .topLeading)
        {
            AppColors.background.ignoresSafeArea()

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
            ImportCardsSheet(isPresented: $vm.showImportSheet)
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
                    .foregroundStyle(Color.white)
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
            FormattingToolbar(
                boldActionTick: $vm.boldActionTick,
                italicActionTick: $vm.italicActionTick,
                underlineActionTick: $vm.underlineActionTick,
                strikeActionTick: $vm.strikeActionTick,
                highlightActionTick: $vm.highlightActionTick,
                selectedHighlightColor: $vm.selectedHighlightColor,
                textColorActionTick: $vm.textColorActionTick,
                selectedTextColor: $vm.selectedTextColor,
                subscriptActionTick: $vm.subscriptActionTick,
                superscriptActionTick: $vm.superscriptActionTick
            )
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
                    CardDraftRow(
                        term: $vm.drafts[index].term,
                        definition: $vm.drafts[index].definition,
                        termMediaPath: $vm.drafts[index].termMediaPath,
                        defMediaPath: $vm.drafts[index].definitionMediaPath,
                        termStagedURL: $vm.drafts[index].stagedTermSourceURL,
                        defStagedURL: $vm.drafts[index].stagedDefSourceURL,
                        onDelete: { vm.deleteDraft(at: index) },
                        canDelete: vm.drafts.count > 3,
                        dragID: vm.drafts[index].id,
                        boldActionTrigger: vm.boldActionTick,
                        italicActionTrigger: vm.italicActionTick,
                        underlineActionTrigger: vm.underlineActionTick,
                        strikethroughActionTrigger: vm.strikeActionTick,
                        highlightActionTrigger: vm.highlightActionTick,
                        highlightColor: vm.selectedHighlightColor,
                        textColorActionTrigger: vm.textColorActionTick,
                        textColor: vm.selectedTextColor,
                        subscriptActionTrigger: vm.subscriptActionTick,
                        superscriptActionTrigger: vm.superscriptActionTick,
                        onChanged: { vm.markDirty() },
                        onAutoAdd: index == vm.drafts.count - 1 ? { vm.autoAddIfNeeded() } : nil,
                        isLastCard: index == vm.drafts.count - 1,
                        isBlank: vm.isBlank
                    )
                    .onDrop(of: [UTType.plainText], isTargeted: nil)
                    { providers in
                        vm.handleDrop(providers: providers, targetIndex: index)
                    }
                }

                Button(action: { vm.addDraft() })
                {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(AppColors.primaryText)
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
                    .foregroundStyle(AppColors.primaryText)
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
                        .foregroundStyle(AppColors.primaryText)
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
                            .foregroundStyle(AppColors.primaryText)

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
                    .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).stroke(AppColors.borderColor, lineWidth: 1))
                }
                .padding(16)
                .frame(width: (geometry.size.width - 24) / 2, alignment: .topLeading)
                .background(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).fill(.ultraThinMaterial))
                .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).stroke(AppColors.borderColor, lineWidth: 1))

                VStack(spacing: 16)
                {
                    VStack(alignment: .leading, spacing: 8)
                    {
                        Text("Game modes")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(AppColors.primaryText)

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
                    .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).stroke(AppColors.borderColor, lineWidth: 1))

                    VStack(alignment: .leading, spacing: 8)
                    {
                        HStack
                        {
                            Text("Actions")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(AppColors.primaryText)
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
                                    .foregroundStyle(AppColors.primaryText)
                                    .frame(width: 32, height: 32)
                                    .background(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true).fill(AppColors.cardBackgroundLight))
                                    .overlay(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true).stroke(AppColors.borderColor, lineWidth: 1))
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
                    .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).stroke(AppColors.borderColor, lineWidth: 1))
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
                .foregroundStyle(AppColors.textOpacity80)
            Text(value)
                .font(.body.weight(.medium))
                .foregroundStyle(AppColors.primaryText)
        }
        .accessibilityElement(children: .combine)
    }

    private func gameModeStatView(mode: String, count: Int, icon: String) -> some SwiftUI.View
    {
        VStack(spacing: 4)
        {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(AppColors.primaryText)
            Text("\(count)")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppColors.primaryText)
            Text(mode)
                .font(.system(size: 10))
                .foregroundStyle(AppColors.textOpacity70)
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
                    .foregroundStyle(AppColors.textOpacity60)

                TextEditor(text: $term, selection: $termSelection)
                    .frame(minHeight: 28)
                    .font(.system(size: 18))
                    .foregroundStyle(AppColors.primaryText)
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
                .overlay(AppColors.dividerColor)
                .frame(height: 72)

            VStack(alignment: .leading, spacing: 8)
            {
                Text("enter definition here")
                    .font(.caption)
                    .foregroundStyle(AppColors.textOpacity60)

                TextEditor(text: $definition, selection: $defSelection)
                    .frame(minHeight: 28)
                    .font(.system(size: 18))
                    .foregroundStyle(AppColors.primaryText)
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
                            .foregroundStyle(AppColors.textOpacity85)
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
                            .foregroundStyle(AppColors.textOpacity85)
                            .frame(width: 36, height: 36)
                            .accessibilityLabel("Swap term and definition")
                    }
                    .buttonStyle(.plain)

                    Button(action: {})
                    {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppColors.textOpacity85)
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
        .overlay(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true).stroke(AppColors.borderColor, lineWidth: 1))
    }

    private func openMediaPicker(for whereToAttach: String)
    {
        let box = NSOpenPanel()
        box.canChooseFiles = true
        box.canChooseDirectories = false
        box.allowsMultipleSelection = false

        if #available(macOS 12.0, *)
        {
            box.allowedContentTypes = [UTType.image, UTType.audio, UTType.movie]
        }
        else
        {
            box.allowedFileTypes = ["png", "jpg", "jpeg", "gif", "heic", "mp3", "m4a", "wav", "aiff", "mp4", "mov", "m4v"]
        }

        box.title = "Choose a media file for the \(whereToAttach)"
        box.begin
        { response in
            if response == .OK, let picked = box.url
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
        let ext = url.pathExtension.lowercased()
        let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "gif", "heic", "heif"]
        let audioExtensions: Set<String> = ["mp3", "m4a", "wav", "aiff"]
        let videoExtensions: Set<String> = ["mp4", "mov", "m4v"]

        let kind: String
        if imageExtensions.contains(ext) { kind = "image" }
        else if audioExtensions.contains(ext) { kind = "audio" }
        else if videoExtensions.contains(ext) { kind = "video" }
        else { kind = "unknown" }
        
        // so the size of the file they upload isnt too large
        let maxImageSize = 10 * 1024 * 1024
        let maxAudioSize = 20 * 1024 * 1024
        let maxVideoSize = 100 * 1024 * 1024

        var fileSize = 0
        do
        {
            if let _size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize
            {
                fileSize = _size
            }
        }
        catch
        {
        }

        if kind == "image" && fileSize > maxImageSize
        {
            showAlert("That image is too big (max 10 MB).")
            return false
        }
        if kind == "audio" && fileSize > maxAudioSize
        {
            showAlert("That audio file is too big (max 20 MB).")
            return false
        }
        if kind == "video" && fileSize > maxVideoSize
        {
            showAlert("That video is too big (max 100 MB).")
            return false
        }
        if kind == "unknown"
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
            let alert = NSAlert()
            alert.messageText = message
            alert.runModal()
        }
    }

    private func mediaDeleteButton(action: @escaping () -> Void) -> some SwiftUI.View
    {
        Button(action: action)
        {
            Image(systemName: "trash")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppColors.primaryText)
                .frame(width: 22, height: 22)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                        .fill(AppColors.cardBackgroundLight)
                        .overlay(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                .stroke(AppColors.borderColor, lineWidth: 1)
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
        guard let path = imagePath, !path.isEmpty else { return nil }

        let fileURL = URL(fileURLWithPath: path)
        let fileExtension = fileURL.pathExtension.lowercased()
        let imageExtensions = ["png", "jpg", "jpeg", "gif", "heic"]

        if imageExtensions.contains(fileExtension)
        {
            return NSImage(contentsOfFile: path)
        }

        return nil
    }

    private var isVideoFile: Bool
    {
        guard let path = imagePath, !path.isEmpty else { return false }
        let fileURL = URL(fileURLWithPath: path)
        let fileExtension = fileURL.pathExtension.lowercased()
        let videoExtensions = ["mp4", "mov", "m4v"]
        return videoExtensions.contains(fileExtension)
    }

    @ViewBuilder
    var body: some SwiftUI.View
    {
        if isLoadingVideo
        {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(AppColors.textOpacity60)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        else if let img = loadedImage ?? videoThumbnail
        {
            ZStack
            {
                Image(nsImage: img)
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
                    .fill(AppColors.cardBackgroundLight)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipShape(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true))

                Image(systemName: "play.rectangle")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(AppColors.textOpacity60)
            }
            .onAppear { loadVideoThumbnailIfNeeded() }
        }
        else
        {
            Button(action: { onTap?() })
            {
                ZStack
                {
                    Rectangle()
                        .fill(AppColors.cardBackgroundLight)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipShape(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true))

                    Image(systemName: "plus")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(AppColors.textOpacity60)
                }
            }
            .buttonStyle(.plain)
        }
    }

    private func loadVideoThumbnailIfNeeded()
    {
        guard videoThumbnail == nil, !isLoadingVideo, let path = imagePath else { return }

        DispatchQueue.main.async { isLoadingVideo = true }

        let asset = AVURLAsset(url: URL(fileURLWithPath: path))
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true

        let time = CMTime(seconds: 0.5, preferredTimescale: 600)
        generator.generateCGImagesAsynchronously(forTimes: [NSValue(time: time)])
        { _, cgImage, _, _, _ in
            DispatchQueue.main.async
            {
                if let cgImage
                {
                    videoThumbnail = NSImage(cgImage: cgImage, size: .zero)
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
            .foregroundStyle(AppColors.primaryText)
            .padding(.vertical, 10)
            .padding(.horizontal, 16)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                    .fill(AppColors.cardBackgroundLight)
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                            .stroke(AppColors.borderColor, lineWidth: 1)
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
            .foregroundStyle(AppColors.primaryText)
            .padding(.vertical, 10)
            .padding(.horizontal, 16)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .fill(AppColors.cardBackgroundLight)
                    .background(.ultraThinMaterial.opacity(0.08))
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: [
                                Color.accentColor,
                                Color.blue,
                                Color.purple,
                                Color.pink,
                                Color.accentColor
                            ]),
                            center: .center,
                            angle: .degrees(phase)
                        ),
                        lineWidth: 2.5
                    )
                    .blur(radius: 6)
                    .opacity(0.85)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: [
                                Color.accentColor.opacity(0.95),
                                Color.blue.opacity(0.95),
                                Color.purple.opacity(0.95),
                                Color.pink.opacity(0.95),
                                Color.accentColor.opacity(0.95)
                            ]),
                            center: .center,
                            angle: .degrees(phase)
                        ),
                        lineWidth: 1.2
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
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0

        for subview in subviews
        {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth
            {
                x = 0
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            x += size.width + (x > 0 ? spacing : 0)
            lineHeight = max(lineHeight, size.height)
        }

        y += lineHeight
        return CGSize(width: maxWidth.isFinite ? maxWidth : x, height: y)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ())
    {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews
        {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX
            {
                x = bounds.minX
                y += lineHeight + lineSpacing
                lineHeight = 0
            }

            let proposed = ProposedViewSize(width: size.width, height: size.height)
            subview.place(at: CGPoint(x: x, y: y), proposal: proposed)

            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}
