import SwiftUI
import Foundation
import SQLite3

struct NewCardsActions
{
    // saves the current draft to disk and updates the database
    static func saveSet(
        draftURL: URL,
        desiredName: String,
        username: String,
        savedFileURL: inout URL?,
        setTitle: inout String,
        destinationFolder: URL?
    ) throws -> String
    {
        let _userRoot = try DatabaseManager.ensureUserFolderExists(
            username: username
        )

        if let _existingURL = savedFileURL
        {
            try SetPersistence.overwriteFile(
                at: _existingURL,
                withContentsOf: draftURL
            )

            var _finalURL = _existingURL
            var _finalBase = _existingURL
                .deletingPathExtension()
                .lastPathComponent

            if desiredName != _finalBase
            {
                let _candidate = _userRoot
                    .appendingPathComponent(desiredName)
                    .appendingPathExtension("json")

                if _candidate.standardizedFileURL != _existingURL.standardizedFileURL
                {
                    if !FileManager.default.fileExists(
                        atPath: _candidate.path
                    )
                    {
                        try FileManager.default.moveItem(
                            at: _existingURL,
                            to: _candidate
                        )

                        SetPersistence.dbUpdateSetPath(
                            oldPath: _existingURL.path,
                            newPath: _candidate.path,
                            newName: desiredName
                        )

                        _finalURL = _candidate
                        _finalBase = desiredName
                        savedFileURL = _candidate
                    }
                }
            }

            SetPersistence.dbInsertSetRecord(
                fileURL: _finalURL,
                setName: _finalBase,
                username: username
            )

            SetPersistence.syncFlashcardsForSet(
                fileURL: _finalURL,
                username: username
            )

            setTitle = _finalBase
            AllDecksActions.notifyDataChanged()
            MediaStore.cleanupUnusedMediaInBackground()

            return "Saved ‘\(_finalBase).json’"
        }
        else
        {
            let _parent = destinationFolder ?? _userRoot

            let (_destURL, _finalBase) = SetPersistence.nextAvailableSetURL(
                in: _parent,
                base: desiredName,
                ext: "json"
            )

            try SetPersistence.copyFile(
                from: draftURL,
                to: _destURL
            )

            savedFileURL = _destURL

            SetPersistence.dbInsertSetRecord(
                fileURL: _destURL,
                setName: _finalBase,
                username: username
            )

            SetPersistence.syncFlashcardsForSet(
                fileURL: _destURL,
                username: username
            )

            setTitle = _finalBase
            AllDecksActions.notifyDataChanged()
            MediaStore.cleanupUnusedMediaInBackground()

            return "Saved as ‘\(_finalBase).json’"
        }
    }

    // shares the current set
    static func shareSet()
    {
        print("shareSet() called")
    }

    // prints the current set
    static func printSet()
    {
        print("printSet() called")
    }

    // exports the current set
    static func exportSet()
    {
        print("exportSet() called")
    }

    // combines multiple sets
    static func combineSets()
    {
        print("combineSets() called")
    }
}
