import Foundation

extension NewSetViewModel
{
    // starts the save flow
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

    // stores a chosen folder
    func confirmSaveLocation(_ folder: URL)
    {
        // stores the destination folder
        showSaveLocationSelector = false
        chosenSaveFolder = folder

        if let _pendingMode = pendingGameMode
        {
            // saves before launching a mode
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

    // cancels saving
    func cancelSaveLocation()
    {
        showSaveLocationSelector = false
        pendingGameMode = nil
    }

    // sanitizes names for files
    private func sanitizedSetName(_ input: String) -> String
    {
        var _name = input.trimmingCharacters(in: .whitespacesAndNewlines)

        // avoids empty or invalid names
        if _name.isEmpty || _name == "." || _name == ".."
        {
            _name = "Untitled Set"
        }

        _name = _name.replacingOccurrences(of: "/", with: "-")
        _name = _name.replacingOccurrences(of: ":", with: "-")
        return _name
    }

    // commits any staged media
    private func commitStagedMediaForDrafts()
    {
        // converts staged media into saved paths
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

    // saves the set with feedback
    func saveSet()
    {
        // blocks saving without a user
        guard let _username = UserSession.currentUsername else
        {
            saveMessage = "You must be signed in to save a flashcard set."
            Sound.error()
            showSaveError = true
            return
        }

        commitStagedMediaForDrafts()

        do
        {
            // ensures a draft file exists
            initializeDraftIfNeeded()
            guard let _draftURL = draftFileURL else
            {
                throw NSError(domain: "NewSetView", code: 1)
            }

            // builds the card payload
            let _desiredName = sanitizedSetName(setTitle)
            var _cardsArray: [[String: Any]] = []
            _cardsArray.reserveCapacity(cardsToPersist.count)

            for _draft in cardsToPersist
            {
                // builds a card entry
                var _item: [String: Any] = [
                    "term": attributedStringToMarkdown(_draft.term),
                    "definition": attributedStringToMarkdown(_draft.definition)
                ]

                if let _path = _draft.termMediaPath
                {
                    _item["termMediaPath"] = _path
                }
                if let _path = _draft.definitionMediaPath
                {
                    _item["definitionMediaPath"] = _path
                }

                _cardsArray.append(_item)
            }

            let _payload: [String: Any] = [
                "name": _desiredName,
                "cards": _cardsArray
            ]

            // writes the draft file
            let _draftData = try JSONSerialization.data(withJSONObject: _payload, options: [.prettyPrinted])
            try _draftData.write(to: _draftURL)

            let _message = try NewSetActions.saveSet(
                draftURL: _draftURL,
                desiredName: _desiredName,
                username: _username,
                savedFileURL: &savedFileURL,
                setTitle: &setTitle,
                destinationFolder: chosenSaveFolder
            )

            // updates save state
            saveMessage = _message
            showSaveSuccess = true
            isSaved = true
            chosenSaveFolder = nil

            if let _draftURL = draftFileURL
            {
                // clears the temporary draft file
                let _ = try? FileOperations.safeRemoveItem(at: _draftURL)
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

    // saves with no UI
    func saveSetSilently() -> Bool
    {
        // blocks saving without a user
        guard let _username = UserSession.currentUsername else
        {
            return false
        }

        commitStagedMediaForDrafts()

        do
        {
            // ensures a draft file exists
            initializeDraftIfNeeded()
            guard let _draftURL = draftFileURL else
            {
                return false
            }

            // builds the card payload
            let _desiredName = sanitizedSetName(setTitle)
            var _cardsArray: [[String: Any]] = []
            _cardsArray.reserveCapacity(cardsToPersist.count)

            for _draft in cardsToPersist
            {
                // builds a card entry
                var _item: [String: Any] = [
                    "term": attributedStringToMarkdown(_draft.term),
                    "definition": attributedStringToMarkdown(_draft.definition)
                ]

                if let _path = _draft.termMediaPath
                {
                    _item["termMediaPath"] = _path
                }
                if let _path = _draft.definitionMediaPath
                {
                    _item["definitionMediaPath"] = _path
                }

                _cardsArray.append(_item)
            }

            let _payload: [String: Any] = [
                "name": _desiredName,
                "cards": _cardsArray
            ]

            // writes the draft file
            let _draftData = try JSONSerialization.data(withJSONObject: _payload, options: [.prettyPrinted])
            try _draftData.write(to: _draftURL)

            let _ = try NewSetActions.saveSet(
                draftURL: _draftURL,
                desiredName: _desiredName,
                username: _username,
                savedFileURL: &savedFileURL,
                setTitle: &setTitle,
                destinationFolder: chosenSaveFolder
            )

            // updates save state
            isSaved = true
            chosenSaveFolder = nil

            if let _draftURL = draftFileURL
            {
                // clears the temporary draft file
                let _ = try? FileOperations.safeRemoveItem(at: _draftURL)
                draftFileURL = nil
            }

            return true
        }
        catch
        {
            return false
        }
    }

    // creates a draft file on disk
    func initializeDraftIfNeeded()
    {
        // avoids rewriting an existing file
        if draftFileURL != nil
        {
            return
        }

        // ensures the base folder exists
        let _baseFolder = try? DatabaseManager.ensureBaseFolderExists()
        if _baseFolder == nil
        {
            return
        }

        // ensures the drafts folder exists
        let _draftsFolder = DatabaseManager.baseAppSupportURL.appendingPathComponent("Drafts", isDirectory: true)
        if !FileOperations.fileExists(at: _draftsFolder)
        {
            let _ = try? FileOperations.createDirectoryIfNeeded(at: _draftsFolder)
        }

        let _newURL = _draftsFolder.appendingPathComponent(UUID().uuidString).appendingPathExtension("json")
        var _cardsArr: [[String: Any]] = []

        // builds the draft payload
        for _draft in cardsToPersist
        {
            var _item: [String: Any] = [
                "term": attributedStringToMarkdown(_draft.term),
                "definition": attributedStringToMarkdown(_draft.definition)
            ]
            if let _path = _draft.termMediaPath
            {
                _item["termMediaPath"] = _path
            }
            if let _path = _draft.definitionMediaPath
            {
                _item["definitionMediaPath"] = _path
            }
            _cardsArr.append(_item)
        }

        let _payload: [String: Any] = [
            "name": sanitizedSetName(setTitle),
            "cards": _cardsArr
        ]

        if let _data = try? JSONSerialization.data(withJSONObject: _payload, options: [.prettyPrinted])
        {
            let _ = try? _data.write(to: _newURL)
            draftFileURL = _newURL
        }
    }

    // loads a set by name
}
