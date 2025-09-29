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

        // Insert set row (ignore if already present)
        let insertSQL = "INSERT OR IGNORE INTO flashcard_sets (user_id, folder_id, name, file_path) VALUES (?,?,?,?);"
        var stmt: OpaquePointer?
        let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        guard sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        if let pid = parentId
        {
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(pid))
        }
        else
        {
            sqlite3_bind_null(stmt, 2)
        }
        sqlite3_bind_text(stmt, 3, (setName as NSString).utf8String, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 4, (fileURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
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

        // Create new folder row
        let insertSQL = parentId == nil ?
        "INSERT INTO folders (user_id, name, parent_id) VALUES (?,?,NULL);" :
        "INSERT INTO folders (user_id, name, parent_id) VALUES (?,?,?);"
        guard sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK
        else
        {
            return nil
        }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        sqlite3_bind_text(stmt, 2, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if let pid = parentId
        {
            sqlite3_bind_int64(stmt, 3, sqlite3_int64(pid))
        }
        guard sqlite3_step(stmt) == SQLITE_DONE
        else
        {
            sqlite3_finalize(stmt)
            return nil
        }
        sqlite3_finalize(stmt)
        return Int(sqlite3_last_insert_rowid(db))
    }
}
