import SwiftUI
import Foundation
import SQLite3
import UniformTypeIdentifiers

struct NewCardsView: View {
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

    private var validCards: [CardDraft] {
        drafts.filter { !isBlank($0.term) && !isBlank($0.definition) }
    }

    private var cardCount: Int { validCards.count }

    var body: some View {
        ZStack {
            AppColors.background
                .ignoresSafeArea()

            HStack(alignment: .top, spacing: 16) {
                // Formatting toolbar (UI only)
                formattingToolbar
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
                                    underlineActionTrigger: underlineActionTick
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
            // Back chevron (no action; UI only)
            Button(action: {}) {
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
            // Deck info card (more compact height, attachment inside)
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

                // Attachment area now lives inside this card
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
                        GlassPillButton(title: "Share", systemImage: "square.and.arrow.up") {}
                        GlassPillButton(title: "Print", systemImage: "printer") {}
                        GlassPillButton(title: "Export", systemImage: "arrow.up.doc") {}
                        GlassPillButton(title: "Combine", systemImage: "square.stack.3d.up") {}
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

    private var formattingToolbar: some View {
        VStack(spacing: 12) {
            formatButton("bold") { boldActionTick += 1 }
            formatButton("italic") { italicActionTick += 1 }
            formatButton("underline") { underlineActionTick += 1 }
            formatButton("strikethrough")
            Divider().overlay(Color.white.opacity(0.15))
            formatButton("paintbrush")
            formatButton("textformat.size")
            formatButton("textformat.subscript")
            formatButton("textformat.superscript")
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 18))
                .shadow(color: Color.black.opacity(0.25), radius: 20, x: 0, y: 12)
        )
    }

    private func formatButton(_ systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
                .frame(width: 36, height: 36)
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
        .accessibilityLabel(Text(systemName.replacingOccurrences(of: ".", with: " ")))
    }

    private func formatButton(_ systemName: String) -> some View {
        Button(action: {}) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
                .frame(width: 36, height: 36)
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
        .accessibilityLabel(Text(systemName.replacingOccurrences(of: ".", with: " ")))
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
            let draftData = try buildPayloadData(name: desiredName, cards: validCards)
            try draftData.write(to: draftURL, options: [.atomic])

            // Resolve user's top-level folder
            let userRoot = try DatabaseManager.ensureUserFolderExists(username: username)

            if let existingURL = savedFileURL {
                // Overwrite existing saved file with draft contents
                try overwriteFile(at: existingURL, withContentsOf: draftURL)

                // If the title changed, try to rename the saved file to match (if no conflict)
                var finalURL = existingURL
                var finalBase = existingURL.deletingPathExtension().lastPathComponent
                if desiredName != finalBase {
                    let candidate = userRoot.appendingPathComponent(desiredName).appendingPathExtension("json")
                    if candidate.standardizedFileURL != existingURL.standardizedFileURL {
                        if FileManager.default.fileExists(atPath: candidate.path) == false {
                            // Rename on disk
                            try FileManager.default.moveItem(at: existingURL, to: candidate)
                            // Update DB path/name
                            dbUpdateSetPath(oldPath: existingURL.path, newPath: candidate.path, newName: desiredName)
                            finalURL = candidate
                            finalBase = desiredName
                            savedFileURL = candidate
                        }
                    }
                }

                // Upsert/refresh DB row for the (possibly renamed) file
                dbInsertSetRecord(fileURL: finalURL, setName: finalBase, username: username)

                // Reflect any canonicalized name back into the UI
                setTitle = finalBase
                saveMessage = "Saved ‘\(finalBase).json’."
                showSaveSuccess = true
            } else {
                // First save: choose a destination path; if name is taken, pick next available
                let (destURL, finalBase) = nextAvailableSetURL(in: userRoot, base: desiredName, ext: "json")
                // Copy draft to destination (keep draft for continued editing)
                try copyFile(from: draftURL, to: destURL)
                savedFileURL = destURL

                // Insert/refresh DB row
                dbInsertSetRecord(fileURL: destURL, setName: finalBase, username: username)

                // Update title if it was adjusted to avoid collision
                setTitle = finalBase
                saveMessage = "Saved as ‘\(finalBase).json’."
                showSaveSuccess = true
            }

            // Notify the rest of the app that data changed
            AllDecksActions.notifyDataChanged()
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
            let data = try buildPayloadData(name: sanitizedSetName(setTitle), cards: validCards)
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
        // Convert attributed runs to a simple Markdown string that preserves bold (** **), italics (* *), and underline (<u></u>)
        var payload: [String: Any] = [
            "name": name,
            "cards": cards.map { [
                "term": attributedStringToMarkdown($0.term),
                "definition": attributedStringToMarkdown($0.definition)
            ] }
        ]
        return try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted])
    }

