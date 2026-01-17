import SwiftUI
import UniformTypeIdentifiers
import AppKit
import Foundation
import SQLite
import AVFoundation

struct NewSetView: SwiftUI.View
{
    var onBack: (() -> Void)? = nil
    let editingSet: FlashcardSet?
    @State private var didLoadEditing = false
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var drafts: [CardDraft] = Array(repeating: .init(term: AttributedString(""), definition: AttributedString("")), count: 3)
    @State private var setTitle = "Untitled Set"
    @State private var showSaveSuccess = false
    @State private var showSaveError = false
    @State private var saveMessage = ""
    @State private var draftFileURL: URL? = nil
    @State private var savedFileURL: URL? = nil
    @State private var isSaved: Bool = false

    @State private var difficultyLevelText: String = "—"
    
    @State private var gameModePlayCounts: [String: Int] = [:]

    @State private var boldActionTick = 0
    @State private var italicActionTick = 0
    @State private var underlineActionTick = 0
    @State private var strikeActionTick = 0
    @State private var highlightActionTick = 0
    @State private var selectedHighlightColor: Color = .yellow
    @State private var textColorActionTick = 0
    @State private var selectedTextColor: Color = .red
    @State private var subscriptActionTick = 0
    @State private var superscriptActionTick = 0

    @State private var showImportSheet = false
    @State private var showGenerateSheet = false

    @State private var showSaveLocationSelector = false
    @State private var chosenSaveFolder: URL? = nil
    @State private var pendingGameMode: String? = nil
    
    @State private var showClearDataConfirmation = false
    @State private var clearDataMessage = ""
    @State private var showClearDataResult = false
    
    @State private var lastAutoAddTime: Date = Date.distantPast

    init(editingSet: FlashcardSet? = nil, onBack: (() -> Void)? = nil)
    {
        self.editingSet = editingSet
        self.onBack = onBack
    }

    private var validCards: [CardDraft]
    {
        drafts.filter { !isBlank($0.term) && !isBlank($0.definition) }
    }

    private var cardsToPersist: [CardDraft]
    {
        drafts.filter { !(isBlank($0.term) && isBlank($0.definition)) }
    }

    private var cardCount: Int { validCards.count }

