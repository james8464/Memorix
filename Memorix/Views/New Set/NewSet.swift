import SwiftUI
import UniformTypeIdentifiers
import Foundation
import SQLite

final class NewSetViewModel: ObservableObject
{
    let editingSet: FlashcardSet?

    @Published var query = ""
    @Published var drafts: [CardDraft] = Array(repeating: .init(term: AttributedString(""), definition: AttributedString("")), count: 3)
    @Published var setTitle = "Untitled Set"

    @Published var showSaveSuccess = false
    @Published var showSaveError = false
    @Published var saveMessage = ""

    @Published var draftFileURL: URL? = nil
    @Published var savedFileURL: URL? = nil
    @Published var isSaved: Bool = false

    @Published var difficultyLevelText: String = "—"
    @Published var gameModePlayCounts: [String: Int] = [:]

    @Published var boldActionTick = 0
    @Published var italicActionTick = 0
    @Published var underlineActionTick = 0
    @Published var strikeActionTick = 0
    @Published var highlightActionTick = 0
    @Published var selectedHighlightColor: Color = .yellow
    @Published var textColorActionTick = 0
    @Published var selectedTextColor: Color = .red
    @Published var subscriptActionTick = 0
    @Published var superscriptActionTick = 0

    @Published var showImportSheet = false
    @Published var showGenerateSheet = false
    @Published var showSaveLocationSelector = false
    @Published var chosenSaveFolder: URL? = nil
    @Published var pendingGameMode: String? = nil

    @Published var showClearDataConfirmation = false
    @Published var clearDataMessage = ""
    @Published var showClearDataResult = false

    private var lastAutoAddTime: Date = Date.distantPast

    // allows editing an existing set or creating a new one
    init(editingSet: FlashcardSet?)
    {
        self.editingSet = editingSet
    }

    // identifies drafts that contain both a term and a definition
    var validCards: [CardDraft]
    {
        var _cards: [CardDraft] = []

        for _draft in drafts
        {
            if !isBlank(_draft.term) && !isBlank(_draft.definition)
            {
                _cards.append(_draft)
            }
        }

        return _cards
    }

    // identifies drafts that contain any user content
    var cardsToPersist: [CardDraft]
    {
        var _cards: [CardDraft] = []

        for _draft in drafts
        {
            if !(isBlank(_draft.term) && isBlank(_draft.definition))
            {
                _cards.append(_draft)
            }
        }

        return _cards
    }

    // exposes the number of complete cards
    var cardCount: Int
    {
        return validCards.count
    }

    // prepares drafts and loads persisted metadata
    func onAppear()
    {
        if let s = editingSet
        {
            // loads an existing set from disk
            loadFromExistingSet(s)
        }
        else
        {
            // creates a fresh draft for new sets
            initializeDraftIfNeeded()
        }

        // normalises editor styling for all drafts
        applyDefaultsToAllDrafts()
        // fetches difficulty metadata for display
        loadDifficultyLevel()
        // fetches play counts for each game mode
        loadGameModePlayCounts()
    }

    // flags the set as having unsaved changes
    func markDirty()
    {
        isSaved = false
    }

    // automatically appends a new card during continuous entry
    func autoAddIfNeeded()
    {
        if shouldAutoAddCard()
        {
            lastAutoAddTime = Date()
            addDraft()
        }
    }

    func handleSaveRequested()
    {
        if savedFileURL == nil
        {
            showSaveLocationSelector = true
        }
        else
        {
            saveSet()
        }
    }

    func confirmSaveLocation(_ folder: URL)
    {
        showSaveLocationSelector = false
        chosenSaveFolder = folder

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
    }

    func cancelSaveLocation()
    {
        showSaveLocationSelector = false
        pendingGameMode = nil
    }

