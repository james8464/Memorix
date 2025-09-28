import SwiftUI
import Foundation
import SQLite3
import UniformTypeIdentifiers

struct NewCardsView: View {
    /// Optional back action; when provided the view will call this instead of dismissing the window.
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    // MARK: - Draft State (UI only)
    @State private var query: String = ""
    @State private var drafts: [CardDraft] = [
        .init(term: AttributedString(""), definition: AttributedString("")),
        .init(term: AttributedString(""), definition: AttributedString("")),
        .init(term: AttributedString(""), definition: AttributedString(""))
    ]

    @State private var setTitle: String = "Untitled Set"
    @State private var showSaveSuccess: Bool = false
    @State private var showSaveError: Bool = false
    @State private var saveMessage: String = ""
    @State private var draftFileURL: URL? = nil
    @State private var savedFileURL: URL? = nil
    @State private var boldActionTick: Int = 0
    @State private var italicActionTick: Int = 0
    @State private var underlineActionTick: Int = 0
    @State private var strikeActionTick: Int = 0
    @State private var highlightActionTick: Int = 0
    @State private var selectedHighlightColor: Color = .yellow
    @State private var textColorActionTick: Int = 0
    @State private var selectedTextColor: Color = .red

    @State private var subscriptActionTick: Int = 0
    @State private var superscriptActionTick: Int = 0

    private var validCards: [CardDraft] {
        drafts.filter { !isBlank($0.term) && !isBlank($0.definition) }
    }
    
    private var cardsToPersist: [CardDraft] {
        // Persist any card that has content on at least one side
        drafts.filter { !(isBlank($0.term) && isBlank($0.definition)) }
    }

    private var cardCount: Int { validCards.count }