    private var contentColumns: some SwiftUI.View {
        HStack(alignment: .top, spacing: 20) {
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
            .frame(maxHeight: .infinity, alignment: .center)
            .offset(y: -60)

            VStack(alignment: .leading, spacing: 24) {
                headerRow
                draftsSection
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .frame(maxWidth: .infinity, alignment: .top)
        }
    }


    private var draftsSection: some SwiftUI.View {
        ScrollView(.vertical) {
            VStack(spacing: 16) {
                ForEach(drafts.indices, id: \.self) { index in
                    CardDraftRow(
                        term: $drafts[index].term,
                        definition: $drafts[index].definition,
                        termMediaPath: $drafts[index].termMediaPath,
                        defMediaPath: $drafts[index].definitionMediaPath,
                        termStagedURL: $drafts[index].stagedTermSourceURL,
                        defStagedURL: $drafts[index].stagedDefSourceURL,
                        onDelete: { deleteDraft(at: index) },
                        canDelete: drafts.count > 3,
                        dragID: drafts[index].id,
                        boldActionTrigger: boldActionTick,
                        italicActionTrigger: italicActionTick,
                        underlineActionTrigger: underlineActionTick,
                        strikethroughActionTrigger: strikeActionTick,
                        highlightActionTrigger: highlightActionTick,
                        highlightColor: selectedHighlightColor,
                        textColorActionTrigger: textColorActionTick,
                        textColor: selectedTextColor,
                        subscriptActionTrigger: subscriptActionTick,
                        superscriptActionTrigger: superscriptActionTick,
                        onChanged: {
                            isSaved = false
                        },
                        onAutoAdd: index == drafts.count - 1 ? {
                            if shouldAutoAddCard() {
                                lastAutoAddTime = Date()
                                addDraft()
                            }
                        } : nil,
                        isLastCard: index == drafts.count - 1,
                        isBlank: isBlank
                    )
                    .onDrop(of: [UTType.plainText], isTargeted: nil) { providers in
                        handleDrop(providers: providers, targetIndex: index)
                    }
                }
                Button(action: { addDraft() }) {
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

    @Environment(\.colorScheme) private var colorScheme
    
    var body: some SwiftUI.View
    {
        ZStack(alignment: .topLeading)
        {
            AppColors.background.ignoresSafeArea()
            
            VStack(spacing: 0)
            {
                // Main content area
                contentColumns
                    .padding(SwiftUI.Edge.Set.horizontal, 24)
                    .padding(SwiftUI.Edge.Set.top, 8)
            }
            .padding(.top, 80)
            
            // Top bar at the top of the screen - high z-index so search results appear above content
            topBar
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 12)
                .zIndex(1001)
        }
        .ignoresSafeArea(.container, edges: .top)
        .alert("Saved", isPresented: $showSaveSuccess)
        {
            Button("OK", role: .cancel) {}
        }
        message:
        {
            Text(saveMessage.isEmpty ? "Your flashcard set has been saved." : saveMessage)
        }
        .alert("Save Failed", isPresented: $showSaveError)
        {
            Button("OK", role: .cancel) {}
        }
        message:
        {
            Text(saveMessage.isEmpty ? "An unknown error occurred while saving." : saveMessage)
        }
        .confirmationDialog("Clear Game Data", isPresented: $showClearDataConfirmation) {
            Button("Clear All Game Data", role: .destructive) {
                clearGameData()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This action cannot be undone.")
        }
        .alert("Game Data Cleared", isPresented: $showClearDataResult) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(clearDataMessage)
        }
        .sheet(isPresented: $showImportSheet) {
            ImportCardsSheet(isPresented: $showImportSheet) { pairs in
                // Fill empty drafts first
                var pairIndex = 0
                for idx in drafts.indices {
                    let termBlank = String(drafts[idx].term.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    let defBlank = String(drafts[idx].definition.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    
                    if termBlank && defBlank && pairIndex < pairs.count {
                        let term = applyEditorDefaults(AttributedString(pairs[pairIndex].0))
                        let definition = applyEditorDefaults(AttributedString(pairs[pairIndex].1))
                        drafts[idx].term = term
                        drafts[idx].definition = definition
                        pairIndex += 1
                    }
                }
                
                // Add remaining pairs as new drafts
                while pairIndex < pairs.count {
                    let term = applyEditorDefaults(AttributedString(pairs[pairIndex].0))
                    let definition = applyEditorDefaults(AttributedString(pairs[pairIndex].1))
                    drafts.append(CardDraft(term: term, definition: definition))
                    pairIndex += 1
                }
                
                isSaved = false
            }
        }
        .sheet(isPresented: $showSaveLocationSelector)
        {
            if let _root = UserSession.getCurrentUserRoot()
            {
                SaveLocationSelectorView(rootURL: _root, initialFolder: _root, onConfirm:
                    { _folder in
                        showSaveLocationSelector = false
                        chosenSaveFolder = _folder
                        if let _pendingMode = pendingGameMode
                        {
                            if saveSetSilently()
                            {
                                startGameModeAfterSave(_pendingMode)
                            }
                            pendingGameMode = nil
                        }
                        else
                        {
                            saveSet()
                        }
                    }, onCancel:
                    {
                        showSaveLocationSelector = false
                        pendingGameMode = nil
                    })
            }
            else
            {
                Text("Sign in to choose a save location")
                    .padding()
                    .foregroundStyle(Color.white)
            }
        }
        .sheet(isPresented: $showGenerateSheet)
        {
            GenerateCardsSheet(isPresented: $showGenerateSheet)
            { _flashcards in
                handleGeneratedFlashcards(_flashcards)
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .saveSetRequested
            )
        )
        { _ in
            if savedFileURL == nil
            {
                showSaveLocationSelector = true
            }
            else
            {
                saveSet()
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .importSetRequested
            )
        )
        { _ in
            showImportSheet = true
        }
        .onAppear
        {
            if !didLoadEditing
            {
                if let s = editingSet
                {
                    loadFromExistingSet(s)
                }
                else
                {
                    initializeDraftIfNeeded()
                }
                applyDefaultsToAllDrafts()
                didLoadEditing = true
                loadDifficultyLevel()
                loadGameModePlayCounts()
            }
        }
    }

    // top bar with back button and new set button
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
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .fill(Color.clear)
                    )
            }
            .buttonStyle(.plain)

            AppSearchBar { _ in }
                .frame(maxWidth: 480)

            Spacer()

            GlassPillButton(title: "New set", systemImage: "plus")
            {
                newSet()
            }
        }
    }

    // header row with set info and actions
    private var headerRow: some SwiftUI.View
    {
        GeometryReader { geometry in
            HStack(alignment: .top, spacing: 24)
            {
                VStack(alignment: .leading, spacing: 16)
                {
                    TextField("Untitled Set", text: $setTitle)
                        .textFieldStyle(.plain)
                        .font(.title.weight(.semibold))
                        .foregroundStyle(AppColors.primaryText)
                        .autocorrectionDisabled(true)
                        .onChange(of: setTitle) { _, _ in isSaved = false }

                    VStack(alignment: .leading, spacing: 8)
                    {
                        infoRow(label: "Created on", value: "February 06, 2025")
                        infoRow(label: "Number of Flashcards", value: "\(cardCount)")
                        infoRow(label: "Difficulty Level", value: difficultyLevelText)
                    }
                    
                    // Game mode play counts
                    VStack(alignment: .leading, spacing: 8)
                    {
                        Text("Play Counts")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(AppColors.primaryText)
                        
                        HStack(spacing: 12)
                        {
                            gameModeStatView(mode: "Flashcard", count: gameModePlayCounts["Flashcard"] ?? 0, icon: "square.on.square")
                            gameModeStatView(mode: "Quiz", count: gameModePlayCounts["Quiz"] ?? 0, icon: "questionmark.circle")
                            gameModeStatView(mode: "Blocks", count: gameModePlayCounts["Blocks"] ?? 0, icon: "cube")
                            gameModeStatView(mode: "Memory Ladder", count: gameModePlayCounts["Memory Ladder"] ?? 0, icon: "brain.head.profile")
                            gameModeStatView(mode: "Tic Tac Toe", count: gameModePlayCounts["Tic Tac Toe"] ?? 0, icon: "grid")
                        }
                    }
                    .padding(16)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                            .fill(.ultraThinMaterial)
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
                }
                .padding(16)
                .frame(width: (geometry.size.width - 24) / 2, alignment: .topLeading)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .stroke(AppColors.borderColor, lineWidth: 1)
                )

            VStack(spacing: 16)
            {
                VStack(alignment: .leading, spacing: 8)
                {
                    Text("Game modes")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(AppColors.primaryText)
                    WrapHStack(spacing: 8, lineSpacing: 8)
                    {
                        GlassPillButton(title: "Flashcard", systemImage: "square.on.square")
                        {
                            startGameMode("Flashcard")
                        }
                        GlassPillButton(title: "Quiz", systemImage: "questionmark.circle")
                        {
                            startGameMode("Quiz")
                        }
                        GlassPillButton(title: "Blocks", systemImage: "cube")
                        {
                            startGameMode("Blocks")
                        }
                        GlassPillButton(title: "Memory Ladder", systemImage: "brain.head.profile")
                        {
                            startGameMode("Memory Ladder")
                        }
                        GlassPillButton(title: "Tic Tac Toe", systemImage: "grid")
                        {
                            startGameMode("Tic Tac Toe")
                        }
                    }
                }
                .padding(16)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .stroke(AppColors.borderColor, lineWidth: 1)
                )

                VStack(alignment: .leading, spacing: 8)
                {
                    HStack {
                        Text("Actions")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(AppColors.primaryText)
                        Spacer()
                        Menu
                        {
                            Button("Export", systemImage: "arrow.up.doc")
                            {
                                exportCurrentSet()
                            }
                            Button("Combine", systemImage: "square.stack.3d.up")
                            {
                                combineCurrentSet()
                            }
                            Divider()
                            Button("Clear Game Data", systemImage: "trash", role: .destructive)
                            {
                                showClearDataConfirmation = true
                            }
                        } label:
                        {
                            Image(systemName: "line.3.horizontal")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(AppColors.primaryText)
                                .frame(width: 32, height: 32)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .fill(AppColors.cardBackgroundLight)
                                )
                                .overlay(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .stroke(AppColors.borderColor, lineWidth: 1)
                                )
                                .accessibilityLabel("More actions")
                        }
                        .menuStyle(.borderlessButton)
                    }
                    WrapHStack(spacing: 8, lineSpacing: 8)
                    {
                        GlassPillButton(title: "Save", systemImage: "square.and.arrow.down")
                        {
                            if savedFileURL == nil {
                                // First-time save: ask for location
                                showSaveLocationSelector = true
                                return
                            }
                            saveSet()
                        }
                        .disabled(validCards.isEmpty)
                        GlassPillButton(title: "Import", systemImage: "square.and.arrow.down") {
                            showImportSheet = true
                        }
                        GlowingPillButton(title: "Generate", systemImage: "sparkles")
                        {
                            showGenerateSheet = true
                        }
                    }
                    .padding(.bottom, 8)
                }
                .padding(16)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
            }
            }
        }
        .frame(height: 280)
    }

    // info row for set details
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
    
    // game mode stat view for play counts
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
    
    // load game mode play counts from database
    private func loadGameModePlayCounts()
    {
        guard let username = UserSession.currentUsername else { return }
        
        // Resolve set file path
        var setURL: URL? = nil
        if let s = editingSet {
            setURL = UserSession.getSetURL(for: s.name)
        } else if let saved = savedFileURL {
            setURL = saved
        }
        guard let setURL else { return }
        
        DispatchQueue.global(qos: .userInitiated).async {
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
            guard let db = try? Connection(DatabaseManager.databaseURL.path) else { return }
            _ = try? db.run("PRAGMA foreign_keys = ON;")
            
            // Resolve user id
            var uid: Int64 = 0
            if let row = (try? db.prepare("SELECT id FROM users WHERE username=? LIMIT 1;", [username]))?.makeIterator().next()
            {
                if let id = row[0] as? Int64
                {
                    uid = id
                }
                else if let id = row[0] as? Int
                {
                    uid = Int64(id)
                }
            }
            guard uid != 0 else { return }
            
            // Resolve set id by file path
            var setId: Int64 = 0
            if let row = (try? db.prepare("SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;", [uid, setURL.path]))?.makeIterator().next()
            {
                if let id = row[0] as? Int64
                {
                    setId = id
                }
                else if let id = row[0] as? Int
                {
                    setId = Int64(id)
                }
            }
            guard setId != 0 else { return }
            
            var counts: [String: Int] = [:]
            
            // Query each game mode session count
            let modes = [
                ("Flashcard", "flashcard_review_sessions"),
                ("Quiz", "quiz_sessions"),
                ("Blocks", "blocks_sessions"),
                ("Memory Ladder", "ladder_sessions"),
                ("Tic Tac Toe", "ttt_sessions")
            ]
            
            for (modeName, tableName) in modes {
                let countSQL = "SELECT COUNT(*) FROM \(tableName) WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;"
                if let row = (try? db.prepare(countSQL, [uid, setId]))?.makeIterator().next()
                {
                    if let count = row[0] as? Int64
                    {
                        if count > 0 {
                            counts[modeName] = Int(count)
                        }
                    }
                    else if let count = row[0] as? Int
                    {
                        if count > 0 {
                            counts[modeName] = count
                        }
                    }
                }
            }
            
            DispatchQueue.main.async {
                self.gameModePlayCounts = counts
            }
        }
    }

    // commit staged media files by copying them into app media folder and updating paths
    private func commitStagedMediaForDrafts() {
        for i in drafts.indices {
            if let src = drafts[i].stagedTermSourceURL {
                let newPath = MediaStore.commitIfStaged(path: src.path)
                drafts[i].termMediaPath = newPath
                drafts[i].stagedTermSourceURL = nil
            }
            if let src = drafts[i].stagedDefSourceURL {
                let newPath = MediaStore.commitIfStaged(path: src.path)
                drafts[i].definitionMediaPath = newPath
                drafts[i].stagedDefSourceURL = nil
            }
        }
    }

    // save the current set to disk
    private func saveSet()
    {
        guard let username = UserSession.currentUsername else
        {
            saveMessage = "You must be signed in to save a flashcard set."
            Sound.error()
            showSaveError = true
            return
        }
        commitStagedMediaForDrafts()
        do
        {
            initializeDraftIfNeeded()
            guard let draftURL = draftFileURL else { throw NSError(domain: "NewSetView", code: 1) }
            let desiredName = sanitizedSetName(setTitle)
            
            var cardsArray: [[String: Any]] = []
            cardsArray.reserveCapacity(cardsToPersist.count)

            for draft in cardsToPersist
            {
                var d: [String: Any] = [
                    "term": attributedStringToMarkdown(draft.term),
                    "definition": attributedStringToMarkdown(draft.definition)
                ]

                if let p = draft.termMediaPath { d["termMediaPath"] = p }
                if let p2 = draft.definitionMediaPath { d["definitionMediaPath"] = p2 }

                cardsArray.append(d)
            }

            let payload: [String: Any] = [
                "name": desiredName,
                "cards": cardsArray
            ]
            let draftData = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted])
            try draftData.write(to: draftURL)
            let message = try NewSetActions.saveSet(
                draftURL: draftURL,
                desiredName: desiredName,
                username: username,
                savedFileURL: &savedFileURL,
                setTitle: &setTitle,
                destinationFolder: chosenSaveFolder
            )
            saveMessage = message
            showSaveSuccess = true
            isSaved = true
            chosenSaveFolder = nil
            
            // Clean up the draft file after a successful save.
            if let _draftURL = draftFileURL
            {
                do
                {
                    try FileOperations.safeRemoveItem(at: _draftURL)
                }
                catch
                {
                    // if deletion fails, just continue - not critical
                }
                draftFileURL = nil
            }
        }
        catch
        {
            saveMessage = error.localizedDescription
            Sound.error()
            showSaveError = true
            chosenSaveFolder = nil
        }
    }
    
    private func saveSetSilently() -> Bool
    {
        guard let _username = UserSession.currentUsername else
        {
            return false
        }
        commitStagedMediaForDrafts()
        do
        {
            initializeDraftIfNeeded()
            guard let _draftURL = draftFileURL else
            {
                return false
            }
            let _desiredName = sanitizedSetName(setTitle)
            
            var cardsArray: [[String: Any]] = []
            cardsArray.reserveCapacity(cardsToPersist.count)

            for draft in cardsToPersist
            {
                var d: [String: Any] = [
                    "term": attributedStringToMarkdown(draft.term),
                    "definition": attributedStringToMarkdown(draft.definition)
                ]

                if let p = draft.termMediaPath { d["termMediaPath"] = p }
                if let p2 = draft.definitionMediaPath { d["definitionMediaPath"] = p2 }

                cardsArray.append(d)
            }

            let _payload: [String: Any] = [
                "name": _desiredName,
                "cards": cardsArray
            ]
            let _draftData = try JSONSerialization.data(withJSONObject: _payload, options: [.prettyPrinted])
            try _draftData.write(to: _draftURL)
            _ = try NewSetActions.saveSet(
                draftURL: _draftURL,
                desiredName: _desiredName,
                username: _username,
                savedFileURL: &savedFileURL,
                setTitle: &setTitle,
                destinationFolder: chosenSaveFolder
            )
            isSaved = true
            chosenSaveFolder = nil
            
            // Clean up the draft file after a successful save.
            if let _draftURL = draftFileURL
            {
                do
                {
                    try FileOperations.safeRemoveItem(at: _draftURL)
                }
                catch
                {
                }
                draftFileURL = nil
            }
            
            return true
        }
        catch
        {
            return false
        }
    }
    
    private func startGameMode(_ mode: String)
    {
        guard !validCards.isEmpty else
        {
            Sound.error()
            showAlert("Please add at least one flashcard before starting a game.")
            return
        }
        
        if savedFileURL == nil
        {
            pendingGameMode = mode
            showSaveLocationSelector = true
            chosenSaveFolder = nil
            return
        }
        
        if !saveSetSilently()
        {
            Sound.error()
            showAlert("Failed to save the set. Please try again.")
            return
        }
        
        startGameModeAfterSave(mode)
    }
    
    private func startGameModeAfterSave(_ mode: String)
    {
        guard savedFileURL != nil else
        {
            Sound.error()
            showAlert("Set not found. Please save the set first.")
            return
        }
        
        let _set = FlashcardSet(name: setTitle)
        
        if mode == "Flashcard"
        {
            NotificationCenter.default.post(name: .startFlashcardMode, object: _set)
        }
        else if mode == "Quiz"
        {
            NotificationCenter.default.post(name: .startQuizMode, object: _set)
        }
        else if mode == "Blocks"
        {
            NotificationCenter.default.post(name: .startBlocksMode, object: _set)
        }
        else if mode == "Memory Ladder"
        {
            if validCards.count >= 15
            {
                NotificationCenter.default.post(name: .startMemoryLadderMode, object: _set)
            }
            else
            {
                Sound.error()
                showAlert("Memory Ladder requires at least 15 flashcards.")
            }
        }
        else if mode == "Tic Tac Toe"
        {
            NotificationCenter.default.post(name: .startTicTacToeMode, object: _set)
        }
    }

    private func handleGeneratedFlashcards(_ flashcards: [(String, String)])
    {
        var _pairIndex = 0
        
        for _idx in drafts.indices
        {
            let _termBlank = String(drafts[_idx].term.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            let _defBlank = String(drafts[_idx].definition.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            
            if _termBlank && _defBlank && _pairIndex < flashcards.count
            {
                let _term = applyEditorDefaults(AttributedString(flashcards[_pairIndex].0))
                let _definition = applyEditorDefaults(AttributedString(flashcards[_pairIndex].1))
                drafts[_idx].term = _term
                drafts[_idx].definition = _definition
                _pairIndex += 1
            }
        }
        
        while _pairIndex < flashcards.count
        {
            let _term = applyEditorDefaults(AttributedString(flashcards[_pairIndex].0))
            let _definition = applyEditorDefaults(AttributedString(flashcards[_pairIndex].1))
            drafts.append(CardDraft(term: _term, definition: _definition))
            _pairIndex += 1
        }
        
        isSaved = false
    }
    
    private func exportCurrentSet()
    {
        guard isSaved else
        {
            showAlert("Please save this set before exporting.")
            return
        }
        
        guard let _username = UserSession.currentUsername else
        {
            showAlert("You must be signed in to export a set.")
            return
        }
        
        let _setName = setTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if _setName.isEmpty
        {
            showAlert("Please name your set before exporting.")
            return
        }
        
        AllSetsActions.exportSet(_setName, username: _username)
    }
    
    private func combineCurrentSet()
    {
        guard isSaved else
        {
            showAlert("Save this set before combining with others.")
            return
        }
        let _targetName = setTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if _targetName.isEmpty
        {
            showAlert("Please name your set before combining.")
            return
        }
        AllSetsActions.combine(.set(FlashcardSet(name: _targetName)))
    }
    
    private func clearGameData()
    {
        guard let fileURL = savedFileURL else {
            clearDataMessage = "Please save this set before clearing game data."
            showClearDataResult = true
            return
        }
        
        guard let username = UserSession.currentUsername else {
            clearDataMessage = "No user is currently logged in."
            showClearDataResult = true
            return
        }
        
        // Perform the deletion in background
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                _ = try DatabaseManager.ensureDatabaseExists()
            } catch {
                DispatchQueue.main.async {
                    clearDataMessage = "Failed to access database."
                    showClearDataResult = true
                }
                return
            }
            
            guard let db = try? Connection(DatabaseManager.databaseURL.path) else {
                DispatchQueue.main.async {
                    clearDataMessage = "Failed to open database."
                    showClearDataResult = true
                }
                return
            }
            _ = try? db.run("PRAGMA foreign_keys = ON;")
            
            // Get user_id
            var userId: Int64 = 0
            if let row = (try? db.prepare("SELECT id FROM users WHERE username = ? LIMIT 1;", [username]))?.makeIterator().next()
            {
                if let id = row[0] as? Int64
                {
                    userId = id
                }
                else if let id = row[0] as? Int
                {
                    userId = Int64(id)
                }
            }
            
            guard userId != 0 else {
                DispatchQueue.main.async {
                    clearDataMessage = "User not found in database."
                    showClearDataResult = true
                }
                return
            }
            
            // Get set_id
            var setId: Int64 = 0
            if let row = (try? db.prepare("SELECT id FROM flashcard_sets WHERE user_id = ? AND file_path = ? LIMIT 1;", [userId, fileURL.path]))?.makeIterator().next()
            {
                if let id = row[0] as? Int64
                {
                    setId = id
                }
                else if let id = row[0] as? Int
                {
                    setId = Int64(id)
                }
            }
            
            guard setId != 0 else {
                DispatchQueue.main.async {
                    clearDataMessage = "Flashcard set not found in database."
                    showClearDataResult = true
                }
                return
            }
            
            // Delete all game data for this set
            var deletedItems = 0
            
            // 1. Delete flashcard progress
            let deleteFlashcardProgressSQL = """
                DELETE FROM flashcard_progress 
                WHERE user_id = ? AND flashcard_id IN (
                    SELECT id FROM flashcards WHERE set_id = ?
                );
            """
            if let _ = try? db.run(deleteFlashcardProgressSQL, [userId, setId])
            {
                deletedItems += db.changes
            }
            
            // 2. Delete set progress
            if let _ = try? db.run("DELETE FROM set_progress WHERE user_id = ? AND set_id = ?;", [userId, setId])
            {
                deletedItems += db.changes
            }
            
            // 3. Delete Memory Ladder sessions (cascade will handle rounds and round_items)
            if let _ = try? db.run("DELETE FROM ladder_sessions WHERE user_id = ? AND set_id = ?;", [userId, setId])
            {
                deletedItems += db.changes
            }
            
            // 4. Delete game sessions
            if let _ = try? db.run("DELETE FROM game_sessions WHERE user_id = ? AND set_id = ?;", [userId, setId])
            {
                deletedItems += db.changes
            }
            
            // 4b. Delete Quiz sessions
            if let _ = try? db.run("DELETE FROM quiz_sessions WHERE user_id = ? AND set_id = ?;", [userId, setId])
            {
                deletedItems += db.changes
            }

            // 4c. Delete Flashcard Review sessions
            if let _ = try? db.run("DELETE FROM flashcard_review_sessions WHERE user_id = ? AND set_id = ?;", [userId, setId])
            {
                deletedItems += db.changes
            }

            // 5. Delete TicTacToe sessions (cascade will handle ttt_games)
            if let _ = try? db.run("DELETE FROM ttt_sessions WHERE user_id = ? AND set_id = ?;", [userId, setId])
            {
                deletedItems += db.changes
            }
            
            // 6. Delete Blocks sessions
            if let _ = try? db.run("DELETE FROM blocks_sessions WHERE user_id = ? AND set_id = ?;", [userId, setId])
            {
                deletedItems += db.changes
            }
            
            DispatchQueue.main.async {
                Sound.delete()
                clearDataMessage = "Game data has been cleared for this set."
                showClearDataResult = true
            }
        }
    }

    // create a draft file if needed
    private func initializeDraftIfNeeded()
    {
        if draftFileURL != nil { return }
        do
        {
            _ = try DatabaseManager.ensureBaseFolderExists()
            let draftsFolder = DatabaseManager.baseAppSupportURL.appendingPathComponent("Drafts", isDirectory: true)
            if !FileOperations.fileExists(at: draftsFolder)
            {
                try FileOperations.createDirectoryIfNeeded(at: draftsFolder)
            }
            let newURL = draftsFolder.appendingPathComponent(UUID().uuidString).appendingPathExtension("json")
            let payload: [String: Any] = [
                "name": sanitizedSetName(setTitle),
                "cards": cardsToPersist.map { draft in
                    var d: [String: Any] = [
                        "term": attributedStringToMarkdown(draft.term),
                        "definition": attributedStringToMarkdown(draft.definition)
                    ]
                    if let p = draft.termMediaPath { d["termMediaPath"] = p }
                    if let p2 = draft.definitionMediaPath { d["definitionMediaPath"] = p2 }
                    return d
                }
            ]
            let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted])
            try data.write(to: newURL)
            draftFileURL = newURL
        }
        catch {}
    }

    // load set from existing file
    private func loadFromExistingSet(_ set: FlashcardSet)
    {
        guard let setURL = UserSession.getSetURL(for: set.name) else { return }
        do
        {
            let data = try Data(contentsOf: setURL)
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            {
                let name = (json["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                setTitle = (name?.isEmpty == false) ? name! : set.name
                
                let loaded = MarkupParser.loadCardDraftsFromJSON(fileURL: setURL)
                let finalLoaded = loaded.count < 3 ?
                    loaded + Array(repeating: CardDraft(term: AttributedString(""), definition: AttributedString("")), count: 3 - loaded.count) :
                    loaded
                
                drafts = finalLoaded
                // Set the savedFileURL to indicate this is an existing set being edited
                savedFileURL = setURL
                isSaved = true
                DispatchQueue.main.async {
                    loadDifficultyLevel()
                }
            }
        }
        catch
        {
            initializeDraftIfNeeded()
        }
    }

    // parse saved markup into attributed string
    private func parseSavedMarkup(_ s: String) -> AttributedString
    {
        struct FormatState
        {
            var bold = false
            var italic = false
            var underline = false
            var strike = false
            var highlight: Color? = nil
            var textColor: Color? = nil
            var sub = false
            var sup = false
        }
        func flush(_ buffer: inout String, into out: inout AttributedString, using state: FormatState)
        {
            guard !buffer.isEmpty else { return }
            var chunk = AttributedString(buffer)
            let range = chunk.startIndex..<chunk.endIndex
            var intent: InlinePresentationIntent = []
            if state.bold { intent.insert(.stronglyEmphasized) }
            if state.italic { intent.insert(.emphasized) }
            if !intent.isEmpty { chunk[range].inlinePresentationIntent = intent }
            if state.underline { chunk[range].underlineStyle = .single }
            if state.strike { chunk[range].strikethroughStyle = .single }
            if let h = state.highlight { chunk[range].backgroundColor = h }
            if let c = state.textColor { chunk[range].foregroundColor = c }
            if state.sub { chunk[range].baselineOffset = -3 }
            if state.sup { chunk[range].baselineOffset = 3 }
            out.append(chunk)
            buffer.removeAll(keepingCapacity: true)
        }
        func parseCSSColorName(_ name: Substring) -> Color?
        {
            switch name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            {
            case "yellow": return .yellow
            case "green": return .green
            case "pink": return .pink
            case "blue": return .blue
            default: return nil
            }
        }
        var out = AttributedString("")
        var state = FormatState()
        let chars = Array(s)
        var i = 0
        var buffer = ""
        func hasPrefix(_ literal: String) -> Bool
        {
            guard i + literal.count <= chars.count else { return false }
            return String(chars[i..<(i + literal.count)]) == literal
        }
        func advance(_ n: Int) { i += n }
        while i < chars.count
        {
            if hasPrefix("\\*") { buffer.append("*"); advance(2); continue }
            if hasPrefix("\\~") { buffer.append("~"); advance(2); continue }
            if hasPrefix("&lt;") { buffer.append("<"); advance(4); continue }
            if hasPrefix("&gt;") { buffer.append(">"); advance(4); continue }
            if hasPrefix("**") { flush(&buffer, into: &out, using: state); state.bold.toggle(); advance(2); continue }
            if hasPrefix("~~") { flush(&buffer, into: &out, using: state); state.strike.toggle(); advance(2); continue }
            if hasPrefix("*") { flush(&buffer, into: &out, using: state); state.italic.toggle(); advance(1); continue }
            if hasPrefix("<u>") { flush(&buffer, into: &out, using: state); state.underline = true; advance(3); continue }
            if hasPrefix("</u>") { flush(&buffer, into: &out, using: state); state.underline = false; advance(4); continue }
            if hasPrefix("<mark")
            {
                let start = i
                var j = i
                while j < chars.count && chars[j] != ">" { j += 1 }
                if j < chars.count
                {
                    let tag = String(chars[start...j])
                    flush(&buffer, into: &out, using: state)
                    if let styleRange = tag.range(of: "style=\"background-color:")
                    {
                        let after = tag[styleRange.upperBound...]
                        if let endQuote = after.firstIndex(of: "\"")
                        {
                            let colorName = after[..<endQuote]
                            state.highlight = parseCSSColorName(colorName) ?? .yellow
                        }
                        else
                        {
                            state.highlight = .yellow
                        }
                    }
                    else
                    {
                        state.highlight = .yellow
                    }
                    i = j + 1
                    continue
                }
            }
            if hasPrefix("</mark>") { flush(&buffer, into: &out, using: state); state.highlight = nil; advance(7); continue }
            if hasPrefix("<sub>") { flush(&buffer, into: &out, using: state); state.sub = true; state.sup = false; advance(5); continue }
            if hasPrefix("</sub>") { flush(&buffer, into: &out, using: state); state.sub = false; advance(6); continue }
            if hasPrefix("<sup>") { flush(&buffer, into: &out, using: state); state.sup = true; state.sub = false; advance(5); continue }
            if hasPrefix("</sup>") { flush(&buffer, into: &out, using: state); state.sup = false; advance(6); continue }
            if hasPrefix("<span")
            {
                let start = i
                var j = i
                while j < chars.count && chars[j] != ">" { j += 1 }
                if j < chars.count
                {
                    let tag = String(chars[start...j])
                    if let styleRange = tag.range(of: "style=\"color:")
                    {
                        let after = tag[styleRange.upperBound...]
                        if let endQuote = after.firstIndex(of: "\"")
                        {
                            let colorName = after[..<endQuote]
                            flush(&buffer, into: &out, using: state)
                            state.textColor = parseCSSColorName(colorName)
                            i = j + 1
                            continue
                        }
                    }
                    else if let bgRange = tag.range(of: "style=\"background-color:")
                    {
                        let after = tag[bgRange.upperBound...]
                        if let endQuote = after.firstIndex(of: "\"")
                        {
                            let colorName = after[..<endQuote]
                            flush(&buffer, into: &out, using: state)
                            state.highlight = parseCSSColorName(colorName)
                            i = j + 1
                            continue
                        }
                    }
                }
            }
            if hasPrefix("</span>") { flush(&buffer, into: &out, using: state); state.textColor = nil; state.highlight = nil; advance(7); continue }
            buffer.append(chars[i])
            advance(1)
        }
        flush(&buffer, into: &out, using: state)
        return applyEditorDefaults(out)
    }

    // apply default font and color to attributed string
    private func applyEditorDefaults(_ a: AttributedString) -> AttributedString
    {
        var out = a
        for run in out.runs
        {
            let range = run.range
            if run.attributes.font == nil
            {
                out[range].font = .system(size: 18)
            }
            if run.attributes.foregroundColor == nil
            {
                out[range].foregroundColor = .white
            }
        }
        return out
    }

    // apply defaults to all drafts
    private func applyDefaultsToAllDrafts()
    {
        var newDrafts: [CardDraft] = []
        newDrafts.reserveCapacity(drafts.count)

        for draft in drafts
        {
            let updated = CardDraft(
                term: applyEditorDefaults(draft.term),
                definition: applyEditorDefaults(draft.definition),
                termMediaPath: draft.termMediaPath,
                definitionMediaPath: draft.definitionMediaPath,
                stagedTermSourceURL: draft.stagedTermSourceURL,
                stagedDefSourceURL: draft.stagedDefSourceURL
            )
            newDrafts.append(updated)
        }

        drafts = newDrafts
    }

    // handle drag and drop reordering
    @discardableResult
    private func handleDrop(providers: [NSItemProvider], targetIndex: Int) -> Bool
    {
        let typeId = UTType.plainText.identifier
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(typeId) }) else
        {
            return false
        }
        provider.loadItem(forTypeIdentifier: typeId, options: nil)
        { item, _ in
            let text: String?
            if let data = item as? Data
            {
                text = String(data: data, encoding: .utf8)
            }
            else if let str = item as? String
            {
                text = str
            }
            else if let ns = item as? NSString
            {
                text = ns as String
            }
            else
            {
                text = nil
            }
            guard let text, let uuid = UUID(uuidString: text) else { return }
            DispatchQueue.main.async
            {
                moveDraft(withID: uuid, to: targetIndex)
            }
        }
        return true
    }

    // move draft to new index
    private func moveDraft(withID id: UUID, to targetIndex: Int)
    {
        guard let fromIndex = drafts.firstIndex(where: { $0.id == id }) else { return }
        if fromIndex == targetIndex { return }
        var to = targetIndex
        let item = drafts.remove(at: fromIndex)
        if fromIndex < to { to -= 1 }
        to = max(0, min(drafts.count, to))
        drafts.insert(item, at: to)
    }

    // sanitize set name for saving
    private func sanitizedSetName(_ input: String) -> String
    {
        var s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty || s == "." || s == ".." { s = "Untitled Set" }
        s = s.replacingOccurrences(of: "/", with: "-")
        s = s.replacingOccurrences(of: ":", with: "-")
        return s
    }

    // check if attributed string is blank
    private func isBlank(_ a: AttributedString) -> Bool
    {
        String(a.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // convert attributed string to markdown
    private func attributedStringToMarkdown(_ a: AttributedString) -> String
    {
        var result = ""
        var openBold = false
        var openItalic = false
        var openUnderline = false
        var openStrike = false
        var openHighlight = false
        var openHighlightName: String? = nil
        var openTextColorName: String? = nil
        var openSub = false
        var openSup = false
        for run in a.runs
        {
            let isBold = isBoldAttributes(run)
            let isItalic = isItalicAttributes(run)
            let isUnderline = isUnderlineAttributes(run)
            let isStrike = isStrikethroughAttributes(run)
            let isHighlight = isHighlightAttributes(run)
            let highlightName = backgroundColorName(run)
            let currentColorName = textColorName(run)
            let isSub = isSubscriptAttributes(run)
            let isSup = isSuperscriptAttributes(run)
            if openItalic && !isItalic { result += "*"; openItalic = false }
            if openBold && !isBold { result += "**"; openBold = false }
            if openSup && !isSup { result += "</sup>"; openSup = false }
            if openSub && !isSub { result += "</sub>"; openSub = false }
            if openUnderline && !isUnderline { result += "</u>"; openUnderline = false }
            if openStrike && !isStrike { result += "~~"; openStrike = false }
            if openHighlight && (!isHighlight || openHighlightName != highlightName) { result += "</mark>"; openHighlight = false; openHighlightName = nil }
            if let openName = openTextColorName, openName != currentColorName || currentColorName == nil
            {
                result += "</span>"; openTextColorName = nil
            }
            if openTextColorName == nil, let name = currentColorName { result += "<span style=\"color: \(name)\">"; openTextColorName = name }
            if isHighlight && (!openHighlight || openHighlightName != highlightName)
            {
                let color = highlightName ?? "yellow"
                result += "<mark style=\"background-color: \(color)\">"
                openHighlight = true
                openHighlightName = color
            }
            if !openUnderline && isUnderline { result += "<u>"; openUnderline = true }
            if !openSub && isSub { result += "<sub>"; openSub = true }
            if !openSup && isSup { result += "<sup>"; openSup = true }
            if !openBold && isBold { result += "**"; openBold = true }
            if !openItalic && isItalic { result += "*"; openItalic = true }
            if !openStrike && isStrike { result += "~~"; openStrike = true }
            var chunk = String(a[run.range].characters)
            chunk = chunk.replacingOccurrences(of: "*", with: "\\*")
            chunk = chunk.replacingOccurrences(of: "<", with: "&lt;")
            chunk = chunk.replacingOccurrences(of: ">", with: "&gt;")
            chunk = chunk.replacingOccurrences(of: "~", with: "\\~")
            result += chunk
        }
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

    // check if run is bold
    private func isBoldAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        if let font = run.attributes.font
        {
            let resolved = font.resolve(in: EnvironmentValues().fontResolutionContext)
            if resolved.isBold { return true }
        }
        if let intent = run.attributes.inlinePresentationIntent, intent.contains(.stronglyEmphasized)
        {
            return true
        }
        return false
    }

    // check if run is italic
    private func isItalicAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        if let font = run.attributes.font
        {
            let resolved = font.resolve(in: EnvironmentValues().fontResolutionContext)
            if resolved.isItalic { return true }
        }
        if let intent = run.attributes.inlinePresentationIntent, intent.contains(.emphasized)
        {
            return true
        }
        return false
    }

    // check if run is underline
    private func isUnderlineAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        run.attributes.underlineStyle != nil
    }

    // check if run is strikethrough
    private func isStrikethroughAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        run.attributes.strikethroughStyle != nil
    }

    // check if run is highlighted
    private func isHighlightAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        run.attributes.backgroundColor != nil
    }

    // check if run is subscript
    private func isSubscriptAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        if let offset = run.attributes.baselineOffset
        {
            return offset < 0
        }
        return false
    }

    // check if run is superscript
    private func isSuperscriptAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        if let offset = run.attributes.baselineOffset
        {
            return offset > 0
        }
        return false
    }

    // get text color name
    private func textColorName(_ run: AttributedString.Runs.Run) -> String?
    {
        if let c = run.attributes.foregroundColor
        {
            return cssColorName(for: c)
        }
        return nil
    }

    // get background color name
    private func backgroundColorName(_ run: AttributedString.Runs.Run) -> String?
    {
        if let c = run.attributes.backgroundColor
        {
            return cssColorName(for: c)
        }
        return nil
    }

    // convert color to css name
    private func cssColorName(for color: Color) -> String?
    {
        switch color
        {
        case .yellow: return "yellow"
        case .green: return "green"
        case .pink: return "pink"
        case .blue: return "blue"
        case .red: return "red"
        case .orange: return "orange"
        default: return nil
        }
    }

    // add a new draft row
    private func addDraft()
    {
        drafts.append(.init(term: applyEditorDefaults(AttributedString("")), definition: applyEditorDefaults(AttributedString(""))))
        isSaved = false
    }
    
    // check if we should auto-add a new card
    private func shouldAutoAddCard() -> Bool
    {
        // Only auto-add if we have at least 3 cards (minimum) and all previous cards have content
        guard drafts.count >= 3 else { return false }
        
        // Prevent rapid-fire auto-adds (debounce for 1 second)
        let now = Date()
        if now.timeIntervalSince(lastAutoAddTime) < 1.0 {
            return false
        }
        
        // Check if all cards except the last one have content in either term or definition
        for i in 0..<(drafts.count - 1) {
            let draft = drafts[i]
            if isBlank(draft.term) && isBlank(draft.definition) {
                return false
            }
        }
        
        return true
    }

    // delete a draft row
    private func deleteDraft(at index: Int)
    {
        guard drafts.indices.contains(index), drafts.count > 3 else { return }
        let removed = drafts[index]
        if let p = removed.termMediaPath, MediaStore.isUnderAppMedia(p) {
            MediaStore.deleteFileIfExists(atPath: p)
        }
        if let p2 = removed.definitionMediaPath, MediaStore.isUnderAppMedia(p2) {
            MediaStore.deleteFileIfExists(atPath: p2)
        }
        drafts.remove(at: index)
        isSaved = false
    }

    // reset UI for new set
    private func newSet()
    {
        for d in drafts {
            if let p = d.termMediaPath, MediaStore.isUnderAppMedia(p) {
                MediaStore.deleteFileIfExists(atPath: p)
            }
            if let p2 = d.definitionMediaPath, MediaStore.isUnderAppMedia(p2) {
                MediaStore.deleteFileIfExists(atPath: p2)
            }
        }
        if let url = draftFileURL
        {
            do
            {
                try FileOperations.safeRemoveItem(at: url)
            }
            catch
            {
            }
        }
        query = ""
        setTitle = "Untitled Set"
        drafts = Array(repeating: .init(term: applyEditorDefaults(AttributedString("")), definition: applyEditorDefaults(AttributedString(""))), count: 3)
        saveMessage = ""
        showSaveSuccess = false
        showSaveError = false
        savedFileURL = nil
        draftFileURL = nil
        initializeDraftIfNeeded()
        isSaved = false
    }

    // New method to load difficulty level from DB
    private func loadDifficultyLevel() {
        guard let username = UserSession.currentUsername else { return }
        // Resolve set file path
        var setURL: URL? = nil
        if let s = editingSet {
            setURL = UserSession.getSetURL(for: s.name)
        } else if let saved = savedFileURL {
            setURL = saved
        }
        guard let setURL else { return }

        DispatchQueue.global(qos: .userInitiated).async {
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
            guard let db = try? Connection(DatabaseManager.databaseURL.path) else { return }
            _ = try? db.run("PRAGMA foreign_keys = ON;")

            // Resolve user id
            var uid: Int64 = 0
            if let row = (try? db.prepare("SELECT id FROM users WHERE username=? LIMIT 1;", [username]))?.makeIterator().next()
            {
                if let id = row[0] as? Int64
                {
                    uid = id
                }
                else if let id = row[0] as? Int
                {
                    uid = Int64(id)
                }
            }
            guard uid != 0 else { return }

            // Resolve set id by file path
            var setId: Int64 = 0
            if let row = (try? db.prepare("SELECT id FROM flashcard_sets WHERE user_id=? AND file_path=? LIMIT 1;", [uid, setURL.path]))?.makeIterator().next()
            {
                if let id = row[0] as? Int64
                {
                    setId = id
                }
                else if let id = row[0] as? Int
                {
                    setId = Int64(id)
                }
            }
            guard setId != 0 else { return }

            // Query avg_difficulty from set_progress
            var avg: Double = 0.0
            if let row = (try? db.prepare("SELECT avg_difficulty FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;", [uid, setId]))?.makeIterator().next()
            {
                if let avgValue = row[0] as? Double
                {
                    avg = avgValue
                }
                else if let avgValue = row[0] as? Int64
                {
                    avg = Double(avgValue)
                }
            }
            DispatchQueue.main.async {
                if avg > 0 {
                    self.difficultyLevelText = DifficultyLabeler.label(forAverage: avg)
                } else {
                    self.difficultyLevelText = "—"
                }
            }
        }
    }
}

