import Foundation

extension NewSetViewModel //OBJECTIVE FC-1.1
{
    // starts a game mode
    func startGameMode(_ mode: String)
    {
        // blocks empty sets
        guard !validCards.isEmpty else
        {
            Sound.error()
            showBasicAlert("Please add at least one flashcard before starting a game.")
            return
        }

        // forces save on new sets
        if savedFileURL == nil
        {
            pendingGameMode = mode
            showSaveLocationSelector = true
            chosenSaveFolder = nil
            return
        }

        // saves before launching
        if !saveSetSilently()
        {
            Sound.error()
            showBasicAlert("Failed to save the set. Please try again.")
            return
        }

        startGameModeAfterSave(mode)
    }

    // routes to the selected mode
    func startGameModeAfterSave(_ mode: String)
    {
        // checks for a saved file
        guard savedFileURL != nil else
        {
            Sound.error()
            showBasicAlert("Set not found. Please save the set first.")
            return
        }

        // builds a set object for notifications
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
            // validates minimum card count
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

    // exports the current set
    func exportCurrentSet()
    {
        // requires a saved file
        guard isSaved else
        {
            showBasicAlert("Please save this set before exporting.")
            return
        }

        // requires a signed in user
        guard let _username = UserSession.currentUsername else
        {
            showBasicAlert("You must be signed in to export a set.")
            return
        }

        // validates the set name
        let _setName = setTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if _setName.isEmpty
        {
            showBasicAlert("Please name your set before exporting.")
            return
        }

        AllSetsActions.exportSet(_setName, username: _username)
    }

    // combines with another set
    func combineCurrentSet()
    {
        // requires a saved file
        guard isSaved else
        {
            showBasicAlert("Save this set before combining with others.")
            return
        }

        // validates the set name
        let _targetName = setTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if _targetName.isEmpty
        {
            showBasicAlert("Please name your set before combining.")
            return
        }

        AllSetsActions.combine(.set(FlashcardSet(name: _targetName)))
    }

}