    func importPairs(_ pairs: [(String, String)])
    {
        var _pairIndex = 0

        // fills empty slots in existing drafts first
        for _idx in drafts.indices
        {
            let _termBlank = String(drafts[_idx].term.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            let _defBlank = String(drafts[_idx].definition.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

            if _termBlank && _defBlank && _pairIndex < pairs.count
            {
                let _term = applyEditorDefaults(AttributedString(pairs[_pairIndex].0))
                let _definition = applyEditorDefaults(AttributedString(pairs[_pairIndex].1))
                drafts[_idx].term = _term
                drafts[_idx].definition = _definition
                _pairIndex += 1
            }
        }

        // appends additional cards if required
        while _pairIndex < pairs.count
        {
            let _term = applyEditorDefaults(AttributedString(pairs[_pairIndex].0))
            let _definition = applyEditorDefaults(AttributedString(pairs[_pairIndex].1))
            drafts.append(CardDraft(term: _term, definition: _definition))
            _pairIndex += 1
        }

        isSaved = false
    }

    func addDraft()
    {
        drafts.append(.init(term: applyEditorDefaults(AttributedString("")), definition: applyEditorDefaults(AttributedString(""))))
        isSaved = false
    }

    // determines if a new empty card should be created automatically
    private func shouldAutoAddCard() -> Bool
    {
        guard drafts.count >= 3 else
        {
            return false
        }

        // prevents rapid repeated inserts
        let _now = Date()
        if _now.timeIntervalSince(lastAutoAddTime) < 1.0
        {
            return false
        }

        // only triggers if all previous cards are filled
        for _i in 0..<(drafts.count - 1)
        {
            let _draft = drafts[_i]
            if isBlank(_draft.term) && isBlank(_draft.definition)
            {
                return false
            }
        }

        return true
    }

    // removes a draft and deletes any owned media files
    func deleteDraft(at index: Int)
    {
        guard drafts.indices.contains(index), drafts.count > 3 else
        {
            return
        }

        let _removed = drafts[index]

        if let _p = _removed.termMediaPath, MediaStore.isUnderAppMedia(_p)
        {
            MediaStore.deleteFileIfExists(atPath: _p)
        }

        if let _p2 = _removed.definitionMediaPath, MediaStore.isUnderAppMedia(_p2)
        {
            MediaStore.deleteFileIfExists(atPath: _p2)
        }

        drafts.remove(at: index)
        isSaved = false
    }

    func newSet()
    {
        // deletes any media files owned by this draft
        for d in drafts
        {
            if let p = d.termMediaPath, MediaStore.isUnderAppMedia(p)
            {
                MediaStore.deleteFileIfExists(atPath: p)
            }
            if let p2 = d.definitionMediaPath, MediaStore.isUnderAppMedia(p2)
            {
                MediaStore.deleteFileIfExists(atPath: p2)
            }
        }

        // removes the temporary draft file
        if let _url = draftFileURL
        {
            do
            {
                try FileOperations.safeRemoveItem(at: _url)
            }
            catch
            {
            }
        }

        // resets all editor state to defaults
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

    // supports drag reordering of cards using text identifiers
    func handleDrop(providers: [NSItemProvider], targetIndex: Int) -> Bool
    {
        let _typeId = UTType.plainText.identifier

        guard let _provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(_typeId) }) else
        {
            return false
        }

        _provider.loadItem(forTypeIdentifier: _typeId, options: nil)
        { item, _ in
            let _text: String?

            if let _data = item as? Data { _text = String(data: _data, encoding: .utf8) }
            else if let _str = item as? String { _text = _str }
            else if let _ns = item as? NSString { _text = _ns as String }
            else { _text = nil }

            guard let _text, let _uuid = UUID(uuidString: _text) else
            {
                return
            }

            DispatchQueue.main.async
            {
                self.moveDraft(withID: _uuid, to: targetIndex)
            }
        }

        return true
    }

    private func moveDraft(withID id: UUID, to targetIndex: Int)
    {
        guard let _fromIndex = drafts.firstIndex(where: { $0.id == id }) else
        {
            return
        }

        if _fromIndex == targetIndex
        {
            return
        }

        var _to = targetIndex
        let _item = drafts.remove(at: _fromIndex)

        // corrects insertion offset if moving downward
        if _fromIndex < _to
        {
            _to -= 1
        }

        _to = max(0, min(drafts.count, _to))
        drafts.insert(_item, at: _to)
    }

    // produces a filesystem-safe set name
    private func sanitizedSetName(_ input: String) -> String
    {
        var _s = input.trimmingCharacters(in: .whitespacesAndNewlines)

        if _s.isEmpty || _s == "." || _s == ".."
        {
            _s = "Untitled Set"
        }

        _s = _s.replacingOccurrences(of: "/", with: "-")
        _s = _s.replacingOccurrences(of: ":", with: "-")
        return _s
    }

    // checks if an attributed string is blank for user-facing purposes
    func isBlank(_ a: AttributedString) -> Bool
    {
        String(a.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // handles temporary media attachment state
    private func commitStagedMediaForDrafts()
    {
        for _i in drafts.indices
        {
            if let _src = drafts[_i].stagedTermSourceURL
            {
                let _newPath = MediaStore.commitIfStaged(path: _src.path)
                drafts[_i].termMediaPath = _newPath
                drafts[_i].stagedTermSourceURL = nil
            }
            if let _src = drafts[_i].stagedDefSourceURL
            {
                let _newPath = MediaStore.commitIfStaged(path: _src.path)
                drafts[_i].definitionMediaPath = _newPath
                drafts[_i].stagedDefSourceURL = nil
            }
        }
    }

    // persists the current set to disk

    // performs a full validated save and provides user feedback
    func saveSet()
    {
        guard let username = UserSession.currentUsername else
        {
            saveMessage = "You must be signed in to save a flashcard set."
            Sound.error()
            showSaveError = true
            return
        }

        // finalises any staged media attachments
        commitStagedMediaForDrafts()

        do
        {
            initializeDraftIfNeeded()
            guard let draftURL = draftFileURL else { throw NSError(domain: "NewSetView", code: 1) }

            // serialises the set to disk as a JSON payload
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

            // promotes the draft to a saved set file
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

            // removes the temporary draft file after save
            if let _draftURL = draftFileURL
            {
                do { try FileOperations.safeRemoveItem(at: _draftURL) } catch {}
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

    // saves the set without any UI feedback for internal flows
    private func saveSetSilently() -> Bool
    {
        guard let _username = UserSession.currentUsername else { return false }

        commitStagedMediaForDrafts()

        do
        {
            initializeDraftIfNeeded()
            guard let _draftURL = draftFileURL else { return false }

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

            if let _draftURL = draftFileURL
            {
                do { try FileOperations.safeRemoveItem(at: _draftURL) } catch {}
                draftFileURL = nil
            }

            return true
        }
        catch
        {
            return false
        }
    }

    // launches interactive study modes

    // validates and launches the requested study mode
    func startGameMode(_ mode: String)
    {
        guard !validCards.isEmpty else
        {
            Sound.error()
            showBasicAlert("Please add at least one flashcard before starting a game.")
            return
        }

        // enforces save before launching game mode if not yet saved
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
            showBasicAlert("Failed to save the set. Please try again.")
            return
        }

        startGameModeAfterSave(mode)
    }

    // dispatches notifications to start the appropriate game mode
    private func startGameModeAfterSave(_ mode: String)
    {
        guard savedFileURL != nil else
        {
            Sound.error()
            showBasicAlert("Set not found. Please save the set first.")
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
                showBasicAlert("Memory Ladder requires at least 15 flashcards.")
            }
        }
        else if mode == "Tic Tac Toe"
        {
            NotificationCenter.default.post(name: .startTicTacToeMode, object: _set)
        }
    }

    // merges AI-generated flashcards into the current drafts
    func handleGeneratedFlashcards(_ flashcards: [(String, String)])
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

    // exports the current set for sharing
    func exportCurrentSet()
    {
        guard isSaved else
        {
            showBasicAlert("Please save this set before exporting.")
            return
        }

        guard let _username = UserSession.currentUsername else
        {
            showBasicAlert("You must be signed in to export a set.")
            return
        }

        let _setName = setTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if _setName.isEmpty
        {
            showBasicAlert("Please name your set before exporting.")
            return
        }

        AllSetsActions.exportSet(_setName, username: _username)
    }

    // merges the current set with other sets
    func combineCurrentSet()
    {
        guard isSaved else
        {
            showBasicAlert("Save this set before combining with others.")
            return
        }

        let _targetName = setTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if _targetName.isEmpty
        {
            showBasicAlert("Please name your set before combining.")
            return
        }

        AllSetsActions.combine(.set(FlashcardSet(name: _targetName)))
    }

    // removes all progress and history for this set
    // removes all user progress and history for this set
    func clearGameData()
    {
        guard let _fileURL = savedFileURL else
        {
            clearDataMessage = "Please save this set before clearing game data."
            showClearDataResult = true
            return
        }
        guard let _username = UserSession.currentUsername else
        {
            clearDataMessage = "No user is currently logged in."
            showClearDataResult = true
            return
        }
        DispatchQueue.global(qos: .userInitiated).async
        {
            // resolves user and set ids from the database
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                DispatchQueue.main.async
                {
                    self.clearDataMessage = "Failed to access database."
                    self.showClearDataResult = true
                }
                return
            }
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                DispatchQueue.main.async
                {
                    self.clearDataMessage = "Failed to open database."
                    self.showClearDataResult = true
                }
                return
            }
            do
            {
                try _db.run("PRAGMA foreign_keys = ON;")
            }
            catch
            {
            }
            var _userId: Int64 = 0
            if let _row = (try? _db.prepare("SELECT id FROM users WHERE username = ? LIMIT 1;", [_username]))?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64 { _userId = _id }
                else if let _id = _row[0] as? Int { _userId = Int64(_id) }
            }
            guard _userId != 0 else
            {
                DispatchQueue.main.async
                {
                    self.clearDataMessage = "User not found in database."
                    self.showClearDataResult = true
                }
                return
            }
            var _setId: Int64 = 0
            if let _row = (try? _db.prepare("SELECT id FROM flashcard_sets WHERE user_id = ? AND file_path = ? LIMIT 1;", [_userId, _fileURL.path]))?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64 { _setId = _id }
                else if let _id = _row[0] as? Int { _setId = Int64(_id) }
            }
            guard _setId != 0 else
            {
                DispatchQueue.main.async
                {
                    self.clearDataMessage = "Flashcard set not found in database."
                    self.showClearDataResult = true
                }
                return
            }
            // deletes all progress and session data for this set
            let _deleteFlashcardProgressSQL = """
                DELETE FROM flashcard_progress
                WHERE user_id = ? AND flashcard_id IN (
                    SELECT id FROM flashcards WHERE set_id = ?
                );
            """
            do
            {
                try _db.run(_deleteFlashcardProgressSQL, [_userId, _setId])
            }
            catch
            {
            }
            
            do
            {
                try _db.run("DELETE FROM set_progress WHERE user_id = ? AND set_id = ?;", [_userId, _setId])
            }
            catch
            {
            }
            
            do
            {
                try _db.run("DELETE FROM ladder_sessions WHERE user_id = ? AND set_id = ?;", [_userId, _setId])
            }
            
            catch
            {
            }
            
            do
            {
                try _db.run("DELETE FROM game_sessions WHERE user_id = ? AND set_id = ?;", [_userId, _setId])
            }
            catch
            {
            }
            
            do
            {
                try _db.run("DELETE FROM quiz_sessions WHERE user_id = ? AND set_id = ?;", [_userId, _setId])
            }
            catch
            {
            }
            
            do
            {
                try _db.run("DELETE FROM flashcard_review_sessions WHERE user_id = ? AND set_id = ?;", [_userId, _setId])
            }
            catch
            {
            }
            
            do
            {
                try _db.run("DELETE FROM ttt_sessions WHERE user_id = ? AND set_id = ?;", [_userId, _setId])
            }
            catch
            {
            }
            
            do
            {
                try _db.run("DELETE FROM blocks_sessions WHERE user_id = ? AND set_id = ?;", [_userId, _setId])
            }
            catch
            {
            }
            DispatchQueue.main.async
            {
                Sound.delete()
                self.clearDataMessage = "Game data has been cleared for this set."
                self.showClearDataResult = true
            }
        }
    }