// model for a card draft
public struct CardDraft: Identifiable, Hashable
{
    public let id = UUID()
    var term: AttributedString
    var definition: AttributedString
    // paths to any media files (stored in Application Support)
    var termMediaPath: String? = nil
    var definitionMediaPath: String? = nil
    // staged URLs before committing to media store
    var stagedTermSourceURL: URL? = nil
    var stagedDefSourceURL: URL? = nil
}

// row for editing a card draft
private struct CardDraftRow: SwiftUI.View
{
    @SwiftUI.Binding var term: AttributedString
    @SwiftUI.Binding var definition: AttributedString
    // where I keep the file paths for images etc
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
                    .onChange(of: term) { _, newValue in
                        onChanged?()
                        if isLastCard && !isBlank(newValue) {
                            onAutoAdd?()
                        }
                    }
            }
            .padding(16)
            DashedAttachmentBox(
                onTap: { openMediaPicker(for: "term") },
                imagePath: termPreviewPath
            )
                .frame(width: 92, height: 64)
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
                    .onChange(of: definition) { _, newValue in
                        onChanged?()
                        if isLastCard && !isBlank(newValue) {
                            onAutoAdd?()
                        }
                    }
            }
            .padding(16)
            .onChange(of: boldActionTrigger) { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.toggleBold(text: &term, selection: &termSelection)
                case .def: FormattingToolbar.toggleBold(text: &definition, selection: &defSelection)
                default: break
                }
            }
            .onChange(of: italicActionTrigger) { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.toggleItalic(text: &term, selection: &termSelection)
                case .def: FormattingToolbar.toggleItalic(text: &definition, selection: &defSelection)
                default: break
                }
            }
            .onChange(of: underlineActionTrigger) { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.toggleUnderline(text: &term, selection: &termSelection)
                case .def: FormattingToolbar.toggleUnderline(text: &definition, selection: &defSelection)
                default: break
                }
            }
            .onChange(of: strikethroughActionTrigger) { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.toggleStrikethrough(text: &term, selection: &termSelection)
                case .def: FormattingToolbar.toggleStrikethrough(text: &definition, selection: &defSelection)
                default: break
                }
            }
            .onChange(of: highlightActionTrigger) { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.applyHighlight(text: &term, selection: &termSelection, color: highlightColor)
                case .def: FormattingToolbar.applyHighlight(text: &definition, selection: &defSelection, color: highlightColor)
                default: break
                }
            }
            .onChange(of: textColorActionTrigger) { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.applyTextColor(text: &term, selection: &termSelection, color: textColor)
                case .def: FormattingToolbar.applyTextColor(text: &definition, selection: &defSelection, color: textColor)
                default: break
                }
            }
            .onChange(of: subscriptActionTrigger) { _, _ in
                switch focused
                {
                case .term: FormattingToolbar.toggleSubscript(text: &term, selection: &termSelection)
                case .def: FormattingToolbar.toggleSubscript(text: &definition, selection: &defSelection)
                default: break
                }
            }
            .onChange(of: superscriptActionTrigger) { _, _ in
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
                DashedAttachmentBox(
                    onTap: { openMediaPicker(for: "definition") },
                    imagePath: defPreviewPath
                )
                    .frame(width: 96, height: 64)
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
                        // swap text
                        let _tmp = term
                        term = definition
                        definition = _tmp
                        
                        // swap media paths
                        let _tmpMediaPath = termMediaPath
                        termMediaPath = defMediaPath
                        defMediaPath = _tmpMediaPath
                        
                        // swap staged URLs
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
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }

    // simple function to open a file chooser for media files (1 item only)
    private func openMediaPicker(for whereToAttach: String)
    {
        let box = NSOpenPanel()
        box.canChooseFiles = true
        box.canChooseDirectories = false
        box.allowsMultipleSelection = false
        if #available(macOS 12.0, *) {
            box.allowedContentTypes = [UTType.image, UTType.audio, UTType.movie]
        } else {
            box.allowedFileTypes = ["png", "jpg", "jpeg", "gif", "heic", "mp3", "m4a", "wav", "aiff", "mp4", "mov", "m4v"]
        }
        box.title = "Choose a media file for the \(whereToAttach)"
        box.begin { response in
            if response == .OK, let picked = box.url {
                if validatePickedFile(picked) {
                    DispatchQueue.main.async {
                        if whereToAttach == "term" {
                            termStagedURL = picked
                            termMediaPath = nil
                            onChanged?()
                        } else {
                            defStagedURL = picked
                            defMediaPath = nil
                            onChanged?()
                        }
                    }
                }
            }
        }
    }

    // Validate picked file size and type, show alert if invalid
    private func validatePickedFile(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        let imageExts: Set<String> = ["png","jpg","jpeg","gif","heic","heif","tif","tiff","bmp","webp"]
        let audioExts: Set<String> = ["mp3","m4a","wav","aiff","aac","flac","ogg"]
        let videoExts: Set<String> = ["mp4","mov","m4v","avi","mkv","webm"]
        let kind: String
        if imageExts.contains(ext) { kind = "image" }
        else if audioExts.contains(ext) { kind = "audio" }
        else if videoExts.contains(ext) { kind = "video" }
        else { kind = "unknown" }
        let maxImageBytes = 10 * 1024 * 1024
        let maxAudioBytes = 20 * 1024 * 1024
        let maxVideoBytes = 100 * 1024 * 1024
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
            // if the file size is not available, use 0
        }
        if kind == "image" && fileSize > maxImageBytes {
            showAlert("That image is too big (max 10 MB).")
            return false
        }
        if kind == "audio" && fileSize > maxAudioBytes {
            showAlert("That audio file is too big (max 20 MB).")
            return false
        }
        if kind == "video" && fileSize > maxVideoBytes {
            showAlert("That video is too big (max 100 MB).")
            return false
        }
        if kind == "unknown" {
            showAlert("Unsupported file type.")
            return false
        }
        return true
    }

    // very small helper to show a basic alert
    private func showAlert(_ message: String) {
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.messageText = message
            alert.runModal()
        }
    }
}

