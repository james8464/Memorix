import SwiftUI
import Foundation
import SQLite3

struct NewCardsActions {
    /// Saves the current draft to disk and updates the database. Returns a user-facing success message.
    /// - Parameters:
    ///   - draftURL: The temporary draft file URL that contains the latest content.
    ///   - desiredName: The desired base file name (without extension) for the set.
    ///   - username: The current username.
    ///   - savedFileURL: In-out pointer to the persistent saved file URL (nil if first save).
    ///   - setTitle: In-out pointer to the UI title; may be adjusted to avoid collisions.
    static func saveSet(
        draftURL: URL,
        desiredName: String,
        username: String,
        savedFileURL: inout URL?,
        setTitle: inout String
    ) throws -> String {
        // Ensure user's folder exists and resolve root
        let userRoot = try DatabaseManager.ensureUserFolderExists(username: username)

        if let existingURL = savedFileURL {
            // Overwrite existing saved file with draft contents
            try SetPersistence.overwriteFile(at: existingURL, withContentsOf: draftURL)

            // If the title changed, try to rename the saved file to match (if no conflict)
            var finalURL = existingURL
            var finalBase = existingURL.deletingPathExtension().lastPathComponent
            if desiredName != finalBase {
                let candidate = userRoot.appendingPathComponent(desiredName).appendingPathExtension("json")
                if candidate.standardizedFileURL != existingURL.standardizedFileURL {
                    if FileManager.default.fileExists(atPath: candidate.path) == false {
                        // Rename on disk
                        try FileManager.default.moveItem(at: existingURL, to: candidate)
                        // Update DB path/name
                        SetPersistence.dbUpdateSetPath(oldPath: existingURL.path, newPath: candidate.path, newName: desiredName)
                        finalURL = candidate
                        finalBase = desiredName
                        savedFileURL = candidate
                    }
                }
            }

            // Upsert/refresh DB row for the (possibly renamed) file
            SetPersistence.dbInsertSetRecord(fileURL: finalURL, setName: finalBase, username: username)

            // Reflect any canonicalized name back into the UI
            setTitle = finalBase
            AllDecksActions.notifyDataChanged()
            return "Saved ‘\(finalBase).json’."
        } else {
            // First save: choose a destination path; if name is taken, pick next available
            let (destURL, finalBase) = SetPersistence.nextAvailableSetURL(in: userRoot, base: desiredName, ext: "json")
            // Copy draft to destination (keep draft for continued editing)
            try SetPersistence.copyFile(from: draftURL, to: destURL)
            savedFileURL = destURL

            // Insert/refresh DB row
            SetPersistence.dbInsertSetRecord(fileURL: destURL, setName: finalBase, username: username)

            // Update title if it was adjusted to avoid collision
            setTitle = finalBase
            AllDecksActions.notifyDataChanged()
            return "Saved as ‘\(finalBase).json’."
        }
    }

    // MARK: - Placeholder actions

    static func shareSet() {
        print("shareSet() called")
    }

    static func printSet() {
        print("printSet() called")
    }

    static func exportSet() {
        print("exportSet() called")
    }

    static func combineSets() {
        print("combineSets() called")
    }
}