    // creates a draft file if none exists
    private func initializeDraftIfNeeded()
    {
        if draftFileURL != nil
        {
            return
        }
        do
        {
            _ = try DatabaseManager.ensureBaseFolderExists()
            let _draftsFolder = DatabaseManager.baseAppSupportURL.appendingPathComponent("Drafts", isDirectory: true)
            if !FileOperations.fileExists(at: _draftsFolder)
            {
                try FileOperations.createDirectoryIfNeeded(at: _draftsFolder)
            }
            let _newURL = _draftsFolder.appendingPathComponent(UUID().uuidString).appendingPathExtension("json")
            var _cardsArr: [[String: Any]] = []
            for _draft in cardsToPersist
            {
                var _d: [String: Any] = [
                    "term": attributedStringToMarkdown(_draft.term),
                    "definition": attributedStringToMarkdown(_draft.definition)
                ]
                if let _p = _draft.termMediaPath { _d["termMediaPath"] = _p }
                if let _p2 = _draft.definitionMediaPath { _d["definitionMediaPath"] = _p2 }
                _cardsArr.append(_d)
            }
            let _payload: [String: Any] = [
                "name": sanitizedSetName(setTitle),
                "cards": _cardsArr
            ]
            let _data = try JSONSerialization.data(withJSONObject: _payload, options: [.prettyPrinted])
            try _data.write(to: _newURL)
            draftFileURL = _newURL
        }
        catch
        {
        }
    }