// dashed box for attachments
private struct DashedAttachmentBox: SwiftUI.View
{
    var onTap: (() -> Void)? = nil
    var imagePath: String? = nil
    
    @State private var videoThumbnail: NSImage? = nil
    @State private var isLoadingVideo: Bool = false
    
    // Computed property for immediate image loading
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
            // Show a thumbnail or placeholder for video files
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
            .onAppear {
                loadVideoThumbnailIfNeeded()
            }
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
    
    private func loadVideoThumbnailIfNeeded() {
        guard videoThumbnail == nil, !isLoadingVideo, let path = imagePath else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            DispatchQueue.main.async { isLoadingVideo = true }
            let asset = AVAsset(url: URL(fileURLWithPath: path))
            let imgGen = AVAssetImageGenerator(asset: asset)
            imgGen.appliesPreferredTrackTransform = true
            let time = CMTime(seconds: 0.5, preferredTimescale: 600)
            var image: NSImage? = nil
            if let cgImage = try? imgGen.copyCGImage(at: time, actualTime: nil) {
                image = NSImage(cgImage: cgImage, size: .zero)
            }
            if let image = image {
                DispatchQueue.main.async { videoThumbnail = image }
            }
            DispatchQueue.main.async { isLoadingVideo = false }
        }
    }
}

