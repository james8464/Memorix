//
//  Delete.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import SQLite3
import Foundation

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension AllDecksActions
{
    // deletes the provided node from disk, database, and search index using the full selection path
    static func delete(_ node: Node, selectionPath: [Node])
    {
        guard let root = resolveUserRoot() else
        {
            notImplemented("No current user session; cannot delete")
            return
        }

        let fileManager = FileManager.default

        switch node
        {
        case .folder(let folder):
            // Build the exact path to the folder being deleted using the selection path
            #if DEBUG
            print("[AllDecksActions] Attempting to delete folder: \(folder.name)")
            print("[AllDecksActions] Selection path: \(selectionPath.map { $0.name })")
            print("[AllDecksActions] Root path: \(root.path)")
            #endif
            
            // Build the exact path using the selection path instead of searching by name
            let folderURL = buildFolderURL(from: selectionPath, under: root)
            guard let url = folderURL else
            {
                #if DEBUG
                print("[AllDecksActions] Folder not found for deletion: \(folder.name)")
                print("[AllDecksActions] Could not build folder path from selection")
                #endif
                return
            }
            #if DEBUG
            print("[AllDecksActions] Found folder URL: \(url.path)")
            #endif

            if url.standardizedFileURL == root.standardizedFileURL
            {
                Sound.error()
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
                Sound.delete()
            }
            catch
            {
                #if DEBUG
                print("[AllDecksActions] Failed to delete folder: \(error.localizedDescription)")
                #endif
            }

        case .set(let set):
            // For sets, we can still use the name-based search since sets have unique names
            guard let url = findSetFileURL(named: set.name, under: root) else
            {
                #if DEBUG
                print("[AllDecksActions] Set not found for deletion: \(set.name)")
                #endif
                return
            }

            do
            {
                try fileManager.removeItem(at: url)
                #if DEBUG
                print("[AllDecksActions] Deleted set at: \(url.path)")
                #endif
                deleteFlashcardSetRecord(filePath: url.path)
                si_deleteSetNode(fileURL: url)
                AllDecksActions.notifyDataChanged()
                Sound.delete()
            }
            catch
            {
                #if DEBUG
                print("[AllDecksActions] Failed to delete set: \(error.localizedDescription)")
                #endif
            }
        }
    }
    
    // Legacy delete function for backward compatibility
    // deletes the provided node from disk, database, and search index
    static func delete(_ node: Node)
    {
        guard let root = resolveUserRoot() else
        {
            notImplemented("No current user session; cannot delete")
            return
        }

        let fileManager = FileManager.default

        switch node
        {
        case .folder(let folder):
            guard let url = findFolderURL(named: folder.name, under: root) else
            {
                #if DEBUG
                print("[AllDecksActions] Folder not found for deletion: \(folder.name)")
                #endif
                return
            }

            if url.standardizedFileURL == root.standardizedFileURL
            {
                Sound.error()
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
                Sound.delete()
            }
            catch
            {
                #if DEBUG
                print("[AllDecksActions] Failed to delete folder: \(error.localizedDescription)")
                #endif
            }

        case .set(let set):
            guard let url = findSetFileURL(named: set.name, under: root) else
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
                Sound.delete()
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
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK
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

        defer { if let dbUnwrapped = db { sqlite3_close(dbUnwrapped) } }

        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        // Resolve set id first
        var setId: Int64 = 0
        var stmt: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, "SELECT id FROM flashcard_sets WHERE file_path=? LIMIT 1;", -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, (filePath as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if sqlite3_step(stmt) == SQLITE_ROW { setId = sqlite3_column_int64(stmt, 0) }
            sqlite3_finalize(stmt)
        }
        if setId != 0 {
            // Delete progress rows referencing flashcards of this set
            var dStmt: OpaquePointer?
            let delProg = "DELETE FROM flashcard_progress WHERE flashcard_id IN (SELECT id FROM flashcards WHERE set_id=?);"
            if sqlite3_prepare_v2(db, delProg, -1, &dStmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(dStmt, 1, setId)
                _ = sqlite3_step(dStmt)
                sqlite3_finalize(dStmt)
            }
            // Delete per-set aggregates
            if sqlite3_prepare_v2(db, "DELETE FROM set_progress WHERE set_id=?;", -1, &dStmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(dStmt, 1, setId)
                _ = sqlite3_step(dStmt)
                sqlite3_finalize(dStmt)
            }
            
            // Delete Memory Ladder data for this set
            // Delete ladder round items (references flashcards)
            if sqlite3_prepare_v2(db, "DELETE FROM ladder_round_items WHERE flashcard_id IN (SELECT id FROM flashcards WHERE set_id=?);", -1, &dStmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(dStmt, 1, setId)
                _ = sqlite3_step(dStmt)
                sqlite3_finalize(dStmt)
            }
            
            // Delete ladder rounds (references sessions)
            if sqlite3_prepare_v2(db, "DELETE FROM ladder_rounds WHERE session_id IN (SELECT id FROM ladder_sessions WHERE set_id=?);", -1, &dStmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(dStmt, 1, setId)
                _ = sqlite3_step(dStmt)
                sqlite3_finalize(dStmt)
            }
            
            // Delete ladder sessions for this set
            if sqlite3_prepare_v2(db, "DELETE FROM ladder_sessions WHERE set_id=?;", -1, &dStmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(dStmt, 1, setId)
                _ = sqlite3_step(dStmt)
                sqlite3_finalize(dStmt)
            }
            
            // Note: card_difficulty table removed - difficulty now stored in flashcard_progress.avg_difficulty
            
            // Delete flashcards for this set
            if sqlite3_prepare_v2(db, "DELETE FROM flashcards WHERE set_id=?;", -1, &dStmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(dStmt, 1, setId)
                _ = sqlite3_step(dStmt)
                sqlite3_finalize(dStmt)
            }
            // Finally delete the set row
            if sqlite3_prepare_v2(db, "DELETE FROM flashcard_sets WHERE id=?;", -1, &dStmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(dStmt, 1, setId)
                _ = sqlite3_step(dStmt)
                sqlite3_finalize(dStmt)
            }
        } else {
            #if DEBUG
            let errorMessage = String(cString: sqlite3_errmsg(db))
            print("[AllDecksActions] Could not resolve set id for path: \(filePath) — \(errorMessage)")
            #endif
        }
    }
}

extension AllDecksActions
{
    // Builds the exact folder URL from the selection path
    fileprivate static func buildFolderURL(from selectionPath: [Node], under root: URL) -> URL?
    {
        // Start with the root URL
        var currentURL = root
        
        // Skip the first element (root folder) since it's already included in the root URL
        // Walk through the remaining selection path to build the exact path
        for node in selectionPath.dropFirst()
        {
            currentURL = currentURL.appendingPathComponent(node.name, isDirectory: true)
        }
        
        // Verify the path exists and is a directory
        let fileManager = FileManager.default
        var isDirectory: ObjCBool = false
        if fileManager.fileExists(atPath: currentURL.path, isDirectory: &isDirectory) && isDirectory.boolValue
        {
            return currentURL
        }
        
        return nil
    }
    
    // Finds a folder by name in the hierarchy, returning the first match
    // This is a temporary solution - ideally we should pass the exact path
    fileprivate static func findFolderInHierarchy(named folderName: String, under root: URL) -> URL?
    {
        let fileManager = FileManager.default
        
        // First check if it's a direct child of root
        let directPath = root.appendingPathComponent(folderName, isDirectory: true)
        var isDirectory: ObjCBool = false
        if fileManager.fileExists(atPath: directPath.path, isDirectory: &isDirectory) && isDirectory.boolValue
        {
            #if DEBUG
            print("[AllDecksActions] findFolderInHierarchy - Found direct child: \(directPath.path)")
            #endif
            return directPath
        }
        
        // If not found as direct child, search recursively
        return findFolderRecursively(named: folderName, in: root)
    }
    
    // Recursively searches for a folder by name
    fileprivate static func findFolderRecursively(named folderName: String, in directory: URL) -> URL?
    {
        let fileManager = FileManager.default
        
        do {
            let contents = try fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isDirectoryKey], options: [])
            
            for item in contents
            {
                var isDirectory: ObjCBool = false
                if fileManager.fileExists(atPath: item.path, isDirectory: &isDirectory) && isDirectory.boolValue
                {
                    if item.lastPathComponent == folderName
                    {
                        #if DEBUG
                        print("[AllDecksActions] findFolderRecursively - Found: \(item.path)")
                        #endif
                        return item
                    }
                    
                    // Recursively search in subdirectories
                    if let found = findFolderRecursively(named: folderName, in: item)
                    {
                        return found
                    }
                }
            }
        } catch {
            #if DEBUG
            print("[AllDecksActions] findFolderRecursively - Error reading directory \(directory.path): \(error)")
            #endif
        }
        
        return nil
    }
    
    // delete a folder hierarchy from the database using its url
    fileprivate static func dbDeleteFolderHierarchy(at folderURL: URL)
    {
        guard let root = UserSession.getCurrentUserRoot() else { return }
        let folderPath = folderURL.path
        let relativePath = folderURL.path.replacingOccurrences(of: root.path + "/", with: "")
        let components = relativePath.split(separator: "/").map { String($0) }

        var db: OpaquePointer? = nil
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch { return }

        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK { return }

        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        defer { if let dbUnwrapped = db { sqlite3_close(dbUnwrapped) } }

        guard let username = UserSession.currentUsername,
              let userId = dbUserId(for: username, db: db) else { return }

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
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) != SQLITE_OK { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if sqlite3_step(stmt) == SQLITE_ROW
        {
            return Int(sqlite3_column_int64(stmt, 0))
        }
        return nil
    }

    // find a folder id by walking path components for a user
    fileprivate static func dbFindFolderId(userId: Int, components: [String], db: OpaquePointer?) -> Int?
    {
        var parent: Int32? = nil
        for name in components
        {
            if name.isEmpty { continue }
            let sql = parent == nil
                ? "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;"
                : "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
            var stmt: OpaquePointer? = nil
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) != SQLITE_OK { return nil }
            defer { sqlite3_finalize(stmt) }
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
            if sqlite3_step(stmt) == SQLITE_ROW
            {
                parent = sqlite3_column_int(stmt, 0)
            }
            else
            {
                return nil
            }
        }
        if let parentValue = parent { return Int(parentValue) }
        return nil
    }

    // delete a folder by id
    fileprivate static func dbDeleteFolderById(_ folderId: Int, db: OpaquePointer?)
    {
        let sql = "DELETE FROM folders WHERE id=?;"
        var stmt: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) != SQLITE_OK { return }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(folderId))
        _ = sqlite3_step(stmt)
    }

    // delete set records whose file path starts with a prefix
    fileprivate static func dbDeleteSetsUnderPath(prefixPath: String, db: OpaquePointer?)
    {
        let likePrefix = prefixPath.hasSuffix("/") ? prefixPath + "%" : prefixPath + "/%"

        // Use a transaction to ensure consistency
        _ = sqlite3_exec(db, "BEGIN IMMEDIATE;", nil, nil, nil)

        // 1) Delete per-flashcard progress for flashcards whose set's file_path matches the prefix
        var stmt: OpaquePointer?
        var sql = "DELETE FROM flashcard_progress WHERE flashcard_id IN (SELECT f.id FROM flashcards f JOIN flashcard_sets s ON s.id = f.set_id WHERE s.file_path LIKE ?);"
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, (likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }

        // 2) Delete per-set aggregates
        stmt = nil
        sql = "DELETE FROM set_progress WHERE set_id IN (SELECT id FROM flashcard_sets WHERE file_path LIKE ?);"
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, (likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }

        // 2.5) Delete Memory Ladder data for matching sets
        // Delete ladder round items (references flashcards)
        stmt = nil
        sql = "DELETE FROM ladder_round_items WHERE flashcard_id IN (SELECT f.id FROM flashcards f JOIN flashcard_sets s ON s.id = f.set_id WHERE s.file_path LIKE ?);"
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, (likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
        
        // Delete ladder rounds (references sessions)
        stmt = nil
        sql = "DELETE FROM ladder_rounds WHERE session_id IN (SELECT id FROM ladder_sessions WHERE set_id IN (SELECT id FROM flashcard_sets WHERE file_path LIKE ?));"
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, (likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
        
        // Delete ladder sessions for matching sets
        stmt = nil
        sql = "DELETE FROM ladder_sessions WHERE set_id IN (SELECT id FROM flashcard_sets WHERE file_path LIKE ?);"
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, (likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
        

        // 3) Delete flashcards for matching sets
        stmt = nil
        sql = "DELETE FROM flashcards WHERE set_id IN (SELECT id FROM flashcard_sets WHERE file_path LIKE ?);"
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, (likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }

        // 4) Finally delete the sets themselves
        stmt = nil
        sql = "DELETE FROM flashcard_sets WHERE file_path LIKE ?;"
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, (likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }

        _ = sqlite3_exec(db, "COMMIT;", nil, nil, nil)
    }

    // delete set records that belong to a folder subtree by id
    fileprivate static func dbDeleteSetsUnderFolderId(_ folderId: Int, db: OpaquePointer?)
    {
        _ = sqlite3_exec(db, "BEGIN IMMEDIATE;", nil, nil, nil)

        var stmt: OpaquePointer?

        // 1) Delete per-flashcard progress for flashcards in sets under the folder subtree
        var sql = """
        WITH RECURSIVE subfolders(id) AS (
          SELECT ?
          UNION ALL
          SELECT f.id FROM folders f JOIN subfolders s ON f.parent_id = s.id
        )
        DELETE FROM flashcard_progress
        WHERE flashcard_id IN (
          SELECT fc.id
          FROM flashcards fc
          WHERE fc.set_id IN (
            SELECT s.id FROM flashcard_sets s WHERE s.folder_id IN (SELECT id FROM subfolders)
          )
        );
        """
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(folderId))
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }

        // 2) Delete per-set aggregates for matching sets
        stmt = nil
        sql = """
        WITH RECURSIVE subfolders(id) AS (
          SELECT ?
          UNION ALL
          SELECT f.id FROM folders f JOIN subfolders s ON f.parent_id = s.id
        )
        DELETE FROM set_progress
        WHERE set_id IN (
          SELECT s.id FROM flashcard_sets s WHERE s.folder_id IN (SELECT id FROM subfolders)
        );
        """
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(folderId))
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }

        // 3) Delete flashcards for matching sets
        stmt = nil
        sql = """
        WITH RECURSIVE subfolders(id) AS (
          SELECT ?
          UNION ALL
          SELECT f.id FROM folders f JOIN subfolders s ON f.parent_id = s.id
        )
        DELETE FROM flashcards
        WHERE set_id IN (
          SELECT s.id FROM flashcard_sets s WHERE s.folder_id IN (SELECT id FROM subfolders)
        );
        """
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(folderId))
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }

        // 4) Finally delete the sets themselves
        stmt = nil
        sql = """
        WITH RECURSIVE subfolders(id) AS (
          SELECT ?
          UNION ALL
          SELECT f.id FROM folders f JOIN subfolders s ON f.parent_id = s.id
        )
        DELETE FROM flashcard_sets
        WHERE folder_id IN (SELECT id FROM subfolders);
        """
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(folderId))
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }

        _ = sqlite3_exec(db, "COMMIT;", nil, nil, nil)
    }
}

