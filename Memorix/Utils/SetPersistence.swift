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

    // Migrate user progress from one or more source sets into a target set, then clean up source rows.
    // Assumes the target set JSON already contains the merged cards and that a flashcard_sets row exists for the target.
    static func migrateProgressToTarget(targetURL: URL, sourceURLs: [URL], username: String) {
        // Ensure database
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
        defer { if let db { sqlite3_close(db) } }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        // Resolve user id
        guard let userId = dbUserId(for: username, db: db) else { return }

        // Resolve target set id
        let setIdOpt = try? fetchSetId(forFilePath: targetURL.path, db: db)
        guard let setId = setIdOpt, setId != 0 else {
            #if DEBUG
            print("[SetPersistence] migrateProgressToTarget: target set id not found for \(targetURL.path)")
            #endif
            return
        }

        // Build map of target flashcards (term+def -> id)
        var targetMap: [String: Int64] = [:]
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
                    targetMap[key] = fid
                }
                sqlite3_finalize(stmt)
            }
        }

        _ = sqlite3_exec(db, "BEGIN IMMEDIATE;", nil, nil, nil)

        // For each source set: move per-flashcard progress to the corresponding target flashcard
        for srcURL in sourceURLs {
            let srcIdOpt = try? fetchSetId(forFilePath: srcURL.path, db: db)
            guard let sourceSetId = srcIdOpt, sourceSetId != 0 else { continue }

            // Iterate source flashcards
            var fcStmt: OpaquePointer?
            let fcSQL = "SELECT id, term, definition FROM flashcards WHERE set_id=?;"
            if sqlite3_prepare_v2(db, fcSQL, -1, &fcStmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(fcStmt, 1, sourceSetId)
                while sqlite3_step(fcStmt) == SQLITE_ROW {
                    let sourceFlashId = sqlite3_column_int64(fcStmt, 0)
                    let t = sqlite3_column_text(fcStmt, 1).flatMap { String(cString: $0) } ?? ""
                    let d = sqlite3_column_text(fcStmt, 2).flatMap { String(cString: $0) } ?? ""
                    let key = t + "\u{1F}" + d
                    guard let targetFlashId = targetMap[key] else { continue }

                    // Fetch any existing progress rows for source and target
                    var srcProg: (id: Int64, total: Int64, correct: Int64, streak: Int64, last: String?, next: String?)? = nil
                    var tgtProg: (id: Int64, total: Int64, correct: Int64, streak: Int64, last: String?, next: String?)? = nil

                    var pStmt: OpaquePointer?
                    let selProg = "SELECT id, total_attempts, correct_attempts, streak, last_reviewed_at, next_due_at FROM user_flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
                    if sqlite3_prepare_v2(db, selProg, -1, &pStmt, nil) == SQLITE_OK {
                        // Source
                        sqlite3_bind_int64(pStmt, 1, sqlite3_int64(userId))
                        sqlite3_bind_int64(pStmt, 2, sourceFlashId)
                        if sqlite3_step(pStmt) == SQLITE_ROW {
                            let pid = sqlite3_column_int64(pStmt, 0)
                            let total = sqlite3_column_int64(pStmt, 1)
                            let correct = sqlite3_column_int64(pStmt, 2)
                            let streak = sqlite3_column_int64(pStmt, 3)
                            let last = sqlite3_column_text(pStmt, 4).flatMap { String(cString: $0) }
                            let next = sqlite3_column_text(pStmt, 5).flatMap { String(cString: $0) }
                            srcProg = (pid, total, correct, streak, last, next)
                        }
                        sqlite3_reset(pStmt)
                        sqlite3_clear_bindings(pStmt)
                        // Target
                        sqlite3_bind_int64(pStmt, 1, sqlite3_int64(userId))
                        sqlite3_bind_int64(pStmt, 2, targetFlashId)
                        if sqlite3_step(pStmt) == SQLITE_ROW {
                            let pid = sqlite3_column_int64(pStmt, 0)
                            let total = sqlite3_column_int64(pStmt, 1)
                            let correct = sqlite3_column_int64(pStmt, 2)
                            let streak = sqlite3_column_int64(pStmt, 3)
                            let last = sqlite3_column_text(pStmt, 4).flatMap { String(cString: $0) }
                            let next = sqlite3_column_text(pStmt, 5).flatMap { String(cString: $0) }
                            tgtProg = (pid, total, correct, streak, last, next)
                        }
                        sqlite3_finalize(pStmt)
                    }

                    guard let s = srcProg else { continue }
                    if let t = tgtProg {
                        // Merge into target row
                        let newTotal = t.total + s.total
                        let newCorrect = t.correct + s.correct
                        let newStreak = max(t.streak, s.streak)
                        // Keep the most recent last_reviewed_at
                        let newLast: String? = maxISO8601(t.last, s.last)
                        // Keep the earliest next_due_at (sooner review wins)
                        let newNext: String? = minISO8601(t.next, s.next)
                        var uStmt: OpaquePointer?
                        let upd = "UPDATE user_flashcard_progress SET total_attempts=?, correct_attempts=?, streak=?, last_reviewed_at=?, next_due_at=? WHERE id=?;"
                        if sqlite3_prepare_v2(db, upd, -1, &uStmt, nil) == SQLITE_OK {
                            sqlite3_bind_int64(uStmt, 1, newTotal)
                            sqlite3_bind_int64(uStmt, 2, newCorrect)
                            sqlite3_bind_int64(uStmt, 3, newStreak)
                            if let newLast {
                                sqlite3_bind_text(uStmt, 4, (newLast as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                            } else { sqlite3_bind_null(uStmt, 4) }
                            if let newNext {
                                sqlite3_bind_text(uStmt, 5, (newNext as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                            } else { sqlite3_bind_null(uStmt, 5) }
                            sqlite3_bind_int64(uStmt, 6, t.id)
                            _ = sqlite3_step(uStmt)
                            sqlite3_finalize(uStmt)
                        }
                        // Delete source row
                        var dStmt: OpaquePointer?
                        if sqlite3_prepare_v2(db, "DELETE FROM user_flashcard_progress WHERE id=?;", -1, &dStmt, nil) == SQLITE_OK {
                            sqlite3_bind_int64(dStmt, 1, s.id)
                            _ = sqlite3_step(dStmt)
                            sqlite3_finalize(dStmt)
                        }
                    } else {
                        // Move source row to target flashcard id
                        var iStmt: OpaquePointer?
                        let ins = "INSERT INTO user_flashcard_progress (id, user_id, flashcard_id, total_attempts, correct_attempts, streak, last_reviewed_at, next_due_at) VALUES (?,?,?,?,?,?,?,?);"
                        if sqlite3_prepare_v2(db, ins, -1, &iStmt, nil) == SQLITE_OK {
                            let nextId = DatabaseManager.nextAvailableId(db: db, table: "user_flashcard_progress") ?? 1
                            sqlite3_bind_int64(iStmt, 1, sqlite3_int64(nextId))
                            sqlite3_bind_int64(iStmt, 2, sqlite3_int64(userId))
                            sqlite3_bind_int64(iStmt, 3, targetFlashId)
                            sqlite3_bind_int64(iStmt, 4, s.total)
                            sqlite3_bind_int64(iStmt, 5, s.correct)
                            sqlite3_bind_int64(iStmt, 6, s.streak)
                            if let last = s.last {
                                sqlite3_bind_text(iStmt, 7, (last as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                            } else { sqlite3_bind_null(iStmt, 7) }
                            if let next = s.next {
                                sqlite3_bind_text(iStmt, 8, (next as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                            } else { sqlite3_bind_null(iStmt, 8) }
                            _ = sqlite3_step(iStmt)
                            sqlite3_finalize(iStmt)
                        }
                        // Delete original source row
                        var dStmt2: OpaquePointer?
                        if sqlite3_prepare_v2(db, "DELETE FROM user_flashcard_progress WHERE id=?;", -1, &dStmt2, nil) == SQLITE_OK {
                            sqlite3_bind_int64(dStmt2, 1, s.id)
                            _ = sqlite3_step(dStmt2)
                            sqlite3_finalize(dStmt2)
                        }
                    }
                }
                sqlite3_finalize(fcStmt)
            }

            // Delete source flashcards and set progress rows
            var delStmt: OpaquePointer?
            if sqlite3_prepare_v2(db, "DELETE FROM user_set_progress WHERE set_id=?;", -1, &delStmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(delStmt, 1, sourceSetId)
                _ = sqlite3_step(delStmt)
                sqlite3_finalize(delStmt)
            }
            if sqlite3_prepare_v2(db, "DELETE FROM flashcards WHERE set_id=?;", -1, &delStmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(delStmt, 1, sourceSetId)
                _ = sqlite3_step(delStmt)
                sqlite3_finalize(delStmt)
            }
        }

        _ = sqlite3_exec(db, "COMMIT;", nil, nil, nil)

        // Recompute target user_set_progress aggregates for this user
        var totalAttempts: Int64 = 0
        var correctAttempts: Int64 = 0
        var stmtAgg: OpaquePointer?
        let aggSQL = "SELECT COALESCE(SUM(p.total_attempts),0), COALESCE(SUM(p.correct_attempts),0) FROM user_flashcard_progress p JOIN flashcards f ON f.id = p.flashcard_id WHERE p.user_id=? AND f.set_id=?;"
        if sqlite3_prepare_v2(db, aggSQL, -1, &stmtAgg, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmtAgg, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmtAgg, 2, setId)
            if sqlite3_step(stmtAgg) == SQLITE_ROW {
                totalAttempts = sqlite3_column_int64(stmtAgg, 0)
                correctAttempts = sqlite3_column_int64(stmtAgg, 1)
            }
            sqlite3_finalize(stmtAgg)
        }
        let avgDifficulty: Double = (totalAttempts > 0) ? (Double(correctAttempts) / Double(totalAttempts)) : 0.0

        // Upsert user_set_progress
        var checkStmt: OpaquePointer?
        var existingId: Int64 = 0
        if sqlite3_prepare_v2(db, "SELECT id FROM user_set_progress WHERE user_id=? AND set_id=? LIMIT 1;", -1, &checkStmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(checkStmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(checkStmt, 2, setId)
            if sqlite3_step(checkStmt) == SQLITE_ROW {
                existingId = sqlite3_column_int64(checkStmt, 0)
            }
            sqlite3_finalize(checkStmt)
        }
        if existingId != 0 {
            var updStmt: OpaquePointer?
            let upd = "UPDATE user_set_progress SET total_attempts=?, correct_attempts=?, avg_difficulty=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
            if sqlite3_prepare_v2(db, upd, -1, &updStmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(updStmt, 1, totalAttempts)
                sqlite3_bind_int64(updStmt, 2, correctAttempts)
                sqlite3_bind_double(updStmt, 3, avgDifficulty)
                sqlite3_bind_int64(updStmt, 4, existingId)
                _ = sqlite3_step(updStmt)
                sqlite3_finalize(updStmt)
            }
        } else {
            var insStmt: OpaquePointer?
            let nextId = DatabaseManager.nextAvailableId(db: db, table: "user_set_progress") ?? 1
            let ins = "INSERT INTO user_set_progress (id, user_id, set_id, total_attempts, correct_attempts, avg_difficulty, updated_at) VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'));"
            if sqlite3_prepare_v2(db, ins, -1, &insStmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(insStmt, 1, sqlite3_int64(nextId))
                sqlite3_bind_int64(insStmt, 2, sqlite3_int64(userId))
                sqlite3_bind_int64(insStmt, 3, setId)
                sqlite3_bind_int64(insStmt, 4, totalAttempts)
                sqlite3_bind_int64(insStmt, 5, correctAttempts)
                sqlite3_bind_double(insStmt, 6, avgDifficulty)
                _ = sqlite3_step(insStmt)
                sqlite3_finalize(insStmt)
            }
        }
    }

    // Compare two ISO-8601 timestamps and return the lexicographically larger (more recent)
    private static func maxISO8601(_ a: String?, _ b: String?) -> String? {
        switch (a, b) {
        case (nil, nil): return nil
        case (let x?, nil): return x
        case (nil, let y?): return y
        case (let x?, let y?): return x >= y ? x : y
        }
    }

    // Compare two ISO-8601 timestamps and return the lexicographically smaller (earlier)
    private static func minISO8601(_ a: String?, _ b: String?) -> String? {
        switch (a, b) {
        case (nil, nil): return nil
        case (let x?, nil): return x
        case (nil, let y?): return y
        case (let x?, let y?): return x <= y ? x : y
        }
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

