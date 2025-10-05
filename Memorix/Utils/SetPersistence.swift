import Foundation
import SQLite3

struct SetPersistence
{
    // MARK: - File helpers

    // copy a file from one url to another, overwriting any existing destination
    static func copyFile(from src: URL, to dst: URL) throws
    {
        let fm = FileManager.default
        if fm.fileExists(atPath: dst.path)
        {
            try fm.removeItem(at: dst)
        }
        try fm.copyItem(at: src, to: dst)
    }

    // overwrite a destination file with the contents of a source file
    static func overwriteFile(at dst: URL, withContentsOf src: URL) throws
    {
        try copyFile(from: src, to: dst)
    }

    // find the next available set file url and base name in a folder
    static func nextAvailableSetURL(in parent: URL, base: String, ext: String) -> (URL, String)
    {
        let fm = FileManager.default
        var candidateBase = base
        var candidateURL = parent.appendingPathComponent(candidateBase).appendingPathExtension(ext)
        var counter = 2
        while fm.fileExists(atPath: candidateURL.path)
        {
            candidateBase = "\(base) \(counter)"
            candidateURL = parent.appendingPathComponent(candidateBase).appendingPathExtension(ext)
            counter += 1
        }
        return (candidateURL, candidateBase)
    }

    // MARK: - Database helpers (shared)

    // compute path components of a url relative to a root url safely
    static func relativeComponents(of url: URL, under root: URL) -> [String]
    {
        let uComps = url.standardizedFileURL.pathComponents
        let rComps = root.standardizedFileURL.pathComponents
        if uComps.count >= rComps.count && uComps.prefix(rComps.count).elementsEqual(rComps)
        {
            return Array(uComps.dropFirst(rComps.count))
        }
        return []
    }

