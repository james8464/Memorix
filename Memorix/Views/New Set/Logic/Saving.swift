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

    // builds json payload for saving
    private func buildSetPayloadData(setName: String) throws -> Data
    {
        var _cardsArray: [[String: Any]] = []
        _cardsArray.reserveCapacity(cardsToPersist.count)

        for _draft in cardsToPersist
        {
            // builds a card entry
            let _termMarkdown = attributedStringToMarkdown(_draft.term)
            let _definitionMarkdown = attributedStringToMarkdown(_draft.definition)
            var _item: [String: Any] = ["term": _termMarkdown, "definition": _definitionMarkdown]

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

        let _payload: [String: Any] = ["name": setName, "cards": _cardsArray]
        let _payloadData = try JSONSerialization.data(withJSONObject: _payload, options: [.prettyPrinted])
        return _payloadData
    }

    // saves the set with feedback
    func saveSet() //OBJECTIVE FS-5.1, FS-5.3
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
            let _desiredName = sanitizedSetName(setTitle)
            let _payloadData = try buildSetPayloadData(setName: _desiredName)

            let _destinationFolder = chosenSaveFolder
            let _message = try NewSetActions.saveSet(payloadData: _payloadData, desiredName: _desiredName, username: _username, savedFileURL: &savedFileURL, setTitle: &setTitle, destinationFolder: _destinationFolder)

            // updates save state
            saveMessage = _message
            showSaveSuccess = true
            isSaved = true
            chosenSaveFolder = nil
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
            let _desiredName = sanitizedSetName(setTitle)
            let _payloadData = try buildSetPayloadData(setName: _desiredName)
            let _ = try NewSetActions.saveSet(payloadData: _payloadData, desiredName: _desiredName, username: _username, savedFileURL: &savedFileURL, setTitle: &setTitle, destinationFolder: chosenSaveFolder)

            // updates save state
            isSaved = true
            chosenSaveFolder = nil

            return true
        }
        catch
        {
            return false
        }
    }

}
