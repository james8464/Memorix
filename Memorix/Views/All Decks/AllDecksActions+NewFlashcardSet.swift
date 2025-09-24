import SwiftUI
import Foundation
import SQLite3
import AppKit

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension AllDecksActions {
    /// Create a new flashcard set inside the provided folder node, prompting for a name and validating it.
    static func newFlashcardSet(in node: Node) {
        // Ensure work happens on the main thread for UI prompts and notifications
        if !Thread.isMainThread {
            DispatchQueue.main.async { AllDecksActions.newFlashcardSet(in: node) }
            return
        }

        guard case .folder(let folder) = node else {
            notImplemented("newFlashcardSet can only be used on folders")
            return
        }

        guard let username = UserSession.currentUsername else {
            #if DEBUG
            print("[AllDecksActions] No current user session; cannot create flashcard set")
            #endif
            return
        }

        // Resolve user's root and the concrete parent folder URL
        let root = DatabaseManager.userFolderURL(username: username)
        guard let parentURL = nsf_findFolderURL(named: folder.name, under: root) else {
            #if DEBUG
            print("[AllDecksActions] Parent folder not found for new set: \(folder.name)")
            #endif
            return
        }

        #if os(macOS)
        // Prompt for a name
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "New Flashcard Set"
        alert.informativeText = "Enter a name for the new set."
        alert.addButton(withTitle: "Create")
        alert.addButton(withTitle: "Cancel")

        let textField = NSTextField(string: "New Set")
        textField.frame = NSRect(x: 0, y: 0, width: 260, height: 24)
        alert.accessoryView = textField

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        guard response == .alertFirstButtonReturn else { return }

        let enteredName = textField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)

        // Validate name (same rules as folder names)
        guard nsf_isValidSetName(enteredName) else {
            nsf_showInfo(title: "Invalid Name", message: "Please enter a valid name. Names cannot be empty, '.', '..', or contain '/' or ':'.")
            return
        }

        // Prevent duplicates in the same parent folder
        let destURL = parentURL.appendingPathComponent(enteredName).appendingPathExtension("json")
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: destURL.path, isDirectory: &isDir) {
            nsf_showInfo(title: "Name Taken", message: "A flashcard set named ‘\(enteredName)’ already exists in this folder.")
            return
        }

        // Create minimal JSON content
        let payload: [String: Any] = [
            "name": enteredName,
            "cards": []
        ]

        do {
            let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted])
            try data.write(to: destURL, options: [.atomic])
            #if DEBUG
            print("[AllDecksActions] Created flashcard set file at: \(destURL.path)")
            #endif
        } catch {
            #if DEBUG
            print("[AllDecksActions] Failed to write new set JSON: \(error.localizedDescription)")
            #endif
            return
        }

        // Insert/ensure DB rows for this set
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch {
            #if DEBUG
            print("[AllDecksActions] DB ensure failed: \(error.localizedDescription)")
            #endif
            // Even if DB fails, the file exists; notify UI so it appears from filesystem
            AllDecksActions.notifyDataChanged()
            return
        }

        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            #if DEBUG
            if let db { print("[AllDecksActions] DB open error: \(String(cString: sqlite3_errmsg(db)))") }
            #endif
            AllDecksActions.notifyDataChanged()
            return
        }
        defer { if let db { sqlite3_close(db) } }

        // Resolve user id
        guard let userId = nsf_dbUserId(for: username, db: db) else {
            #if DEBUG
            print("[AllDecksActions] Could not resolve user id for username: \(username)")
            #endif
            AllDecksActions.notifyDataChanged()
            return
        }

        // Compute folder_id by walking/ensuring folders for the parent directory
        let components = nsf_relativeComponents(of: parentURL, under: root)
        var parentId: Int? = nil
        for name in components where !name.isEmpty {
            guard let id = nsf_dbFindOrCreateFolder(userId: userId, parentId: parentId, name: name, db: db) else {
                #if DEBUG
                print("[AllDecksActions] Failed to create/find folder row for component: \(name)")
                #endif
                AllDecksActions.notifyDataChanged()
                return
            }
            parentId = id
        }

        // Insert the set row
        let setName = enteredName
        let filePath = destURL.path
        let insertSQL = "INSERT OR IGNORE INTO flashcard_sets (user_id, folder_id, name, file_path) VALUES (?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            if let fid = parentId {
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(fid))
            } else {
                sqlite3_bind_null(stmt, 2)
            }
            sqlite3_bind_text(stmt, 3, (setName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, (filePath as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        } else {
            #if DEBUG
            print("[AllDecksActions] Failed to prepare INSERT for flashcard_sets: \(String(cString: sqlite3_errmsg(db)))")
            #endif
        }

        // Notify UI to refresh
        AllDecksActions.notifyDataChanged()
        #else
        notImplemented("newFlashcardSet prompt UI not implemented on this platform")
        #endif
    }
}