    private func copyFile(from src: URL, to dst: URL) throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: dst.path) {
            try fm.removeItem(at: dst)
        }
        try fm.copyItem(at: src, to: dst)
    }

    private func overwriteFile(at dst: URL, withContentsOf src: URL) throws {
        try copyFile(from: src, to: dst)
    }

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

    private func nextAvailableSetURL(in parent: URL, base: String, ext: String) -> (URL, String) {
        let fm = FileManager.default
        var candidateBase = base
        var candidateURL = parent.appendingPathComponent(candidateBase).appendingPathExtension(ext)
        var counter = 2
        while fm.fileExists(atPath: candidateURL.path) {
            candidateBase = "\(base) \(counter)"
            candidateURL = parent.appendingPathComponent(candidateBase).appendingPathExtension(ext)
            counter += 1
        }
        return (candidateURL, candidateBase)
    }

    private func isBlank(_ a: AttributedString) -> Bool {
        String(a.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func attributedStringToMarkdown(_ a: AttributedString) -> String {
        // Convert attributed runs to a simple Markdown string that preserves bold (** **), italics (* *), and underline (<u></u>)
        var result = ""
        var openBold = false
        var openItalic = false
        var openUnderline = false

        for run in a.runs {
            let isBold = isBoldAttributes(run)
            let isItalic = isItalicAttributes(run)
            let isUnderline = isUnderlineAttributes(run)

            // Close markers that are no longer active (close in reverse nesting order)
            if openItalic && !isItalic { result += "*"; openItalic = false }
            if openBold && !isBold { result += "**"; openBold = false }
            if openUnderline && !isUnderline { result += "</u>"; openUnderline = false }

            // Open markers that became active (open in a stable nesting order)
            if !openUnderline && isUnderline { result += "<u>"; openUnderline = true }
            if !openBold && isBold { result += "**"; openBold = true }
            if !openItalic && isItalic { result += "*"; openItalic = true }

            var chunk = String(a[run.range].characters)
            // Escape asterisks so content doesn't interfere with markdown markers
            chunk = chunk.replacingOccurrences(of: "*", with: "\\*")
            // Escape angle brackets to avoid interfering with <u> tags
            chunk = chunk.replacingOccurrences(of: "<", with: "&lt;")
            chunk = chunk.replacingOccurrences(of: ">", with: "&gt;")
            result += chunk
        }

        // Close any remaining open markers (reverse order)
        if openItalic { result += "*" }
        if openBold { result += "**" }
        if openUnderline { result += "</u>" }
        return result
    }

    private func isBoldAttributes(_ run: AttributedString.Runs.Run) -> Bool {
        // Consider both font-weight and inline presentation intent
        if #available(macOS 15.0, *) {
            if let font = run.attributes.font {
                let resolved = font.resolve(in: EnvironmentValues().fontResolutionContext)
                if resolved.isBold { return true }
            }
        }
        if let intent = run.attributes.inlinePresentationIntent, intent.contains(.stronglyEmphasized) {
            return true
        }
        return false
    }

    private func isItalicAttributes(_ run: AttributedString.Runs.Run) -> Bool {
        if #available(macOS 15.0, *) {
            if let font = run.attributes.font {
                let resolved = font.resolve(in: EnvironmentValues().fontResolutionContext)
                if resolved.isItalic { return true }
            }
        }
        if let intent = run.attributes.inlinePresentationIntent, intent.contains(.emphasized) {
            return true
        }
        return false
    }

    private func isUnderlineAttributes(_ run: AttributedString.Runs.Run) -> Bool {
        if #available(macOS 15.0, *) {
            if run.attributes.underlineStyle != nil {
                return true
            }
        }
        return false
    }

    // MARK: - Database Insert Helpers
    private func dbInsertSetRecord(fileURL: URL, setName: String, username: String) {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
        defer { if let db { sqlite3_close(db) } }

        guard let userId = dbUserId(for: username, db: db) else { return }

        // Resolve folder chain for parent folder relative to user's root
        let parentFolderURL = fileURL.deletingLastPathComponent()
        let root = DatabaseManager.userFolderURL(username: username)
        let rootPath = root.path.hasSuffix("/") ? root.path : root.path + "/"
        let rel = parentFolderURL.path.replacingOccurrences(of: rootPath, with: "")
        let components = rel.split(separator: "/").map(String.init)
        var parentId: Int? = nil
        for name in components where !name.isEmpty {
            parentId = dbFindOrCreateFolder(userId: userId, parentId: parentId, name: name, db: db)
        }

        // Insert set row (ignore if already present)
        let insertSQL = "INSERT OR IGNORE INTO flashcard_sets (user_id, folder_id, name, file_path) VALUES (?,?,?,?);"
        var stmt: OpaquePointer?
        let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        guard sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        if let pid = parentId {
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(pid))
        } else {
            sqlite3_bind_null(stmt, 2)
        }
        sqlite3_bind_text(stmt, 3, (setName as NSString).utf8String, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 4, (fileURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
        _ = sqlite3_step(stmt)

        // Also refresh name and updated_at for this file path in case it already existed
        let updateSQL = "UPDATE flashcard_sets SET name=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path=?;"
        var stmt2: OpaquePointer?
        if sqlite3_prepare_v2(db, updateSQL, -1, &stmt2, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt2, 1, (setName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt2, 2, (fileURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt2)
            sqlite3_finalize(stmt2)
        }
    }

    private func dbUpdateSetPath(oldPath: String, newPath: String, newName: String) {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
        defer { if let db { sqlite3_close(db) } }
        let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        let sql = "UPDATE flashcard_sets SET name=?, file_path=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path=?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, (newName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, (newPath as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, (oldPath as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
    }

    private func dbUserId(for username: String, db: OpaquePointer?) -> Int? {
        let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var stmt: OpaquePointer?
        let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if sqlite3_step(stmt) == SQLITE_ROW {
            return Int(sqlite3_column_int64(stmt, 0))
        }
        return nil
    }

    private func dbFindOrCreateFolder(userId: Int, parentId: Int?, name: String, db: OpaquePointer?) -> Int? {
        // Try find existing
        let selectSQL = parentId == nil ?
        "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;" :
        "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
        var stmt: OpaquePointer?
        let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        guard sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK else { return nil }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        if let pid = parentId {
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(pid))
            sqlite3_bind_text(stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        } else {
            sqlite3_bind_text(stmt, 2, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        }
        var foundId: Int? = nil
        if sqlite3_step(stmt) == SQLITE_ROW {
            foundId = Int(sqlite3_column_int64(stmt, 0))
        }
        sqlite3_finalize(stmt)
        if let id = foundId { return id }

        // Create new folder row
        let insertSQL = parentId == nil ?
        "INSERT INTO folders (user_id, name, parent_id) VALUES (?,?,NULL);" :
        "INSERT INTO folders (user_id, name, parent_id) VALUES (?,?,?);"
        guard sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK else { return nil }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        sqlite3_bind_text(stmt, 2, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if let pid = parentId { sqlite3_bind_int64(stmt, 3, sqlite3_int64(pid)) }
        guard sqlite3_step(stmt) == SQLITE_DONE else { sqlite3_finalize(stmt); return nil }
        sqlite3_finalize(stmt)
        return Int(sqlite3_last_insert_rowid(db))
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
                if #available(macOS 15.0, *) {
                    TextEditor(text: $term, selection: $termSelection)
                        .frame(minHeight: 28)
                        .font(.system(size: 18))
                        .foregroundStyle(.white)
                        .focused($focused, equals: .term)
                } else {
                    TextEditor(
                        text: Binding(
                            get: { String(term.characters) },
                            set: { term = AttributedString($0) }
                        )
                    )
                    .frame(minHeight: 28)
                    .font(.system(size: 18))
                    .foregroundStyle(.white)
                    .focused($focused, equals: .term)
                }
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
                if #available(macOS 15.0, *) {
                    TextEditor(text: $definition, selection: $defSelection)
                        .frame(minHeight: 28)
                        .font(.system(size: 18))
                        .foregroundStyle(.white)
                        .focused($focused, equals: .def)
                } else {
                    TextEditor(
                        text: Binding(
                            get: { String(definition.characters) },
                            set: { definition = AttributedString($0) }
                        )
                    )
                    .frame(minHeight: 28)
                    .font(.system(size: 18))
                    .foregroundStyle(.white)
                    .focused($focused, equals: .def)
                }
            }
            .padding(16)
            .onChange(of: boldActionTrigger) { _ in
                applyBoldToFocusedField()
            }
            .onChange(of: italicActionTrigger) { _ in
                applyItalicToFocusedField()
            }
            .onChange(of: underlineActionTrigger) { _ in
                applyUnderlineToFocusedField()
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

    private func applyBoldToFocusedField() {
        guard #available(macOS 15.0, *) else { return }
        let fontContext = EnvironmentValues().fontResolutionContext
        switch focused {
        case .term:
            var t = term
            t.transformAttributes(in: &termSelection) { attrs in
                let base = attrs.font ?? .default
                let resolved = base.resolve(in: fontContext)
                attrs.font = base.bold(!resolved.isBold)
            }
            term = t
        case .def:
            var d = definition
            d.transformAttributes(in: &defSelection) { attrs in
                let base = attrs.font ?? .default
                let resolved = base.resolve(in: fontContext)
                attrs.font = base.bold(!resolved.isBold)
            }
            definition = d
        default:
            break
        }
    }

    private func applyItalicToFocusedField() {
        guard #available(macOS 15.0, *) else { return }
        let fontContext = EnvironmentValues().fontResolutionContext
        switch focused {
        case .term:
            var t = term
            t.transformAttributes(in: &termSelection) { attrs in
                let base = attrs.font ?? .default
                let resolved = base.resolve(in: fontContext)
                attrs.font = base.italic(!resolved.isItalic)
            }
            term = t
        case .def:
            var d = definition
            d.transformAttributes(in: &defSelection) { attrs in
                let base = attrs.font ?? .default
                let resolved = base.resolve(in: fontContext)
                attrs.font = base.italic(!resolved.isItalic)
            }
            definition = d
        default:
            break
        }
    }

    private func applyUnderlineToFocusedField() {
        guard #available(macOS 15.0, *) else { return }
        switch focused {
        case .term:
            var t = term
            t.transformAttributes(in: &termSelection) { attrs in
                if attrs.underlineStyle == nil {
                    attrs.underlineStyle = Text.LineStyle.single
                } else {
                    attrs.underlineStyle = nil
                }
            }
            term = t
        case .def:
            var d = definition
            d.transformAttributes(in: &defSelection) { attrs in
                if attrs.underlineStyle == nil {
                    attrs.underlineStyle = Text.LineStyle.single
                } else {
                    attrs.underlineStyle = nil
                }
            }
            definition = d
        default:
            break
        }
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

