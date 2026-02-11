import Foundation

struct NewSetActions //OBJECTIVE FC-1.1
{
    // saves a draft into a set file
    static func saveSet(draftURL: URL, desiredName: String, username: String, savedFileURL: inout URL?, setTitle: inout String, destinationFolder: URL?) throws -> String
    {
        // resolves the base folder for the user
        let _userRootFolder: URL = try DatabaseManager.checkIfUserFolderExists(username: username)

        // holds the message for the caller
        var _message: String = ""

        if let _existingSetFileURL = savedFileURL
        {
            // overwrites the file with updated contents
            try SetPersistence.overwriteFile(at: _existingSetFileURL, withContentsOf: draftURL)

            // tracks the final file details
            var _finalSetFileURL: URL = _existingSetFileURL
            var _finalSetBaseName: String = _existingSetFileURL.deletingPathExtension().lastPathComponent

            // checks for a renamed title
            if desiredName != _finalSetBaseName
            {
                // builds the new filename
                let _candidateSetFileURL: URL = _userRootFolder.appendingPathComponent(desiredName).appendingPathExtension("json")

                // avoids moving to the same path
                if _candidateSetFileURL.standardizedFileURL != _existingSetFileURL.standardizedFileURL
                {
                    // avoids overwriting another set
                    if !FileOperations.fileExists(at: _candidateSetFileURL)
                    {
                        try FileOperations.moveItem(from: _existingSetFileURL, to: _candidateSetFileURL)

                        // updates the database path
                        let _oldPath = _existingSetFileURL.path
                        let _newPath = _candidateSetFileURL.path
                        SetPersistence.databaseUpdateSetPath(oldPath: _oldPath, newPath: _newPath, newName: desiredName)

                        _finalSetFileURL = _candidateSetFileURL
                        _finalSetBaseName = desiredName
                        savedFileURL = _candidateSetFileURL
                    }
                }
            }

            // keeps the database in sync
            SetPersistence.databaseInsertSetRecord(fileURL: _finalSetFileURL, setName: _finalSetBaseName, username: username)
            SetPersistence.syncFlashcardsForSet(fileURL: _finalSetFileURL, username: username)

            // updates in-memory state
            setTitle = _finalSetBaseName
            AllSetsActions.notifyDataChanged()
            MediaStore.cleanupUnusedMediaInBackground()

            // builds the save message
            _message = "Saved ‘\(_finalSetBaseName).json’"
        }
        else
        {
            // chooses the destination folder
            let _destinationParentFolder: URL
            if let _selectedDestinationFolder = destinationFolder
            {
                _destinationParentFolder = _selectedDestinationFolder
            }
            else
            {
                _destinationParentFolder = _userRootFolder
            }

            // picks an available filename
            let (_nextAvailableSetFileURL, _nextAvailableSetBaseName) = SetPersistence.nextAvailableSetURL(in: _destinationParentFolder, base: desiredName, ext: "json")

            // writes the new set file
            try SetPersistence.copyFile(from: draftURL, to: _nextAvailableSetFileURL)
            savedFileURL = _nextAvailableSetFileURL

            // keeps the database in sync
            SetPersistence.databaseInsertSetRecord(fileURL: _nextAvailableSetFileURL, setName: _nextAvailableSetBaseName, username: username)
            SetPersistence.syncFlashcardsForSet(fileURL: _nextAvailableSetFileURL, username: username)

            // updates in-memory state
            setTitle = _nextAvailableSetBaseName
            AllSetsActions.notifyDataChanged()
            MediaStore.cleanupUnusedMediaInBackground()

            // builds the save message
            _message = "Saved as ‘\(_nextAvailableSetBaseName).json’"
        }

        // returns the result message
        return _message
    }
}