// Button style with press state for pill buttons
private struct PillButtonStyle: ButtonStyle {
    @State private var isHovered = false
    
    func makeBody(configuration: Configuration) -> some SwiftUI.View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : (isHovered ? 1.02 : 1.0))
            .brightness(isHovered ? 0.05 : 0.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

// pill button with glass effect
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
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .fill(AppColors.cardBackgroundLight)
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(PillButtonStyle())
    }
}

// Button style with press state for glowing pill buttons
private struct GlowingPillButtonStyle: ButtonStyle {
    @State private var isHovered = false
    
    func makeBody(configuration: Configuration) -> some SwiftUI.View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : (isHovered ? 1.02 : 1.0))
            .brightness(isHovered ? 0.05 : 0.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

private struct GlowingPillButton: SwiftUI.View {
    var title: String
    var systemImage: String = "sparkles"
    var action: () -> Void = {}
    @State private var phase: Double = 0

    var body: some SwiftUI.View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(AppColors.primaryText)
            .padding(.vertical, 10)
            .padding(.horizontal, 16)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .fill(AppColors.cardBackgroundLight)
                    .background(.ultraThinMaterial.opacity(0.08))
            )
            .overlay(
                // Soft glow layer
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .stroke(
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
                // Crisp inner stroke
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                    .stroke(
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
        .onAppear {
            withAnimation(.linear(duration: 4).repeatForever(autoreverses: false)) {
                phase = 360
            }
        }
    }
}

// horizontal stack that wraps items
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

// layout that wraps items to next line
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
