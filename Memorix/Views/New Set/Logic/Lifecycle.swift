import Foundation

extension NewSetViewModel //OBJECTIVE FC-1.1
{
    // processes setup when the view appears
    func onAppear()
    {
        prepareSession()
    }

    // clears unsaved changes on exit
    func handleExit()
    {
        discardUnsavedChanges()
    }

    // groups startup work
    private func prepareSession()
    {
        // loads draft data
        loadInitialDrafts()

        // applies editor defaults
        applyDefaultsToAllDrafts()

        // refreshes difficulty
        loadDifficultyLevel()

        // refreshes play counts
        loadGameModePlayCounts()
    }

    // loads the first drafts
    private func loadInitialDrafts()
    {
        // switches between edit and new
        if let _set = editingSet
        {
            loadFromExistingSet(_set)
        }
        else
        {
            initialiseDraftIfNeeded()
        }
    }

    // resets drafts when leaving
    private func discardUnsavedChanges()
    {
        // handles the new set flow
        if editingSet == nil
        {
            resetDraftsForNewSet()
            applyDefaultsToAllDrafts()
            return
        }

        // reloads from disk when possible
        if let _savedURL = savedFileURL
        {
            loadFromSetURL(_savedURL, fallbackName: setTitle)
        }
        else if let _set = editingSet
        {
            loadFromExistingSet(_set)
        }
        else
        {
            resetDraftsForNewSet()
        }

        applyDefaultsToAllDrafts()
    }

    // clears state for a new set
    private func resetDraftsForNewSet()
    {
        // clears any draft file
        clearDraftFileIfNeeded()

        // resets visible state
        query = ""
        setTitle = "Untitled Set"
        let _emptyTerm = applyEditorDefaults(AttributedString(""))
        let _emptyDefinition = applyEditorDefaults(AttributedString(""))
        let _emptyDraft = CardDraft(term: _emptyTerm, definition: _emptyDefinition)
        drafts = Array(repeating: _emptyDraft, count: 3)
        saveMessage = ""
        showSaveSuccess = false
        showSaveError = false
        savedFileURL = nil
        chosenSaveFolder = nil
        pendingGameMode = nil
        isSaved = false
    }

    // removes any draft file
    private func clearDraftFileIfNeeded()
    {
        if let _url = draftFileURL
        {
            // removes the on-disk draft
            let _ = try? FileOperations.safeRemoveItem(at: _url)
        }

        draftFileURL = nil
    }
}