extension AllDecksActions
{
    // delete a specific set node from the search index
    fileprivate static func si_deleteSetNode(fileURL: URL)
    {
        guard UserSession.currentUsername != nil else { return }
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch { return }
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK { return }
        defer { if let dbUnwrapped = db { sqlite3_close(dbUnwrapped) } }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        guard let username = UserSession.currentUsername else { return }
        let root = DatabaseManager.userFolderURL(username: username)
        let rootPath = root.path.hasSuffix("/") ? root.path : root.path + "/"
        let rel = fileURL.path.replacingOccurrences(of: rootPath, with: "")
        var parts = rel.split(separator: "/").map(String.init)
        guard !parts.isEmpty else { return }
        let setName = URL(fileURLWithPath: parts.removeLast()).deletingPathExtension().lastPathComponent
        guard let username = UserSession.currentUsername else { return }
        let uid = SetPersistence.dbUserId(for: username, db: db)
        guard let userId = uid else { return }
        let rootId = si_findRootNodeId(userId: userId, rootName: root.lastPathComponent, db: db)
        guard let rid = rootId else { return }
        var parentId: Int64 = rid
        for comp in parts where !comp.isEmpty
        {
            if let nextId = si_findChildNodeId(parentId: parentId, userId: userId, type: "folder", name: comp, db: db)
            {
                parentId = nextId
            }
            else
            {
                si_deleteNodesBy(userId: userId, type: "set", name: setName, db: db)
                return
            }
        }
        if let setNodeId = si_findChildNodeId(parentId: parentId, userId: userId, type: "set", name: setName, db: db)
        {
            si_deleteNodeById(setNodeId, db: db)
        }
        else
        {
            si_deleteNodesBy(userId: userId, type: "set", name: setName, db: db)
        }
    }