// MARK: - Private helpers

fileprivate extension AllDecksActions {
    /// Recursively find a folder URL by name under a root directory.
    static func nsf_findFolderURL(named name: String, under root: URL) -> URL? {
        // If the root itself matches, return it
        if root.lastPathComponent == name { return root }
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isDirectoryKey]
        guard let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles, .skipsPackageDescendants]) else {
            return nil
        }
        for case let url as URL in enumerator {
            if let values = try? url.resourceValues(forKeys: keys), values.isDirectory == true, url.lastPathComponent == name {
                return url
            }
        }
        return nil
    }

    /// Compute the next available file URL in a parent folder for a given base and extension.
    /// Returns the URL and the chosen base name without extension.
    static func nsf_nextAvailableFile(inParent parent: URL, base: String, ext: String) -> (url: URL, base: String) {
        let fm = FileManager.default
        // First try the plain base
        var candidateBase = base
        var candidateURL = parent.appendingPathComponent(candidateBase).appendingPathExtension(ext)
        var counter = 2
        while fm.fileExists(atPath: candidateURL.path) {
            candidateBase = "\(base) \(counter)"
            candidateURL = parent.appendingPathComponent(candidateBase).appendingPathExtension(ext)
            counter += 1
        }
        return (candidateURL, candidateBase)
    }

    /// Look up the users.id for a given username
    static func nsf_dbUserId(for username: String, db: OpaquePointer?) -> Int? {
        let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if sqlite3_step(stmt) == SQLITE_ROW {
            return Int(sqlite3_column_int64(stmt, 0))
        }
        return nil
    }

    /// Find an existing folder row or create it; returns folder id.
    static func nsf_dbFindOrCreateFolder(userId: Int, parentId: Int?, name: String, db: OpaquePointer?) -> Int? {
        // Try to find existing row
        let selectSQL = parentId == nil ?
            "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;" :
            "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK else { return nil }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        if let pid = parentId {
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(pid))
            sqlite3_bind_text(stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        } else {
            sqlite3_bind_text(stmt, 2, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        }
        var foundId: Int? = nil
        if sqlite3_step(stmt) == SQLITE_ROW {
            foundId = Int(sqlite3_column_int64(stmt, 0))
        }
        sqlite3_finalize(stmt)
        if let id = foundId { return id }

        // Create the row
        let insertSQL = parentId == nil ?
            "INSERT INTO folders (user_id, name, parent_id) VALUES (?,?,NULL);" :
            "INSERT INTO folders (user_id, name, parent_id) VALUES (?,?,?);"
        guard sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK else { return nil }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        sqlite3_bind_text(stmt, 2, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if let pid = parentId { sqlite3_bind_int64(stmt, 3, sqlite3_int64(pid)) }
        if sqlite3_step(stmt) != SQLITE_DONE {
            sqlite3_finalize(stmt)
            return nil
        }
        sqlite3_finalize(stmt)

        // Return last inserted id
        return Int(sqlite3_last_insert_rowid(db))
    }

    /// Validate a flashcard set name using the same rules as folder names.
    static func nsf_isValidSetName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        if trimmed.isEmpty { return false }
        if trimmed.contains("/") || trimmed.contains(":") { return false }
        if trimmed == "." || trimmed == ".." { return false }
        return true
    }

    @discardableResult
    static func nsf_showInfo(title: String, message: String) -> NSApplication.ModalResponse {
        #if os(macOS)
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal()
        #else
        notImplemented("Info alert not implemented on this platform: \(title) - \(message)")
        return .abort
        #endif
    }

    /// Returns the path components of `url` relative to `root`. If `url` is not under `root`, returns an empty array.
    static func nsf_relativeComponents(of url: URL, under root: URL) -> [String] {
        let uComps = url.standardizedFileURL.pathComponents
        let rComps = root.standardizedFileURL.pathComponents
        if uComps.count >= rComps.count && uComps.prefix(rComps.count).elementsEqual(rComps) {
            return Array(uComps.dropFirst(rComps.count))
        }
        return []
    }
}