    // insert or update a flashcard set record for a file url
    static func dbInsertSetRecord(fileURL: URL, setName: String, username: String)
    {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
        defer { if let db { sqlite3_close(db) } }

        guard let userId = dbUserId(for: username, db: db) else { return }

        // Resolve folder chain for parent folder relative to user's root
        let parentFolderURL = fileURL.deletingLastPathComponent()
        let root = DatabaseManager.userFolderURL(username: username)
        let components = relativeComponents(of: parentFolderURL, under: root)
        var parentId: Int? = nil
        for name in components where !name.isEmpty
        {
            parentId = dbFindOrCreateFolder(userId: userId, parentId: parentId, name: name, db: db)
        }

        let nextSetId = DatabaseManager.nextAvailableId(db: db, table: "flashcard_sets") ?? 1

        // Insert set row (ignore if already present)
        let insertSQL = "INSERT OR IGNORE INTO flashcard_sets (id, user_id, folder_id, name, file_path) VALUES (?,?,?,?,?);"
        var stmt: OpaquePointer?
        let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        guard sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(nextSetId))
        sqlite3_bind_int64(stmt, 2, sqlite3_int64(userId))
        if let pid = parentId
        {
            sqlite3_bind_int64(stmt, 3, sqlite3_int64(pid))
        }
        else
        {
            sqlite3_bind_null(stmt, 3)
        }
        sqlite3_bind_text(stmt, 4, (setName as NSString).utf8String, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 5, (fileURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
        _ = sqlite3_step(stmt)

        // Also refresh name and updated_at for this file path in case it already existed
        let updateSQL = "UPDATE flashcard_sets SET name=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path=?;"
        var stmt2: OpaquePointer?
        if sqlite3_prepare_v2(db, updateSQL, -1, &stmt2, nil) == SQLITE_OK
        {
            sqlite3_bind_text(stmt2, 1, (setName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt2, 2, (fileURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt2)
            sqlite3_finalize(stmt2)
        }
    }

    // update a set record's file path and name
    static func dbUpdateSetPath(oldPath: String, newPath: String, newName: String)
    {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
        defer { if let db { sqlite3_close(db) } }
        let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        let sql = "UPDATE flashcard_sets SET name=?, file_path=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path=?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_text(stmt, 1, (newName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, (newPath as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, (oldPath as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
    }

    // get the user id for a username
    static func dbUserId(for username: String, db: OpaquePointer?) -> Int?
    {
        let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var stmt: OpaquePointer?
        let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK
        else
        {
            return nil
        }
        defer
        {
            sqlite3_finalize(stmt)
        }
        sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if sqlite3_step(stmt) == SQLITE_ROW
        {
            return Int(sqlite3_column_int64(stmt, 0))
        }
        return nil
    }

    // find an existing folder id or create one and return its id
    static func dbFindOrCreateFolder(userId: Int, parentId: Int?, name: String, db: OpaquePointer?) -> Int?
    {
        // Try find existing
        let selectSQL = parentId == nil ?
        "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;" :
        "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
        var stmt: OpaquePointer?
        let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        guard sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK
        else
        {
            return nil
        }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        if let pid = parentId
        {
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(pid))
            sqlite3_bind_text(stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        }
        else
        {
            sqlite3_bind_text(stmt, 2, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        }
        var foundId: Int? = nil
        if sqlite3_step(stmt) == SQLITE_ROW
        {
            foundId = Int(sqlite3_column_int64(stmt, 0))
        }
        sqlite3_finalize(stmt)
        if let id = foundId
        {
            return id
        }

        let nextFolderId = DatabaseManager.nextAvailableId(db: db, table: "folders") ?? 1

        // Create new folder row
        let insertSQL = parentId == nil ?
        "INSERT INTO folders (id, user_id, name, parent_id) VALUES (?,?,?,NULL);" :
        "INSERT INTO folders (id, user_id, name, parent_id) VALUES (?,?,?,?);"
        guard sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK
        else
        {
            return nil
        }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(nextFolderId))
        sqlite3_bind_int64(stmt, 2, sqlite3_int64(userId))
        sqlite3_bind_text(stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if let pid = parentId
        {
            sqlite3_bind_int64(stmt, 4, sqlite3_int64(pid))
        }
        guard sqlite3_step(stmt) == SQLITE_DONE
        else
        {
            sqlite3_finalize(stmt)
            return nil
        }
        sqlite3_finalize(stmt)
        return Int(nextFolderId)
    }

    // MARK: - Flashcards sync

    // Strip Markdown/HTML-like formatting to plain text
    static func stripMarkup(_ s: String) -> String {
        var out = s
        out = out.replacingOccurrences(of: "&lt;", with: "<")
        out = out.replacingOccurrences(of: "&gt;", with: ">")
        out = out.replacingOccurrences(of: "**", with: "")
        out = out.replacingOccurrences(of: "*", with: "")
        out = out.replacingOccurrences(of: "~~", with: "")
        let simpleTags = ["<u>", "</u>", "</mark>", "</sub>", "</sup>", "</span>"]
        for tag in simpleTags { out = out.replacingOccurrences(of: tag, with: "") }
        out = removeOpeningTag(out, tag: "mark")
        out = removeOpeningTag(out, tag: "span")
        return out
    }

    // Remove an opening tag like <tag ...>
    private static func removeOpeningTag(_ s: String, tag: String) -> String {
        var result = s
        while let range = result.range(of: "<\(tag)") {
            if let end = result[range.lowerBound...].firstIndex(of: ">") {
                result.removeSubrange(range.lowerBound...end)
            } else {
                break
            }
        }
        return result
    }

    // Synchronize the flashcards table with the JSON file for a set.
    // This will insert rows for new cards, keep existing ones with identical plain term/definition,
    // and delete rows that no longer exist in the JSON (by multiset difference).
    static func syncFlashcardsForSet(fileURL: URL, username: String) {
        // Ensure database
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
        defer { if let db { sqlite3_close(db) } }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        // Resolve set_id by file_path (unique)
        var setId: Int64 = 0
        do {
            setId = try fetchSetId(forFilePath: fileURL.path, db: db) ?? 0
        } catch {
            return
        }
        if setId == 0 { return }

        // Parse JSON to collect plain cards
        guard let data = try? Data(contentsOf: fileURL),
              let obj = try? JSONSerialization.jsonObject(with: data, options: []),
              let dict = obj as? [String: Any],
              let arr = dict["cards"] as? [[String: Any]] else {
            return
        }
        var newPairs: [(String, String)] = []
        newPairs.reserveCapacity(arr.count)
        for c in arr {
            let t = stripMarkup((c["term"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let d = stripMarkup((c["definition"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !t.isEmpty && !d.isEmpty {
                newPairs.append((t, d))
            }
        }

        // Build multiset of existing rows: pair -> [id]
        var existingMap: [String: [Int64]] = [:] // key is t + "\u{1F}" + d to avoid collision
        do {
            var stmt: OpaquePointer?
            let sql = "SELECT id, term, definition FROM flashcards WHERE set_id=?;"
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, setId)
                while sqlite3_step(stmt) == SQLITE_ROW {
                    let fid = sqlite3_column_int64(stmt, 0)
                    let t = sqlite3_column_text(stmt, 1).flatMap { String(cString: $0) } ?? ""
                    let d = sqlite3_column_text(stmt, 2).flatMap { String(cString: $0) } ?? ""
                    let key = t + "\u{1F}" + d
                    existingMap[key, default: []].append(fid)
                }
                sqlite3_finalize(stmt)
            }
        }

        // Transaction for sync
        _ = sqlite3_exec(db, "BEGIN IMMEDIATE;", nil, nil, nil)
        var inserted = 0
        var kept = 0
        var deleted = 0

        // Insert or keep
        do {
            var insertStmt: OpaquePointer?
            let insertSQL = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
            if sqlite3_prepare_v2(db, insertSQL, -1, &insertStmt, nil) == SQLITE_OK {
                for (t, d) in newPairs {
                    let key = t + "\u{1F}" + d
                    if var ids = existingMap[key], !ids.isEmpty {
                        _ = ids.removeFirst()
                        existingMap[key] = ids
                        kept += 1
                    } else {
                        let nextFlashId = DatabaseManager.nextAvailableId(db: db, table: "flashcards") ?? 1
                        sqlite3_bind_int64(insertStmt, 1, sqlite3_int64(nextFlashId))
                        sqlite3_bind_int64(insertStmt, 2, setId)
                        sqlite3_bind_text(insertStmt, 3, (t as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                        sqlite3_bind_text(insertStmt, 4, (d as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                        if sqlite3_step(insertStmt) == SQLITE_DONE {
                            inserted += 1
                        }
                        sqlite3_reset(insertStmt)
                        sqlite3_clear_bindings(insertStmt)
                    }
                }
                sqlite3_finalize(insertStmt)
            }
        }

        // Delete leftovers
        do {
            var deleteStmt: OpaquePointer?
            let deleteSQL = "DELETE FROM flashcards WHERE id=?;"
            if sqlite3_prepare_v2(db, deleteSQL, -1, &deleteStmt, nil) == SQLITE_OK {
                for (_, ids) in existingMap {
                    for id in ids {
                        sqlite3_bind_int64(deleteStmt, 1, id)
                        if sqlite3_step(deleteStmt) == SQLITE_DONE {
                            deleted += 1
                        }
                        sqlite3_reset(deleteStmt)
                        sqlite3_clear_bindings(deleteStmt)
                    }
                }
                sqlite3_finalize(deleteStmt)
            }
        }

        _ = sqlite3_exec(db, "COMMIT;", nil, nil, nil)
        #if DEBUG
        print("[SetPersistence] Synced flashcards for set_id=\(setId): inserted=\(inserted), deleted=\(deleted), kept=\(kept), total=\(newPairs.count)")
        #endif
    }

    // Helper to fetch set id by file path
    private static func fetchSetId(forFilePath path: String, db: OpaquePointer?) throws -> Int64? {
        var stmt: OpaquePointer?
        let sql = "SELECT id FROM flashcard_sets WHERE file_path=? LIMIT 1;"
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "SetPersistence", code: 2001, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare set id query: \(message)"])
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, (path as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        if sqlite3_step(stmt) == SQLITE_ROW {
            return sqlite3_column_int64(stmt, 0)
        }
        return nil
    }
}