    var body: some View {
        ZStack {
            AppColors.background
                .ignoresSafeArea()

            HStack(alignment: .top, spacing: 16) {
                // Formatting toolbar (UI only)
                FormattingToolbar(
                    boldActionTick: $boldActionTick,
                    italicActionTick: $italicActionTick,
                    underlineActionTick: $underlineActionTick,
                    strikeActionTick: $strikeActionTick,
                    highlightActionTick: $highlightActionTick,
                    selectedHighlightColor: $selectedHighlightColor,
                    textColorActionTick: $textColorActionTick,
                    selectedTextColor: $selectedTextColor,
                    subscriptActionTick: $subscriptActionTick,
                    superscriptActionTick: $superscriptActionTick
                )
                .frame(width: 56)
                .padding(.top, 12)

                // Main content
                VStack(alignment: .leading, spacing: 18) {
                    topBar
                        .padding(.top, 4)

                    headerRow

                    // Draft rows (scrollable area)
                    ScrollView(.vertical) {
                        VStack(spacing: 12) {
                            ForEach(drafts.indices, id: \.self) { index in
                                CardDraftRow(
                                    term: $drafts[index].term,
                                    definition: $drafts[index].definition,
                                    onDelete: { deleteDraft(at: index) },
                                    canDelete: drafts.count > 3,
                                    dragID: drafts[index].id,
                                    boldActionTrigger: boldActionTick,
                                    italicActionTrigger: italicActionTick,
                                    underlineActionTrigger: underlineActionTick,
                                    strikethroughActionTrigger: strikeActionTick,
                                    highlightActionTrigger: highlightActionTick,
                                    highlightColor: selectedHighlightColor
                                    ,
                                    textColorActionTrigger: textColorActionTick,
                                    textColor: selectedTextColor
                                    ,
                                    subscriptActionTrigger: subscriptActionTick,
                                    superscriptActionTrigger: superscriptActionTick
                                )
                                .onDrop(of: [UTType.plainText], isTargeted: nil) { providers in
                                    handleDrop(providers: providers, targetIndex: index)
                                }
                            }

                            Button(action: { addDraft() }) {
                                Image(systemName: "plus")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(Color.white)
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain)
                            .background(
                                Circle()
                                    .fill(Color.clear)
                                    .glassEffect(.regular, in: .circle)
                            )
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
                            )
                            .accessibilityLabel("Add flashcard")

                            Spacer(minLength: 8)
                        }
                        .padding(.top, 4)
                        .frame(maxWidth: .infinity, alignment: .top)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
            .padding(.horizontal, 8)
            .alert("Saved", isPresented: $showSaveSuccess) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveMessage.isEmpty ? "Your flashcard set has been saved." : saveMessage)
            }
            .alert("Save Failed", isPresented: $showSaveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveMessage.isEmpty ? "An unknown error occurred while saving." : saveMessage)
            }
            .onAppear {
                initializeDraftIfNeeded()
            }
        }
    }

    // MARK: - Components

    private var topBar: some View {
        HStack(spacing: 12) {
            // Back chevron (navigates back to All Decks when provided, otherwise dismisses)
            Button(action: {
                if let onBack = onBack {
                    onBack()
                } else {
                    dismiss()
                }
            }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            SearchField(query: $query, placeholder: "Search flashcards, notes, and study materials")
                .frame(maxWidth: 480)

            Spacer()

            GlassPillButton(title: "New set", systemImage: "plus") {
                newSet()
            }
        }
    }

    private var headerRow: some View {
        HStack(alignment: .top, spacing: 16) {
            // Deck info card
            VStack(alignment: .leading, spacing: 12) {
                TextField("Untitled Set", text: $setTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)
                    .autocorrectionDisabled(true)

                VStack(alignment: .leading, spacing: 6) {
                    infoRow(label: "Created on", value: "February 06, 2025")
                    infoRow(label: "Number of Flashcards", value: "\(cardCount)")
                    infoRow(label: "Difficulty Level", value: "Easy")
                }

                DashedAttachmentBox()
                    .frame(height: 110)
                    .padding(.top, 6)
            }
            .padding(16)
            .frame(width: 520, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 20))
                    .shadow(color: Color.black.opacity(0.25), radius: 20, x: 0, y: 12)
            )

            // tiles at the top-right of the screen
            VStack(spacing: 16) {
                // game modes tile
                VStack(alignment: .leading, spacing: 8) {
                    Text("Game modes")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)

                    WrapHStack(spacing: 10, lineSpacing: 10) {
                        GlassPillButton(title: "Flashcard", systemImage: "square.on.square") {}
                        GlassPillButton(title: "Quiz", systemImage: "questionmark.circle") {}
                        GlassPillButton(title: "Blocks", systemImage: "cube") {}
                        GlassPillButton(title: "Memory Maze", systemImage: "brain.head.profile") {}
                        GlassPillButton(title: "Host", systemImage: "person.wave.2") {}
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.clear)
                        .glassEffect(.regular, in: .rect(cornerRadius: 20))
                        .shadow(color: Color.black.opacity(0.25), radius: 20, x: 0, y: 12)
                )

                // actions tile
                VStack(alignment: .leading, spacing: 8) {
                    Text("Actions")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)

                    WrapHStack(spacing: 10, lineSpacing: 10) {
                        GlassPillButton(title: "Save", systemImage: "square.and.arrow.down") {
                            saveSet()
                        }
                        .disabled(validCards.isEmpty)
                        GlassPillButton(title: "Share", systemImage: "square.and.arrow.up") { NewCardsActions.shareSet() }
                        GlassPillButton(title: "Print", systemImage: "printer") { NewCardsActions.printSet() }
                        GlassPillButton(title: "Export", systemImage: "arrow.up.doc") { NewCardsActions.exportSet() }
                        GlassPillButton(title: "Combine", systemImage: "square.stack.3d.up") { NewCardsActions.combineSets() }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.clear)
                        .glassEffect(.regular, in: .rect(cornerRadius: 20))
                        .shadow(color: Color.black.opacity(0.25), radius: 20, x: 0, y: 12)
                )
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(label):")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.85))
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Saving
    private func saveSet() {
        guard let username = UserSession.currentUsername else {
            saveMessage = "You must be signed in to save a flashcard set."
            showSaveError = true
            return
        }

        do {
            // Ensure a draft file exists and write current payload into it
            initializeDraftIfNeeded()
            guard let draftURL = draftFileURL else { throw NSError(domain: "NewCardsView", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unable to create draft file"]) }

            let desiredName = sanitizedSetName(setTitle)
            let draftData = try buildPayloadData(name: desiredName, cards: cardsToPersist)
            try draftData.write(to: draftURL, options: [.atomic])

            // Delegate the rest to the actions helper
            let message = try NewCardsActions.saveSet(
                draftURL: draftURL,
                desiredName: desiredName,
                username: username,
                savedFileURL: &savedFileURL,
                setTitle: &setTitle
            )
            saveMessage = message
            showSaveSuccess = true
        } catch {
            saveMessage = error.localizedDescription
            showSaveError = true
        }
    }

    private func initializeDraftIfNeeded() {
        if draftFileURL != nil { return }
        do {
            let draftsFolder = try ensureDraftsFolder()
            let newURL = draftsFolder.appendingPathComponent(UUID().uuidString).appendingPathExtension("json")
            let data = try buildPayloadData(name: sanitizedSetName(setTitle), cards: cardsToPersist)
            try data.write(to: newURL, options: [.atomic])
            draftFileURL = newURL
        } catch {
            // Swallow draft init errors; saving will surface errors if needed
        }
    }

    private func ensureDraftsFolder() throws -> URL {
        _ = try DatabaseManager.ensureBaseFolderExists()
        let draftsFolder = DatabaseManager.baseAppSupportURL.appendingPathComponent("Drafts", isDirectory: true)
        var isDir: ObjCBool = false
        if !FileManager.default.fileExists(atPath: draftsFolder.path, isDirectory: &isDir) {
            try FileManager.default.createDirectory(at: draftsFolder, withIntermediateDirectories: true)
        }
        return draftsFolder
    }

    private func buildPayloadData(name: String, cards: [CardDraft]) throws -> Data {
        // Convert attributed runs to a simple Markdown string that preserves
        // bold (** **), italics (* *), underline (<u></u>), strikethrough (~~ ~~),
        // highlight (<mark></mark>), text color (<span style="color: ..."></span>),
        // subscript (<sub></sub>) and superscript (<sup></sup>).
        var payload: [String: Any] = [
            "name": name,
            "cards": cards.map { [
                "term": attributedStringToMarkdown($0.term),
                "definition": attributedStringToMarkdown($0.definition)
            ] }
        ]
        return try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted])
    }

    // Removed:
    // private func copyFile(from src: URL, to dst: URL) throws
    // private func overwriteFile(at dst: URL, withContentsOf src: URL) throws
    // private func nextAvailableSetURL(in parent: URL, base: String, ext: String) -> (URL, String)
    // private func dbInsertSetRecord(fileURL: URL, setName: String, username: String)
    // private func dbUpdateSetPath(oldPath: String, newPath: String, newName: String)

    // MARK: - Reordering (Drag & Drop)
    @discardableResult
    private func handleDrop(providers: [NSItemProvider], targetIndex: Int) -> Bool {
        let typeId = UTType.plainText.identifier
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(typeId) }) else {
            return false
        }
        provider.loadItem(forTypeIdentifier: typeId, options: nil) { item, _ in
            let text: String?
            if let data = item as? Data {
                text = String(data: data, encoding: .utf8)
            } else if let str = item as? String {
                text = str
            } else if let ns = item as? NSString {
                text = ns as String
            } else {
                text = nil
            }
            guard let text, let uuid = UUID(uuidString: text) else { return }
            DispatchQueue.main.async {
                moveDraft(withID: uuid, to: targetIndex)
            }
        }
        return true
    }

    private func moveDraft(withID id: UUID, to targetIndex: Int) {
        guard let fromIndex = drafts.firstIndex(where: { $0.id == id }) else { return }
        if fromIndex == targetIndex { return }
        var to = targetIndex
        let item = drafts.remove(at: fromIndex)
        if fromIndex < to { to -= 1 }
        to = max(0, min(drafts.count, to))
        drafts.insert(item, at: to)
    }

    private func sanitizedSetName(_ input: String) -> String {
        var s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty || s == "." || s == ".." { s = "Untitled Set" }
        s = s.replacingOccurrences(of: "/", with: "-")
        s = s.replacingOccurrences(of: ":", with: "-")
        return s
    }

    private func isBlank(_ a: AttributedString) -> Bool {
        String(a.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func attributedStringToMarkdown(_ a: AttributedString) -> String {
        // Convert attributed runs to a simple Markdown string that preserves
        // bold (** **), italics (* *), underline (<u></u>), strikethrough (~~ ~~),
        // highlight (<mark></mark>), text color (<span style="color: ..."></span>),
        // subscript (<sub></sub>) and superscript (<sup></sup>).
        var result = ""
        var openBold = false
        var openItalic = false
        var openUnderline = false
        var openStrike = false
        var openHighlight = false
        var openTextColorName: String? = nil
        var openSub = false
        var openSup = false

        for run in a.runs {
            let isBold = isBoldAttributes(run)
            let isItalic = isItalicAttributes(run)
            let isUnderline = isUnderlineAttributes(run)
            let isStrike = isStrikethroughAttributes(run)
            let isHighlight = isHighlightAttributes(run)
            let currentColorName = textColorName(run)
            let isSub = isSubscriptAttributes(run)
            let isSup = isSuperscriptAttributes(run)

            // Close markers that are no longer active (ensure nesting correctness)
            if openItalic && !isItalic { result += "*"; openItalic = false }
            if openBold && !isBold { result += "**"; openBold = false }
            // Close sub/sup before underline to maintain proper nesting
            if openSup && !isSup { result += "</sup>"; openSup = false }
            if openSub && !isSub { result += "</sub>"; openSub = false }
            if openUnderline && !isUnderline { result += "</u>"; openUnderline = false }
            if openStrike && !isStrike { result += "~~"; openStrike = false }
            if openHighlight && !isHighlight { result += "</mark>"; openHighlight = false }
            if let openName = openTextColorName, openName != currentColorName || currentColorName == nil {
                result += "</span>"; openTextColorName = nil
            }

            // Open markers that became active (stable nesting order)
            if openTextColorName == nil, let name = currentColorName { result += "<span style=\"color: \(name)\">"; openTextColorName = name }
            if !openHighlight && isHighlight { result += "<mark>"; openHighlight = true }
            if !openUnderline && isUnderline { result += "<u>"; openUnderline = true }
            if !openSub && isSub { result += "<sub>"; openSub = true }
            if !openSup && isSup { result += "<sup>"; openSup = true }
            if !openBold && isBold { result += "**"; openBold = true }
            if !openItalic && isItalic { result += "*"; openItalic = true }
            if !openStrike && isStrike { result += "~~"; openStrike = true }

            var chunk = String(a[run.range].characters)
            // Escape asterisks so content doesn't interfere with markdown markers
            chunk = chunk.replacingOccurrences(of: "*", with: "\\*")
            // Escape angle brackets to avoid interfering with HTML tags
            chunk = chunk.replacingOccurrences(of: "<", with: "&lt;")
            chunk = chunk.replacingOccurrences(of: ">", with: "&gt;")
            chunk = chunk.replacingOccurrences(of: "~", with: "\\~")
            result += chunk
        }

        // Close any remaining open markers (reverse order of opening above)
        if openItalic { result += "*" }
        if openBold { result += "**" }
        if openStrike { result += "~~" }
        if openSup { result += "</sup>" }
        if openSub { result += "</sub>" }
        if openUnderline { result += "</u>" }
        if openHighlight { result += "</mark>" }
        if openTextColorName != nil { result += "</span>" }
        return result
    }

    private func isBoldAttributes(_ run: AttributedString.Runs.Run) -> Bool {
        if let font = run.attributes.font {
            let resolved = font.resolve(in: EnvironmentValues().fontResolutionContext)
            if resolved.isBold { return true }
        }
        if let intent = run.attributes.inlinePresentationIntent, intent.contains(.stronglyEmphasized) {
            return true
        }
        return false
    }

    private func isItalicAttributes(_ run: AttributedString.Runs.Run) -> Bool {
        if let font = run.attributes.font {
            let resolved = font.resolve(in: EnvironmentValues().fontResolutionContext)
            if resolved.isItalic { return true }
        }
        if let intent = run.attributes.inlinePresentationIntent, intent.contains(.emphasized) {
            return true
        }
        return false
    }

    private func isUnderlineAttributes(_ run: AttributedString.Runs.Run) -> Bool {
        return run.attributes.underlineStyle != nil
    }

    private func isStrikethroughAttributes(_ run: AttributedString.Runs.Run) -> Bool {
        return run.attributes.strikethroughStyle != nil
    }

    private func isHighlightAttributes(_ run: AttributedString.Runs.Run) -> Bool {
        return run.attributes.backgroundColor != nil
    }

    private func isSubscriptAttributes(_ run: AttributedString.Runs.Run) -> Bool {
        if let offset = run.attributes.baselineOffset {
            return offset < 0
        }
        return false
    }

    private func isSuperscriptAttributes(_ run: AttributedString.Runs.Run) -> Bool {
        if let offset = run.attributes.baselineOffset {
            return offset > 0
        }
        return false
    }

    private func textColorName(_ run: AttributedString.Runs.Run) -> String? {
        if let c = run.attributes.foregroundColor {
            return cssColorName(for: c)
        }
        return nil
    }

    private func cssColorName(for color: Color) -> String? {
        // Map known colors to CSS color names; extend as needed
        if color == .red { return "red" }
        if color == .green { return "green" }
        if color == .blue { return "blue" }
        if color == .orange { return "orange" }
        // Fallback: nil means no color span will be emitted
        return nil
    }

    // MARK: - Actions
    private func addDraft() {
        drafts.append(.init(term: AttributedString(""), definition: AttributedString("")))
    }

    private func deleteDraft(at index: Int) {
        guard drafts.indices.contains(index) else { return }
        guard drafts.count > 3 else { return }
        drafts.remove(at: index)
    }

    private func newSet() {
        // Remove previous draft file if any
        if let url = draftFileURL {
            try? FileManager.default.removeItem(at: url)
        }
        // Reset UI state
        query = ""
        setTitle = "Untitled Set"
        drafts = [
            .init(term: AttributedString(""), definition: AttributedString("")),
            .init(term: AttributedString(""), definition: AttributedString("")),
            .init(term: AttributedString(""), definition: AttributedString(""))
        ]
        saveMessage = ""
        showSaveSuccess = false
        showSaveError = false
        savedFileURL = nil
        draftFileURL = nil
        // Create a fresh draft file
        initializeDraftIfNeeded()
    }
}

// MARK: - Draft Models

private struct CardDraft: Identifiable, Hashable {
    let id = UUID()
    var term: AttributedString
    var definition: AttributedString
}

// MARK: - Subviews

private struct CardDraftRow: View {
    @Binding var term: AttributedString
    @Binding var definition: AttributedString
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

    @FocusState private var focused: Field?
    private enum Field { case term, def }

    @State private var termSelection = AttributedTextSelection()
    @State private var defSelection = AttributedTextSelection()

    var body: some View {
        HStack(spacing: 0) {
            // Term field
            VStack(alignment: .leading, spacing: 6) {
                Text("enter term here")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
                TextEditor(text: $term, selection: $termSelection)
                    .frame(minHeight: 28)
                    .font(.system(size: 18))
                    .foregroundStyle(.white)
                    .focused($focused, equals: .term)
            }
            .padding(16)

            // Small attachment drop zone
            DashedAttachmentBox()
                .frame(width: 92, height: 64)
                .padding(.horizontal, 12)

            Divider()
                .overlay(Color.white.opacity(0.12))
                .frame(height: 72)

            // Definition field
            VStack(alignment: .leading, spacing: 6) {
                Text("enter definition here")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
                TextEditor(text: $definition, selection: $defSelection)
                    .frame(minHeight: 28)
                    .font(.system(size: 18))
                    .foregroundStyle(.white)
                    .focused($focused, equals: .def)
            }
            .padding(16)
            .onChange(of: boldActionTrigger) {
                switch focused {
                case .term:
                    FormattingToolbar.toggleBold(text: &term, selection: &termSelection)
                case .def:
                    FormattingToolbar.toggleBold(text: &definition, selection: &defSelection)
                default:
                    break
                }
            }
            .onChange(of: italicActionTrigger) {
                switch focused {
                case .term:
                    FormattingToolbar.toggleItalic(text: &term, selection: &termSelection)
                case .def:
                    FormattingToolbar.toggleItalic(text: &definition, selection: &defSelection)
                default:
                    break
                }
            }
            .onChange(of: underlineActionTrigger) {
                switch focused {
                case .term:
                    FormattingToolbar.toggleUnderline(text: &term, selection: &termSelection)
                case .def:
                    FormattingToolbar.toggleUnderline(text: &definition, selection: &defSelection)
                default:
                    break
                }
            }
            .onChange(of: strikethroughActionTrigger) {
                switch focused {
                case .term:
                    FormattingToolbar.toggleStrikethrough(text: &term, selection: &termSelection)
                case .def:
                    FormattingToolbar.toggleStrikethrough(text: &definition, selection: &defSelection)
                default:
                    break
                }
            }
            .onChange(of: highlightActionTrigger) {
                switch focused {
                case .term:
                    FormattingToolbar.applyHighlight(text: &term, selection: &termSelection, color: highlightColor)
                case .def:
                    FormattingToolbar.applyHighlight(text: &definition, selection: &defSelection, color: highlightColor)
                default:
                    break
                }
            }
            .onChange(of: textColorActionTrigger) {
                switch focused {
                case .term:
                    FormattingToolbar.applyTextColor(text: &term, selection: &termSelection, color: textColor)
                case .def:
                    FormattingToolbar.applyTextColor(text: &definition, selection: &defSelection, color: textColor)
                default:
                    break
                }
            }
            .onChange(of: subscriptActionTrigger) {
                switch focused {
                case .term:
                    FormattingToolbar.toggleSubscript(text: &term, selection: &termSelection)
                case .def:
                    FormattingToolbar.toggleSubscript(text: &definition, selection: &defSelection)
                default:
                    break
                }
            }
            .onChange(of: superscriptActionTrigger) {
                switch focused {
                case .term:
                    FormattingToolbar.toggleSuperscript(text: &term, selection: &termSelection)
                case .def:
                    FormattingToolbar.toggleSuperscript(text: &definition, selection: &defSelection)
                default:
                    break
                }
            }

            Spacer(minLength: 8)

            // Right side actions + attachment
            HStack(spacing: 10) {
                DashedAttachmentBox()
                    .frame(width: 96, height: 64)

                VStack(spacing: 10) {
                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                    .disabled(!canDelete)

                    Button(action: {
                        let tmp = term
                        term = definition
                        definition = tmp
                    }) {
                        Image(systemName: "arrow.left.arrow.right")
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 36, height: 36)
                            .accessibilityLabel("Swap term and definition")
                    }
                    .buttonStyle(.plain)

                    Button(action: {}) {
                        Image(systemName: "line.3.horizontal")
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 36, height: 36)
                            .accessibilityLabel("Reorder")
                    }
                    .buttonStyle(.plain)
                    .onDrag { NSItemProvider(object: NSString(string: dragID.uuidString)) }
                }
            }
            .padding(.trailing, 12)
        }
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}