    // loads a saved set into editable drafts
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
                let finalLoaded = loaded.count < 3 ? loaded + Array(repeating: CardDraft(term: AttributedString(""), definition: AttributedString("")), count: 3 - loaded.count) : loaded

                drafts = finalLoaded
                savedFileURL = setURL
                isSaved = true

                DispatchQueue.main.async
                {
                    self.loadDifficultyLevel()
                }
            }
        }
        catch
        {
            initializeDraftIfNeeded()
        }
    }

    // loads and displays set difficulty
    private func loadDifficultyLevel()
    {
        guard let _username = UserSession.currentUsername else { return }
        var _setURL: URL? = nil
        if let _s = editingSet
        {
            _setURL = UserSession.getSetURL(for: _s.name)
        }
        else if let _saved = savedFileURL
        {
            _setURL = _saved
        }
        guard let _setURL else { return }
        DispatchQueue.global(qos: .userInitiated).async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                return
            }
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else { return }
            do
            {
                try _db.run("PRAGMA foreign_keys = ON;")
            }
            catch
            {
            }
            var _uid: Int64 = 0
            if let _row = (try? _db.prepare("""
                SELECT id
                FROM users
                WHERE username=?
                LIMIT 1;
                """, [_username]))?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64 { _uid = _id }
                else if let _id = _row[0] as? Int { _uid = Int64(_id) }
            }
            guard _uid != 0 else { return }
            var _setId: Int64 = 0
            if let _row = (try? _db.prepare("""
                SELECT id
                FROM flashcard_sets
                WHERE user_id=? AND file_path=?
                LIMIT 1;
                """, [_uid, _setURL.path]))?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64 { _setId = _id }
                else if let _id = _row[0] as? Int { _setId = Int64(_id) }
            }
            guard _setId != 0 else { return }
            var _avg: Double = 0.0
            if let _row = (try? _db.prepare("""
                SELECT avg_difficulty
                FROM set_progress
                WHERE user_id=? AND set_id=?
                LIMIT 1;
                """, [_uid, _setId]))?.makeIterator().next()
            {
                var _avgValue: Double? = nil
                if let v = _row[0] as? Double { _avgValue = v }
                else if let v = _row[0] as? Int64 { _avgValue = Double(v) }
                if let v = _avgValue { _avg = v }
            }
            DispatchQueue.main.async
            {
                if _avg > 0
                {
                    self.difficultyLevelText = DifficultyLabeler.label(forAverage: _avg)
                }
                else
                {
                    self.difficultyLevelText = "—"
                }
            }
        }
    }

    // loads play counts for each game mode
    private func loadGameModePlayCounts()
    {
        guard let _username = UserSession.currentUsername else { return }
        var _setURL: URL? = nil
        if let _s = editingSet
        {
            _setURL = UserSession.getSetURL(for: _s.name)
        }
        else if let _saved = savedFileURL
        {
            _setURL = _saved
        }
        guard let _setURL else { return }
        DispatchQueue.global(qos: .userInitiated).async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                return
            }
            guard let _db = try? Connection(DatabaseManager.databaseURL.path) else { return }
            do
            {
                try _db.run("PRAGMA foreign_keys = ON;")
            }
            catch
            {
            }
            var _uid: Int64 = 0
            if let _row = (try? _db.prepare("""
                SELECT id
                FROM users
                WHERE username=?
                LIMIT 1;
                """, [_username]))?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64 { _uid = _id }
                else if let _id = _row[0] as? Int { _uid = Int64(_id) }
            }
            guard _uid != 0 else { return }
            var _setId: Int64 = 0
            if let _row = (try? _db.prepare("""
                SELECT id
                FROM flashcard_sets
                WHERE user_id=? AND file_path=?
                LIMIT 1;
                """, [_uid, _setURL.path]))?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64 { _setId = _id }
                else if let _id = _row[0] as? Int { _setId = Int64(_id) }
            }
            guard _setId != 0 else { return }
            var _counts: [String: Int] = [:]
            let _modes = [
                ("Flashcard", "flashcard_review_sessions"),
                ("Quiz", "quiz_sessions"),
                ("Blocks", "blocks_sessions"),
                ("Memory Ladder", "ladder_sessions"),
                ("Tic Tac Toe", "ttt_sessions")
            ]
            for (_modeName, _tableName) in _modes
            {
                let _countSQL = """
                SELECT COUNT(*)
                FROM \(_tableName)
                WHERE user_id = ?
                  AND set_id = ?
                  AND ended_at IS NOT NULL;
                """
                if let _row = (try? _db.prepare(_countSQL, [_uid, _setId]))?.makeIterator().next()
                {
                    var _count: Int? = nil
                    if let v = _row[0] as? Int64, v > 0
                    {
                        _count = Int(v)
                    }
                    else if let v = _row[0] as? Int, v > 0
                    {
                        _count = v
                    }
                    if let v = _count
                    {
                        _counts[_modeName] = v
                    }
                }
            }
            DispatchQueue.main.async
            {
                self.gameModePlayCounts = _counts
            }
        }
    }

    // formatting defaults

    // applies default text styling to a single attributed string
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

    // normalises all card drafts to editor defaults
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

    // converts attributed string to markdown
    // converts rich text to portable markdown markup
    private func attributedStringToMarkdown(_ a: AttributedString) -> String
    {
        // state tracking
        var _result = ""
        var _openBold = false
        var _openItalic = false
        var _openUnderline = false
        var _openStrike = false
        var _openHighlight = false
        var _openHighlightName: String? = nil
        var _openTextColorName: String? = nil
        var _openSub = false
        var _openSup = false

        // run iteration
        for _run in a.runs
        {
            let _isBold = isBoldAttributes(_run)
            let _isItalic = isItalicAttributes(_run)
            let _isUnderline = isUnderlineAttributes(_run)
            let _isStrike = isStrikethroughAttributes(_run)
            let _isHighlight = isHighlightAttributes(_run)
            let _highlightName = backgroundColorName(_run)
            let _currentColorName = textColorName(_run)
            let _isSub = isSubscriptAttributes(_run)
            let _isSup = isSuperscriptAttributes(_run)

            if _openItalic && !_isItalic
            {
                _result += "*"
                _openItalic = false
            }
            if _openBold && !_isBold
            {
                _result += "**"
                _openBold = false
            }
            if _openSup && !_isSup
            {
                _result += "</sup>"
                _openSup = false
            }
            if _openSub && !_isSub
            {
                _result += "</sub>"
                _openSub = false
            }
            if _openUnderline && !_isUnderline
            {
                _result += "</u>"
                _openUnderline = false
            }
            if _openStrike && !_isStrike
            {
                _result += "~~"
                _openStrike = false
            }
            if _openHighlight && (!_isHighlight || _openHighlightName != _highlightName)
            {
                _result += "</mark>"
                _openHighlight = false
                _openHighlightName = nil
            }
            if let _openName = _openTextColorName, _openName != _currentColorName || _currentColorName == nil
            {
                _result += "</span>"
                _openTextColorName = nil
            }
            if _openTextColorName == nil, let _name = _currentColorName
            {
                _result += "<span style=\"color: \(_name)\">"
                _openTextColorName = _name
            }
            if _isHighlight && (!_openHighlight || _openHighlightName != _highlightName)
            {
                let _color = _highlightName ?? "yellow"
                _result += "<mark style=\"background-color: \(_color)\">"
                _openHighlight = true
                _openHighlightName = _color
            }
            if !_openUnderline && _isUnderline
            {
                _result += "<u>"
                _openUnderline = true
            }
            if !_openSub && _isSub
            {
                _result += "<sub>"
                _openSub = true
            }
            if !_openSup && _isSup
            {
                _result += "<sup>"
                _openSup = true
            }
            if !_openBold && _isBold
            {
                _result += "**"
                _openBold = true
            }
            if !_openItalic && _isItalic
            {
                _result += "*"
                _openItalic = true
            }
            if !_openStrike && _isStrike
            {
                _result += "~~"
                _openStrike = true
            }
            var _chunk = String(a[_run.range].characters)
            _chunk = _chunk.replacingOccurrences(of: "*", with: "\\*")
            _chunk = _chunk.replacingOccurrences(of: "<", with: "&lt;")
            _chunk = _chunk.replacingOccurrences(of: ">", with: "&gt;")
            _chunk = _chunk.replacingOccurrences(of: "~", with: "\\~")
            _result += _chunk
        }

        // cleanup of open markers
        if _openItalic { _result += "*" }
        if _openBold { _result += "**" }
        if _openStrike { _result += "~~" }
        if _openSup { _result += "</sup>" }
        if _openSub { _result += "</sub>" }
        if _openUnderline { _result += "</u>" }
        if _openHighlight { _result += "</mark>" }
        if _openTextColorName != nil { _result += "</span>" }
        return _result
    }

    private func isBoldAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        if let font = run.attributes.font
        {
            let resolved = font.resolve(in: EnvironmentValues().fontResolutionContext)
            if resolved.isBold { return true }
        }
        if let intent = run.attributes.inlinePresentationIntent, intent.contains(.stronglyEmphasized) { return true }
        return false
    }

    private func isItalicAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        if let font = run.attributes.font
        {
            let resolved = font.resolve(in: EnvironmentValues().fontResolutionContext)
            if resolved.isItalic { return true }
        }
        if let intent = run.attributes.inlinePresentationIntent, intent.contains(.emphasized) { return true }
        return false
    }

    private func isUnderlineAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        run.attributes.underlineStyle != nil
    }

    private func isStrikethroughAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        run.attributes.strikethroughStyle != nil
    }

    private func isHighlightAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        run.attributes.backgroundColor != nil
    }

    private func isSubscriptAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        if let offset = run.attributes.baselineOffset { return offset < 0 }
        return false
    }

    private func isSuperscriptAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        if let offset = run.attributes.baselineOffset { return offset > 0 }
        return false
    }

    private func textColorName(_ run: AttributedString.Runs.Run) -> String?
    {
        if let c = run.attributes.foregroundColor { return cssColorName(for: c) }
        return nil
    }

    private func backgroundColorName(_ run: AttributedString.Runs.Run) -> String?
    {
        if let c = run.attributes.backgroundColor { return cssColorName(for: c) }
        return nil
    }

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

    // saved markup to attributed

    // reconstructs styled text from stored markup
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
            case "red": return .red
            case "orange": return .orange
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

    // alerts

    // presents a blocking alert to the user
    private func showBasicAlert(_ message: String)
    {
        DispatchQueue.main.async
        {
            let alert = NSAlert()
            alert.messageText = message
            alert.runModal()
        }
    }
}
