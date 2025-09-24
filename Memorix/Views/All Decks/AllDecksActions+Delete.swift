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

        let fileManager = FileManager.default

        switch node {
        case .folder(let folder):
            // Find the folder URL by name (first match) and remove it
            guard let url = findFolderURL(named: folder.name, under: root) else {
                #if DEBUG
                print("[AllDecksActions] Folder not found for deletion: \(folder.name)")
                #endif
                return
            }
            // Prevent deleting the main user root folder
            if url.standardizedFileURL == root.standardizedFileURL {
                rr_showInfo(title: "Not Allowed", message: "You can't delete your main user folder.")
                return
            }
            do {
                try fileManager.removeItem(at: url)
                #if DEBUG
                print("[AllDecksActions] Deleted folder at: \(url.path)")
                #endif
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
                try fileManager.removeItem(at: url)
                #if DEBUG
                print("[AllDecksActions] Deleted set file at: \(url.path)")
                #endif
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
    fileprivate static func resolveUserRoot() -> URL? {
        guard let username = UserSession.currentUsername else {
            return nil
        }
        return DatabaseManager.userFolderURL(username: username)
    }

    fileprivate static func findFolderURL(named name: String, under root: URL) -> URL? {
        let fileManager = FileManager.default
        if let items = try? fileManager.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) {
            for item in items {
                let isDirectory = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDirectory {
                    if item.lastPathComponent == name {
                        return item
                    }
                    if let found = findFolderURL(named: name, under: item) {
                        return found
                    }
                }
            }
        }
        return nil
    }

    fileprivate static func findSetFileURL(named name: String, under root: URL) -> URL? {
        let fileManager = FileManager.default
        if let items = try? fileManager.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) {
            for item in items {
                let isDirectory = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDirectory {
                    if let found = findSetFileURL(named: name, under: item) {
                        return found
                    }
                } else {
                    if item.deletingPathExtension().lastPathComponent == name {
                        return item
                    }
                }
            }
        }
        return nil
    }

    fileprivate static func deleteFlashcardSetRecord(filePath: String) {
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            #if DEBUG
            print("[AllDecksActions] DB ensure failed: \(error.localizedDescription)")
            #endif
            return
        }
        var db: OpaquePointer? = nil
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            #if DEBUG
            if let db = db {
                print("[AllDecksActions] DB open error: \(String(cString: sqlite3_errmsg(db)))")
            }
            #endif
            return
        }
        defer {
            if let db = db {
                sqlite3_close(db)
            }
        }

        let safePath = filePath.replacingOccurrences(of: "'", with: "''")
        let sql = "DELETE FROM flashcard_sets WHERE file_path='\(safePath)';"
        var errMsg: UnsafeMutablePointer<Int8>? = nil
        let resultCode = sqlite3_exec(db, sql, nil, nil, &errMsg)
        if resultCode != SQLITE_OK {
            #if DEBUG
            if let err = errMsg {
                print("[AllDecksActions] DELETE error: \(String(cString: err))")
            }
            #endif
            sqlite3_free(errMsg)
        }
    }
}

extension AllDecksActions {
    fileprivate static func dbDeleteFolderHierarchy(at folderURL: URL) {
        guard let username = UserSession.currentUsername else {
            return
        }
        let root = DatabaseManager.userFolderURL(username: username)
        let folderPath = folderURL.path
        let relativePath = folderURL.path.replacingOccurrences(of: root.path + "/", with: "")
        let components = relativePath.split(separator: "/").map { String($0) }

        var db: OpaquePointer? = nil
        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            return
        }
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK {
            return
        }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        defer {
            if let db = db {
                sqlite3_close(db)
            }
        }

        guard let userId = dbUserId(for: username, db: db) else {
            return
        }
        if let folderId = dbFindFolderId(userId: userId, components: components, db: db) {
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            dbDeleteSetsUnderPath(prefixPath: folderPath, db: db)
            dbDeleteSetsUnderFolderId(folderId, db: db)
            dbDeleteFolderById(folderId, db: db)
        }
    }

    fileprivate static func dbUserId(for username: String, db: OpaquePointer?) -> Int? {
        let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var stmt: OpaquePointer? = nil
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return nil
        }
        defer {
            sqlite3_finalize(stmt)
        }
        sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if sqlite3_step(stmt) == SQLITE_ROW {
            return Int(sqlite3_column_int64(stmt, 0))
        }
        return nil
    }

    fileprivate static func dbFindFolderId(userId: Int, components: [String], db: OpaquePointer?) -> Int? {
        var parent: Int32? = nil
        for name in components {
            if name.isEmpty {
                continue
            }
            let sql: String
            if parent == nil {
                sql = "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;"
            } else {
                sql = "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
            }
            var stmt: OpaquePointer? = nil
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                return nil
            }
            defer {
                sqlite3_finalize(stmt)
            }
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            if let parentValue = parent {
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(parentValue))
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
        if let parentValue = parent {
            return Int(parentValue)
        }
        return nil
    }

    fileprivate static func dbDeleteFolderById(_ folderId: Int, db: OpaquePointer?) {
        let sql = "DELETE FROM folders WHERE id=?;"
        var stmt: OpaquePointer? = nil
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return
        }
        defer {
            sqlite3_finalize(stmt)
        }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(folderId))
        _ = sqlite3_step(stmt)
    }

    fileprivate static func dbDeleteSetsUnderPath(prefixPath: String, db: OpaquePointer?) {
        let likePrefix: String
        if prefixPath.hasSuffix("/") {
            likePrefix = prefixPath + "%"
        } else {
            likePrefix = prefixPath + "/%"
        }
        let sql = "DELETE FROM flashcard_sets WHERE file_path LIKE ?;"
        var stmt: OpaquePointer? = nil
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return
        }
        defer {
            sqlite3_finalize(stmt)
        }
        sqlite3_bind_text(stmt, 1, (likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
        _ = sqlite3_step(stmt)
    }

    fileprivate static func dbDeleteSetsUnderFolderId(_ folderId: Int, db: OpaquePointer?) {
        let sql = """
        WITH RECURSIVE subfolders(id) AS (
          SELECT id FROM folders WHERE id = ?
          UNION ALL
          SELECT f.id FROM folders f JOIN subfolders s ON f.parent_id = s.id
        )
        DELETE FROM flashcard_sets WHERE folder_id IN (SELECT id FROM subfolders);
        """
        var stmt: OpaquePointer? = nil
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return
        }
        defer {
            sqlite3_finalize(stmt)
        }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(folderId))
        _ = sqlite3_step(stmt)
    }
}