private struct DashedAttachmentBox: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
                .foregroundStyle(Color.white.opacity(0.32))
            Image(systemName: "paperclip")
                .foregroundStyle(Color.white.opacity(0.6))
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.04))
        )
    }
}

private struct SearchField: View {
    @Binding var query: String
    var placeholder: String

    var body: some View {
        HStack(spacing: 8) {
            TextField(placeholder, text: $query)
                .textFieldStyle(.plain)
                .foregroundStyle(.white)
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.white.opacity(0.85))
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.04))
                .background(.ultraThinMaterial.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
    }
}

private struct GlassPillButton: View {
    var title: String
    var systemImage: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                Text(title)
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Color.white)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .glassEffect(.regular.tint(Color.accentColor), in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

// Simple wrapping HStack for chips/buttons
private struct WrapHStack<Content: View>: View {
    let spacing: CGFloat
    let lineSpacing: CGFloat
    @ViewBuilder let content: Content

    init(spacing: CGFloat = 8, lineSpacing: CGFloat = 8, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
        self.content = content()
    }

    var body: some View {
        FlowLayout(spacing: spacing, lineSpacing: lineSpacing) {
            content
        }
    }
}

// A robust flow layout that wraps items to the next line and reports the correct height
private struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    init(spacing: CGFloat = 8, lineSpacing: CGFloat = 8) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                // wrap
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

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                // wrap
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

#Preview {
    NewCardsView()
}

