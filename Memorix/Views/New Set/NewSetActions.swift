import Foundation

struct NewSetActions
{
    // save or update a set file and update database records accordingly
    static func saveSet(
        draftURL: URL,
        desiredName: String,
        username: String,
        savedFileURL: inout URL?,
        setTitle: inout String,
        destinationFolder: URL?
    ) throws -> String
    {
        // resolves the destination folder for this user
        let _userRootFolder: URL = try DatabaseManager.ensureUserFolderExists(username: username)
        // stores the user-facing save result
        var _message: String = ""

        // handles updating an existing set
        if let _existingSetFileURL = savedFileURL
        {
            // updates the existing file contents
            try SetPersistence.overwriteFile(at: _existingSetFileURL, withContentsOf: draftURL)

            // tracks the final file path and display name
            var _finalSetFileURL: URL = _existingSetFileURL
            var _finalSetBaseName: String = _existingSetFileURL.deletingPathExtension().lastPathComponent

            // attempts to rename the set if the title changed
            if desiredName != _finalSetBaseName
            {
                // builds the candidate filename in the user folder
                let _candidateSetFileURL: URL = _userRootFolder
                    .appendingPathComponent(desiredName)
                    .appendingPathExtension("json")

                // avoids redundant renames to the same path
                if _candidateSetFileURL.standardizedFileURL != _existingSetFileURL.standardizedFileURL
                {
                    // prevents overwriting an existing set file
                    if !FileOperations.fileExists(at: _candidateSetFileURL)
                    {
                        // moves the file to the new name
                        try FileOperations.moveItem(from: _existingSetFileURL, to: _candidateSetFileURL)

                        // updates stored references to the new path
                        SetPersistence.dbUpdateSetPath(
                            oldPath: _existingSetFileURL.path,
                            newPath: _candidateSetFileURL.path,
                            newName: desiredName
                        )

                        _finalSetFileURL = _candidateSetFileURL
                        _finalSetBaseName = desiredName
                        savedFileURL = _candidateSetFileURL
                    }
                }
            }

            // ensures the set record exists in the database
            SetPersistence.dbInsertSetRecord(fileURL: _finalSetFileURL, setName: _finalSetBaseName, username: username)
            // synchronises flashcards to match the saved file
            SetPersistence.syncFlashcardsForSet(fileURL: _finalSetFileURL, username: username)

            // updates the in-memory title to match the saved name
            setTitle = _finalSetBaseName
            // notifies listeners that set data changed
            AllSetsActions.notifyDataChanged()
            // cleans up unused media files in the background
            MediaStore.cleanupUnusedMediaInBackground()

            // prepares the success message for the caller
            _message = "Saved ‘\(_finalSetBaseName).json’"
        }
        // handles creating a new set
        else
        {
            // chooses the destination folder for the new set
            let _destinationParentFolder: URL = destinationFolder ?? _userRootFolder
            // selects a non-conflicting filename
            let (_nextAvailableSetFileURL, _nextAvailableSetBaseName) = SetPersistence.nextAvailableSetURL(
                in: _destinationParentFolder,
                base: desiredName,
                ext: "json"
            )

            // creates the new saved set file from the draft
            try SetPersistence.copyFile(from: draftURL, to: _nextAvailableSetFileURL)
            // updates the caller with the saved file location
            savedFileURL = _nextAvailableSetFileURL

            // creates the database record for the new set
            SetPersistence.dbInsertSetRecord(fileURL: _nextAvailableSetFileURL, setName: _nextAvailableSetBaseName, username: username)
            // inserts or updates flashcards for this set
            SetPersistence.syncFlashcardsForSet(fileURL: _nextAvailableSetFileURL, username: username)

            // updates the in-memory title to the final saved name
            setTitle = _nextAvailableSetBaseName
            // notifies listeners that set data changed
            AllSetsActions.notifyDataChanged()
            // cleans up unused media files in the background
            MediaStore.cleanupUnusedMediaInBackground()

            // prepares the success message for the caller
            _message = "Saved as ‘\(_nextAvailableSetBaseName).json’"
        }

        // returns a user-facing summary of the save outcome
        return _message
    }
}
