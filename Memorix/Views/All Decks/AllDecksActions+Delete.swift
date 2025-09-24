import SwiftUI
import SQLite3
import Foundation

// Provide SQLITE_TRANSIENT for Swift SQLite3 bindings
private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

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
        let openResult = sqlite3_open(DatabaseManager.databaseURL.path, &db)
        if openResult != SQLITE_OK {
            #if DEBUG
            if let db = db {
                let errorMessage = String(cString: sqlite3_errmsg(db))
                print("[AllDecksActions] DB open error: \(errorMessage)")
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
                let errorMessage = String(cString: err)
                print("[AllDecksActions] DELETE error: \(errorMessage)")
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

        let openResult = sqlite3_open(DatabaseManager.databaseURL.path, &db)
        if openResult != SQLITE_OK {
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

        let folderId = dbFindFolderId(userId: userId, components: components, db: db)
        if let folderId = folderId {
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            dbDeleteSetsUnderPath(prefixPath: folderPath, db: db)
            dbDeleteSetsUnderFolderId(folderId, db: db)
            dbDeleteFolderById(folderId, db: db)
        }
    }

    fileprivate static func dbUserId(for username: String, db: OpaquePointer?) -> Int? {
        let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var stmt: OpaquePointer? = nil
        let prepareResult = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
        if prepareResult != SQLITE_OK {
            return nil
        }
        defer {
            sqlite3_finalize(stmt)
        }
        sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        let stepResult = sqlite3_step(stmt)
        if stepResult == SQLITE_ROW {
            let id = sqlite3_column_int64(stmt, 0)
            return Int(id)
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
            let prepareResult = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
            if prepareResult != SQLITE_OK {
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
            let stepResult = sqlite3_step(stmt)
            if stepResult == SQLITE_ROW {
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
        let prepareResult = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
        if prepareResult != SQLITE_OK {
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
        let prepareResult = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
        if prepareResult != SQLITE_OK {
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
        let prepareResult = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
        if prepareResult != SQLITE_OK {
            return
        }
        defer {
            sqlite3_finalize(stmt)
        }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(folderId))
        _ = sqlite3_step(stmt)
    }
}

