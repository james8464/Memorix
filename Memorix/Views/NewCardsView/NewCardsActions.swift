import SwiftUI
import Foundation
import SQLite3

struct NewCardsActions {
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
        let userRoot = try DatabaseManager.ensureUserFolderExists(username: username)

        if let existingURL = savedFileURL
        {
            try SetPersistence.overwriteFile(at: existingURL, withContentsOf: draftURL)
            var finalURL = existingURL
            var finalBase = existingURL.deletingPathExtension().lastPathComponent
            if desiredName != finalBase
            {
                let candidate = userRoot.appendingPathComponent(desiredName).appendingPathExtension("json")
                if candidate.standardizedFileURL != existingURL.standardizedFileURL
                {
                    if !FileManager.default.fileExists(atPath: candidate.path)
                    {
                        try FileManager.default.moveItem(at: existingURL, to: candidate)
                        SetPersistence.dbUpdateSetPath(oldPath: existingURL.path, newPath: candidate.path, newName: desiredName)
                        finalURL = candidate
                        finalBase = desiredName
                        savedFileURL = candidate
                    }
                }
            }
            SetPersistence.dbInsertSetRecord(fileURL: finalURL, setName: finalBase, username: username)
            SetPersistence.syncFlashcardsForSet(fileURL: finalURL, username: username)
            setTitle = finalBase
            AllDecksActions.notifyDataChanged()
            MediaStore.cleanupUnusedMediaInBackground()
            return "Saved ‘\(finalBase).json’"
        }
        else
        {
            let parent = destinationFolder ?? userRoot
            let (destURL, finalBase) = SetPersistence.nextAvailableSetURL(in: parent, base: desiredName, ext: "json")
            try SetPersistence.copyFile(from: draftURL, to: destURL)
            savedFileURL = destURL
            SetPersistence.dbInsertSetRecord(fileURL: destURL, setName: finalBase, username: username)
            SetPersistence.syncFlashcardsForSet(fileURL: destURL, username: username)
            setTitle = finalBase
            AllDecksActions.notifyDataChanged()
            MediaStore.cleanupUnusedMediaInBackground()
            return "Saved as ‘\(finalBase).json’"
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
