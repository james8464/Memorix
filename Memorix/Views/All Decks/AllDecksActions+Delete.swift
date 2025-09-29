import SwiftUI
import SQLite3
import Foundation

// Provide SQLITE_TRANSIENT for Swift SQLite3 bindings
private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension AllDecksActions
{
    // delete the provided node from disk, database, and search index
    static func delete(_ node: Node)
    {
        // Resolve the current user's root folder in Application Support
        guard let root = resolveUserRoot()
        else
        {
            notImplemented("No current user session; cannot delete")
            return
        }

        let fileManager = FileManager.default

        switch node
        {
        case .folder(let folder):
            // Find the folder URL by name (first match) and remove it
            guard let url = findFolderURL(named: folder.name, under: root)
            else
            {
                #if DEBUG
                print("[AllDecksActions] Folder not found for deletion: \(folder.name)")
                #endif
                return
            }

            // Prevent deleting the main user root folder
            if url.standardizedFileURL == root.standardizedFileURL
            {
                rr_showInfo(title: "Not Allowed", message: "You can't delete your main user folder.")
                return
            }

            do
            {
                try fileManager.removeItem(at: url)
                #if DEBUG
                print("[AllDecksActions] Deleted folder at: \(url.path)")
                #endif
                dbDeleteFolderHierarchy(at: url)
                si_deleteFolderSubtree(folderURL: url)
                AllDecksActions.notifyDataChanged()
            }
            catch
            {
                #if DEBUG
                print("[AllDecksActions] Failed to delete folder: \(error.localizedDescription)")
                #endif
            }

        case .set(let set):
            // Find the file representing the set (match by name without extension)
            guard let url = findSetFileURL(named: set.name, under: root)
            else
            {
                #if DEBUG
                print("[AllDecksActions] Set file not found for deletion: \(set.name)")
                #endif
                return
            }

            do
            {
                try fileManager.removeItem(at: url)
                #if DEBUG
                print("[AllDecksActions] Deleted set file at: \(url.path)")
                #endif
                deleteFlashcardSetRecord(filePath: url.path)
                si_deleteSetNode(fileURL: url)
                AllDecksActions.notifyDataChanged()
            }
            catch
            {
                #if DEBUG
                print("[AllDecksActions] Failed to delete set file: \(error.localizedDescription)")
                #endif
            }
        }
    }
}

extension AllDecksActions
{
    // delete the flashcard_set row for a file path from the database
    fileprivate static func deleteFlashcardSetRecord(filePath: String)
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            #if DEBUG
            print("[AllDecksActions] DB ensure failed: \(error.localizedDescription)")
            #endif
            return
        }

        var db: OpaquePointer? = nil
        let openResult = sqlite3_open(DatabaseManager.databaseURL.path, &db)
        if openResult != SQLITE_OK
        {
            #if DEBUG
            if let dbUnwrapped = db
            {
                let errorMessage = String(cString: sqlite3_errmsg(dbUnwrapped))
                print("[AllDecksActions] DB open error: \(errorMessage)")
            }
            #endif
            return
        }

        defer
        {
            if let dbUnwrapped = db
            {
                sqlite3_close(dbUnwrapped)
            }
        }

        let safePath = filePath.replacingOccurrences(of: "'", with: "''")
        let sql = "DELETE FROM flashcard_sets WHERE file_path='\(safePath)';"

        var errMsg: UnsafeMutablePointer<Int8>? = nil
        let resultCode = sqlite3_exec(db, sql, nil, nil, &errMsg)
        if resultCode != SQLITE_OK
        {
            #if DEBUG
            if let err = errMsg
            {
                let errorMessage = String(cString: err)
                print("[AllDecksActions] DELETE error: \(errorMessage)")
            }
            #endif
            sqlite3_free(errMsg)
        }
    }
}

extension AllDecksActions
{
    // delete a folder hierarchy from the database using its url
    fileprivate static func dbDeleteFolderHierarchy(at folderURL: URL)
    {
        guard let username = UserSession.currentUsername
        else
        {
            return
        }

        let root = DatabaseManager.userFolderURL(username: username)
        let folderPath = folderURL.path
        let relativePath = folderURL.path.replacingOccurrences(of: root.path + "/", with: "")
        let components = relativePath.split(separator: "/").map { String($0) }

        var db: OpaquePointer? = nil
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }

        let openResult = sqlite3_open(DatabaseManager.databaseURL.path, &db)
        if openResult != SQLITE_OK
        {
            return
        }

        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        defer
        {
            if let dbUnwrapped = db
            {
                sqlite3_close(dbUnwrapped)
            }
        }

        guard let userId = dbUserId(for: username, db: db)
        else
        {
            return
        }

