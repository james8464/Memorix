import SwiftUI
import SQLite3
import Foundation

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension AllDecksActions {
    /// Delete the provided node.
    static func delete(_ node: Node) {
        // Resolve the current user's root folder in Application Support
        guard let root = resolveUserRoot() else {
            notImplemented("No current user session; cannot delete")
            return
        }

        let fm = FileManager.default

        switch node {
        case .folder(let folder):
            // Find the folder URL by name (first match) and remove it
            guard let url = findFolderURL(named: folder.name, under: root) else {
                #if DEBUG
                print("[AllDecksActions] Folder not found for deletion: \(folder.name)")
                #endif
                return
            }
            do {
                try fm.removeItem(at: url)
                #if DEBUG
                print("[AllDecksActions] Deleted folder at: \(url.path)")
                #endif
                // Sync database: remove folder row and any flashcard_sets under this path
                dbDeleteFolderHierarchy(at: url)
                AllDecksActions.notifyDataChanged()
            } catch {
                #if DEBUG
                print("[AllDecksActions] Failed to delete folder: \(error.localizedDescription)")
                #endif
            }

        case .set(let set):
            // Find the file representing the set (match by name without extension)
            guard let url = findSetFileURL(named: set.name, under: root) else {
                #if DEBUG
                print("[AllDecksActions] Set file not found for deletion: \(set.name)")
                #endif
                return
            }
            do {
                try fm.removeItem(at: url)
                #if DEBUG
                print("[AllDecksActions] Deleted set file at: \(url.path)")
                #endif
                // Best-effort: also remove DB record if present (by file_path)
                deleteFlashcardSetRecord(filePath: url.path)
                AllDecksActions.notifyDataChanged()
            } catch {
                #if DEBUG
                print("[AllDecksActions] Failed to delete set file: \(error.localizedDescription)")
                #endif
            }
        }
    }
}

extension AllDecksActions {
    /// Resolve the current user's root folder inside Application Support/appData
    fileprivate static func resolveUserRoot() -> URL? {
        guard let username = UserSession.currentUsername else { return nil }
        return DatabaseManager.userFolderURL(username: username)
    }

    /// Recursively find a folder URL by name.
    fileprivate static func findFolderURL(named name: String, under root: URL) -> URL? {
        let fm = FileManager.default
        if let items = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) {
            for item in items {
                let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDir {
                    if item.lastPathComponent == name { return item }
                    if let found = findFolderURL(named: name, under: item) { return found }
                }
            }
        }
        return nil
    }

    /// Recursively find a set file URL by matching the filename without extension.
    fileprivate static func findSetFileURL(named name: String, under root: URL) -> URL? {
        let fm = FileManager.default
        if let items = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) {
            for item in items {
                let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDir {
                    if let found = findSetFileURL(named: name, under: item) { return found }
                } else {
                    if item.deletingPathExtension().lastPathComponent == name { return item }
                }
            }
        }
        return nil
    }

    /// Best-effort removal of a flashcard set DB record by its file path.
    fileprivate static func deleteFlashcardSetRecord(filePath: String) {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            #if DEBUG
            print("[AllDecksActions] DB ensure failed: \(error.localizedDescription)")
            #endif
            return
        }
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            #if DEBUG
            if let db { print("[AllDecksActions] DB open error: \(String(cString: sqlite3_errmsg(db)))") }
            #endif
            return
        }
        defer { if let db { sqlite3_close(db) } }

        let safePath = filePath.replacingOccurrences(of: "'", with: "''")
        let sql = "DELETE FROM flashcard_sets WHERE file_path='\(safePath)';"
        var errMsg: UnsafeMutablePointer<Int8>? = nil
        let rc = sqlite3_exec(db, sql, nil, nil, &errMsg)
        if rc != SQLITE_OK {
            #if DEBUG
            if let err = errMsg { print("[AllDecksActions] DELETE error: \(String(cString: err))") }
            #endif
            sqlite3_free(errMsg)
        }
    }
}

extension AllDecksActions {
    /// Delete the folder row (and cascaded children) and any flashcard_sets whose file_path lives under the given URL.
    fileprivate static func dbDeleteFolderHierarchy(at folderURL: URL) {
        guard let username = UserSession.currentUsername else { return }
        // Compute relative path components from the user's root
        let root = DatabaseManager.userFolderURL(username: username)
        let folderPath = folderURL.path
        let relativePath = folderURL.path.replacingOccurrences(of: root.path + "/", with: "")
        let components = relativePath.split(separator: "/").map(String.init)

        var db: OpaquePointer?
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK { return }
        // Ensure foreign key cascades are enforced for this connection
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        defer { if let db { sqlite3_close(db) } }

        guard let userId = dbUserId(for: username, db: db) else { return }
        if let folderId = dbFindFolderId(userId: userId, components: components, db: db) {
            // Redundantly ensure FK cascades are on (safe if already set)
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            // 1) Delete flashcard_sets whose file_path lives under this folder's filesystem path
            dbDeleteSetsUnderPath(prefixPath: folderPath, db: db)
            // 2) Also delete any flashcard_sets whose folder_id is in the folder's subtree
            dbDeleteSetsUnderFolderId(folderId, db: db)
            // 3) Delete the folder row itself (children cascade via FK)
            dbDeleteFolderById(folderId, db: db)
        }
    }

    /// Get user id from users table
    fileprivate static func dbUserId(for username: String, db: OpaquePointer?) -> Int? {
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

    /// Walk the folders table to find the folder id for a path like ["Decks","Spanish"]
    fileprivate static func dbFindFolderId(userId: Int, components: [String], db: OpaquePointer?) -> Int? {
        var parent: Int32? = nil
        for name in components where !name.isEmpty {
            let sql = parent == nil ?
            "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;" :
            "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            if let p = parent {
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(p))
                sqlite3_bind_text(stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            } else {
                sqlite3_bind_text(stmt, 2, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            }
            if sqlite3_step(stmt) == SQLITE_ROW {
                parent = sqlite3_column_int(stmt, 0)
            } else {
                return nil
            }
        }
        return parent.flatMap { Int($0) }
    }

    /// Delete a folder row by id (children cascade via FK)
    fileprivate static func dbDeleteFolderById(_ folderId: Int, db: OpaquePointer?) {
        let sql = "DELETE FROM folders WHERE id=?;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(folderId))
        _ = sqlite3_step(stmt)
    }

    /// Delete flashcard_sets whose file_path begins with prefixPath + "/"
    fileprivate static func dbDeleteSetsUnderPath(prefixPath: String, db: OpaquePointer?) {
        let likePrefix = prefixPath.hasSuffix("/") ? prefixPath + "%" : prefixPath + "/%"
        let sql = "DELETE FROM flashcard_sets WHERE file_path LIKE ?;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, (likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
        _ = sqlite3_step(stmt)
    }

    /// Delete flashcard_sets whose folder_id lies in the subtree rooted at the given folder id.
    fileprivate static func dbDeleteSetsUnderFolderId(_ folderId: Int, db: OpaquePointer?) {
        let sql = """
        WITH RECURSIVE subfolders(id) AS (
          SELECT id FROM folders WHERE id = ?
          UNION ALL
          SELECT f.id FROM folders f JOIN subfolders s ON f.parent_id = s.id
        )
        DELETE FROM flashcard_sets WHERE folder_id IN (SELECT id FROM subfolders);
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(folderId))
        _ = sqlite3_step(stmt)
    }
}