    // delete a folder subtree from the search index
    fileprivate static func si_deleteFolderSubtree(folderURL: URL)
    {
        guard UserSession.currentUsername != nil else { return }
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch { return }
        var db: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK { return }
        defer { if let dbUnwrapped = db { sqlite3_close(dbUnwrapped) } }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        guard let username = UserSession.currentUsername,
              let userId = SetPersistence.dbUserId(for: username, db: db) else { return }
        let root = DatabaseManager.userFolderURL(username: username)
        let rootPath = root.path.hasSuffix("/") ? root.path : root.path + "/"
        let rel = folderURL.path.replacingOccurrences(of: rootPath, with: "")
        let parts = rel.split(separator: "/").map(String.init)
        guard let rid = si_findRootNodeId(userId: userId, rootName: root.lastPathComponent, db: db) else { return }
        var currentId: Int64 = rid
        for comp in parts where !comp.isEmpty
        {
            if let nextId = si_findChildNodeId(parentId: currentId, userId: userId, type: "folder", name: comp, db: db)
            {
                currentId = nextId
            }
            else
            {
                return
            }
        }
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
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) != SQLITE_OK { return nil }
        defer { sqlite3_finalize(stmt) }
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
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) != SQLITE_OK { return nil }
        defer { sqlite3_finalize(stmt) }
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