        let folderId = dbFindFolderId(userId: userId, components: components, db: db)
        if let folderId = folderId
        {
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            dbDeleteSetsUnderPath(prefixPath: folderPath, db: db)
            dbDeleteSetsUnderFolderId(folderId, db: db)
            dbDeleteFolderById(folderId, db: db)
        }
    }

    // get the user id for a username
    fileprivate static func dbUserId(for username: String, db: OpaquePointer?) -> Int?
    {
        let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"

        var stmt: OpaquePointer? = nil
        let prepareResult = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
        if prepareResult != SQLITE_OK
        {
            return nil
        }

        defer
        {
            sqlite3_finalize(stmt)
        }

        sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)

        let stepResult = sqlite3_step(stmt)
        if stepResult == SQLITE_ROW
        {
            let id = sqlite3_column_int64(stmt, 0)
            return Int(id)
        }

        return nil
    }

    // find a folder id by walking path components for a user
    fileprivate static func dbFindFolderId(userId: Int, components: [String], db: OpaquePointer?) -> Int?
    {
        var parent: Int32? = nil

        for name in components
        {
            if name.isEmpty
            {
                continue
            }

            let sql: String
            if parent == nil
            {
                sql = "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;"
            }
            else
            {
                sql = "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
            }

            var stmt: OpaquePointer? = nil
            let prepareResult = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
            if prepareResult != SQLITE_OK
            {
                return nil
            }

            defer
            {
                sqlite3_finalize(stmt)
            }

            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))

            if let parentValue = parent
            {
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(parentValue))
                sqlite3_bind_text(stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            }
            else
            {
                sqlite3_bind_text(stmt, 2, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            }

            let stepResult = sqlite3_step(stmt)
            if stepResult == SQLITE_ROW
            {
                parent = sqlite3_column_int(stmt, 0)
            }
            else
            {
                return nil
            }
        }

        if let parentValue = parent
        {
            return Int(parentValue)
        }

        return nil
    }

    // delete a folder by id
    fileprivate static func dbDeleteFolderById(_ folderId: Int, db: OpaquePointer?)
    {
        let sql = "DELETE FROM folders WHERE id=?;"

        var stmt: OpaquePointer? = nil
        let prepareResult = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
        if prepareResult != SQLITE_OK
        {
            return
        }

        defer
        {
            sqlite3_finalize(stmt)
        }

        sqlite3_bind_int64(stmt, 1, sqlite3_int64(folderId))
        _ = sqlite3_step(stmt)
    }

    // delete set records whose file path starts with a prefix
    fileprivate static func dbDeleteSetsUnderPath(prefixPath: String, db: OpaquePointer?)
    {
        let likePrefix: String
        if prefixPath.hasSuffix("/")
        {
            likePrefix = prefixPath + "%"
        }
        else
        {
            likePrefix = prefixPath + "/%"
        }

        let sql = "DELETE FROM flashcard_sets WHERE file_path LIKE ?;"

        var stmt: OpaquePointer? = nil
        let prepareResult = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
        if prepareResult != SQLITE_OK
        {
            return
        }

        defer
        {
            sqlite3_finalize(stmt)
        }

        sqlite3_bind_text(stmt, 1, (likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
        _ = sqlite3_step(stmt)
    }

    // delete set records that belong to a folder subtree by id
    fileprivate static func dbDeleteSetsUnderFolderId(_ folderId: Int, db: OpaquePointer?)
    {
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
        if prepareResult != SQLITE_OK
        {
            return
        }

        defer
        {
            sqlite3_finalize(stmt)
        }

        sqlite3_bind_int64(stmt, 1, sqlite3_int64(folderId))
        _ = sqlite3_step(stmt)
    }
}

extension AllDecksActions
{
    // delete a specific set node from the search index
    fileprivate static func si_deleteSetNode(fileURL: URL)
    {
        guard let username = UserSession.currentUsername
        else
        {
            return
        }

        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }

        var db: OpaquePointer?
        let openOK = sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK
        guard openOK
        else
        {
            return
        }

        defer
        {
            if let dbUnwrapped = db
            {
                sqlite3_close(dbUnwrapped)
            }
        }

        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        // Compute relative components (folders + filename without extension)
        let root = DatabaseManager.userFolderURL(username: username)
        let rootPath = root.path.hasSuffix("/") ? root.path : root.path + "/"
        let rel = fileURL.path.replacingOccurrences(of: rootPath, with: "")
        var parts = rel.split(separator: "/").map(String.init)

        guard !parts.isEmpty
        else
        {
            return
        }

        let setName = URL(fileURLWithPath: parts.removeLast()).deletingPathExtension().lastPathComponent

        // Resolve user id
        let uid = SetPersistence.dbUserId(for: username, db: db)
        guard let userId = uid
        else
        {
            return
        }

        // Find root node id (folder with name=username and no incoming edge)
        let rootId = si_findRootNodeId(userId: userId, rootName: root.lastPathComponent, db: db)
        guard let rid = rootId
        else
        {
            return
        }

        // Walk folder components to the parent folder node
        var parentId: Int64 = rid

        for comp in parts where !comp.isEmpty
        {
            if let nextId = si_findChildNodeId(parentId: parentId, userId: userId, type: "folder", name: comp, db: db)
            {
                parentId = nextId
            }
            else
            {
                // If we cannot resolve the exact path, fall back to deleting by name (best effort)
                si_deleteNodesBy(userId: userId, type: "set", name: setName, db: db)
                return
            }
        }

        // Resolve the set node under the parent and delete it
        if let setNodeId = si_findChildNodeId(parentId: parentId, userId: userId, type: "set", name: setName, db: db)
        {
            si_deleteNodeById(setNodeId, db: db)
        }
        else
        {
            // Fallback: delete any set nodes with this name for the user
            si_deleteNodesBy(userId: userId, type: "set", name: setName, db: db)
        }
    }

    // delete a folder subtree from the search index
    fileprivate static func si_deleteFolderSubtree(folderURL: URL)
    {
        guard let username = UserSession.currentUsername
        else
        {
            return
        }

        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }

        var db: OpaquePointer?
        let openOK = sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK
        guard openOK
        else
        {
            return
        }

        defer
        {
            if let dbUnwrapped = db
            {
                sqlite3_close(dbUnwrapped)
            }
        }

        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        let root = DatabaseManager.userFolderURL(username: username)
        let rootPath = root.path.hasSuffix("/") ? root.path : root.path + "/"
        let rel = folderURL.path.replacingOccurrences(of: rootPath, with: "")
        let parts = rel.split(separator: "/").map(String.init)

        guard let userId = SetPersistence.dbUserId(for: username, db: db)
        else
        {
            return
        }

        guard let rid = si_findRootNodeId(userId: userId, rootName: root.lastPathComponent, db: db)
        else
        {
            return
        }

        var currentId: Int64 = rid

        for comp in parts where !comp.isEmpty
        {
            if let nextId = si_findChildNodeId(parentId: currentId, userId: userId, type: "folder", name: comp, db: db)
            {
                currentId = nextId
            }
            else
            {
                // Could not resolve exact path; nothing to delete in index
                return
            }
        }

        // Delete the folder node and all descendants via recursive CTE
        let cte = """
        WITH RECURSIVE sub(nid) AS (
          SELECT ?
          UNION ALL
          SELECT n.id FROM search_edges e
          JOIN search_nodes n ON n.id = e.child_id
          JOIN sub s ON e.parent_id = s.nid
        )
        DELETE FROM search_nodes WHERE id IN (SELECT nid FROM sub);
        """

        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, cte, -1, &stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(stmt, 1, currentId)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
    }

    // find the root node id for a user by name
    fileprivate static func si_findRootNodeId(userId: Int, rootName: String, db: OpaquePointer?) -> Int64?
    {
        let sql = """
        SELECT n.id
        FROM search_nodes n
        LEFT JOIN search_edges e ON e.child_id = n.id
        WHERE n.user_id=? AND n.type='folder' AND n.name=? AND e.child_id IS NULL
        LIMIT 1;
        """

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK
        else
        {
            return nil
        }

        defer
        {
            sqlite3_finalize(stmt)
        }

        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        sqlite3_bind_text(stmt, 2, (rootName as NSString).utf8String, -1, SQLITE_TRANSIENT)

        if sqlite3_step(stmt) == SQLITE_ROW
        {
            return sqlite3_column_int64(stmt, 0)
        }

        return nil
    }

    // find a child node id by parent, type, and name
    fileprivate static func si_findChildNodeId(parentId: Int64, userId: Int, type: String, name: String, db: OpaquePointer?) -> Int64?
    {
        let sql = """
        SELECT n.id
        FROM search_edges e
        JOIN search_nodes n ON n.id = e.child_id
        WHERE e.parent_id=? AND n.user_id=? AND n.type=? AND n.name=?
        LIMIT 1;
        """

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK
        else
        {
            return nil
        }

        defer
        {
            sqlite3_finalize(stmt)
        }

        sqlite3_bind_int64(stmt, 1, parentId)
        sqlite3_bind_int64(stmt, 2, sqlite3_int64(userId))
        sqlite3_bind_text(stmt, 3, (type as NSString).utf8String, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 4, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)

        if sqlite3_step(stmt) == SQLITE_ROW
        {
            return sqlite3_column_int64(stmt, 0)
        }

        return nil
    }

    // delete a search node by id
    fileprivate static func si_deleteNodeById(_ nodeId: Int64, db: OpaquePointer?)
    {
        let sql = "DELETE FROM search_nodes WHERE id=?;"

        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(stmt, 1, nodeId)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
    }

    // delete search nodes by user, type, and name
    fileprivate static func si_deleteNodesBy(userId: Int, type: String, name: String, db: OpaquePointer?)
    {
        let sql = "DELETE FROM search_nodes WHERE user_id=? AND type=? AND name=?;"

        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK
        {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_text(stmt, 2, (type as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
    }
}
