import SwiftUI
import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension AllDecksActions {
    /// Create a new flashcard set inside the provided folder node.
    static func newFlashcardSet(in node: Node) {
        // Ensure work happens on the main thread for UI notifications and consistency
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

        // Choose a unique filename like "New Set.json", "New Set 2.json", ...
        let (destURL, chosenBase) = nsf_nextAvailableFile(inParent: parentURL, base: "New Set", ext: "json")

        // Create minimal JSON content
        let payload: [String: Any] = [
            "name": chosenBase,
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
        let rootPath = root.path.hasSuffix("/") ? root.path : root.path + "/"
        let rel = parentURL.path.replacingOccurrences(of: rootPath, with: "")
        let components = rel.split(separator: "/").map(String.init)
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
        let folderId = parentId // may be nil for root-level

        // Insert the set row
        let setName = chosenBase
        let filePath = destURL.path
        let insertSQL = "INSERT OR IGNORE INTO flashcard_sets (user_id, folder_id, name, file_path) VALUES (?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            if let fid = folderId {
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
}
