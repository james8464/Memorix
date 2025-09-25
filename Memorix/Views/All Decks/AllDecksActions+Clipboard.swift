import SwiftUI
import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension AllDecksActions {
    // MARK: - Clipboard model
    fileprivate enum ClipboardItem {
        case folder(name: String)
        case set(name: String)
    }

    // In-memory clipboard for the app
    fileprivate static var clipboard: ClipboardItem? = nil

    // MARK: - Public API
    static func copy(_ node: Node) {
        switch node {
        case .folder(let f):
            clipboard = .folder(name: f.name)
        case .set(let s):
            clipboard = .set(name: s.name)
        }
    }

    static func hasClipboardItem() -> Bool { clipboard != nil }

    static func canPaste(into node: Node) -> Bool {
        guard clipboard != nil else { return false }
        // We allow pasting into any folder or into the parent of a set
        return true
    }

    static func paste(into node: Node) {
        guard let root = resolveUserRoot(), let username = UserSession.currentUsername else { return }
        guard let item = clipboard else { return }

        // Resolve destination folder URL
        let destFolderURL: URL?
        switch node {
        case .folder(let f):
            destFolderURL = findFolderURL(named: f.name, under: root)
        case .set(let s):
            // paste alongside the set (its parent folder)
            if let setURL = findSetFileURL(named: s.name, under: root) {
                destFolderURL = setURL.deletingLastPathComponent()
            } else {
                destFolderURL = nil
            }
        }
        guard let destination = destFolderURL else { return }

        do {
            switch item {
            case .folder(let name):
                try cp_pasteFolder(named: name, to: destination, underRoot: root, username: username)
            case .set(let name):
                try cp_pasteSet(named: name, to: destination, underRoot: root, username: username)
            }
        } catch {
            #if DEBUG
            print("[AllDecksActions] Paste failed: \(error.localizedDescription)")
            #endif
        }

        // Notify UI on main
        notifyDataChanged()
    }
}

// MARK: - Implementation
fileprivate extension AllDecksActions {
    static func cp_pasteSet(named setName: String, to destinationFolder: URL, underRoot root: URL, username: String) throws {
        let fm = FileManager.default
        guard let sourceURL = findSetFileURL(named: setName, under: root) else { throw NSError(domain: "AllDecksActions", code: 1, userInfo: [NSLocalizedDescriptionKey: "Source set not found"]) }
        let ext = sourceURL.pathExtension
        let base = sourceURL.deletingPathExtension().lastPathComponent
        let newBase = nextAvailableName(for: base, in: destinationFolder, isDirectory: false, fileExtension: ext)
        let destURL = destinationFolder.appendingPathComponent(newBase).appendingPathExtension(ext)
        try fm.copyItem(at: sourceURL, to: destURL)
        // DB insert for the new set
        cp_dbInsertSet(fileURL: destURL, underRoot: root, username: username)
    }

    static func cp_pasteFolder(named folderName: String, to destinationFolder: URL, underRoot root: URL, username: String) throws {
        let fm = FileManager.default
        guard let sourceURL = findFolderURL(named: folderName, under: root) else { throw NSError(domain: "AllDecksActions", code: 2, userInfo: [NSLocalizedDescriptionKey: "Source folder not found"]) }
        let newName = nextAvailableName(for: sourceURL.lastPathComponent, in: destinationFolder, isDirectory: true, fileExtension: nil)
        let destURL = destinationFolder.appendingPathComponent(newName, isDirectory: true)
        try fm.copyItem(at: sourceURL, to: destURL)
        // Insert the folder and its substructure into DB
        cp_dbInsertFolder(at: destURL, underRoot: root, username: username)
        cp_dbInsertSetsRecursively(under: destURL, underRoot: root, username: username)
    }

    static func cp_dbInsertSetsRecursively(under folder: URL, underRoot root: URL, username: String) {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else { return }
        for case let url as URL in enumerator {
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if isDir {
                // ensure folder exists in DB too
                cp_dbInsertFolder(at: url, underRoot: root, username: username)
            } else {
                cp_dbInsertSet(fileURL: url, underRoot: root, username: username)
            }
        }
    }
}

// MARK: - DB helpers
fileprivate extension AllDecksActions {
    static func cp_dbInsertSet(fileURL: URL, underRoot root: URL, username: String) {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
        defer { if let db { sqlite3_close(db) } }

        guard let userId = cp_dbUserId(for: username, db: db) else { return }

        // Resolve folder id chain for parent folder
        let parentFolderURL = fileURL.deletingLastPathComponent()
        let rootPath = root.path.hasSuffix("/") ? root.path : root.path + "/"
        let rel = parentFolderURL.path.replacingOccurrences(of: rootPath, with: "")
        let components = rel.split(separator: "/").map(String.init)
        var parentId: Int? = nil
        for name in components where !name.isEmpty {
            parentId = cp_dbFindOrCreateFolder(userId: userId, parentId: parentId, name: name, db: db)
        }

        // Insert set row
        let insertSQL = "INSERT OR IGNORE INTO flashcard_sets (user_id, folder_id, name, file_path) VALUES (?,?,?,?);"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK else { return }
        let setName = fileURL.deletingPathExtension().lastPathComponent
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        if let pid = parentId {
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(pid))
        } else {
            sqlite3_bind_null(stmt, 2)
        }
        sqlite3_bind_text(stmt, 3, (setName as NSString).utf8String, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 4, (fileURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
        _ = sqlite3_step(stmt)
        sqlite3_finalize(stmt)
    }

    static func cp_dbInsertFolder(at url: URL, underRoot root: URL, username: String) {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
        defer { if let db { sqlite3_close(db) } }

        guard let userId = cp_dbUserId(for: username, db: db) else { return }

        let rootPath = root.path.hasSuffix("/") ? root.path : root.path + "/"
        let rel = url.path.replacingOccurrences(of: rootPath, with: "")
        let components = rel.split(separator: "/").map(String.init)
        if components.isEmpty { return }

        var parentId: Int? = nil
        for name in components where !name.isEmpty {
            if let id = cp_dbFindOrCreateFolder(userId: userId, parentId: parentId, name: name, db: db) {
                parentId = id
            } else {
                return
            }
        }
    }

    static func cp_dbUserId(for username: String, db: OpaquePointer?) -> Int? {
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

    static func cp_dbFindOrCreateFolder(userId: Int, parentId: Int?, name: String, db: OpaquePointer?) -> Int? {
        let selectSQL: String = parentId == nil ?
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

        let insertSQL: String = parentId == nil ?
        "INSERT INTO folders (user_id, name, parent_id) VALUES (?,?,NULL);" :
        "INSERT INTO folders (user_id, name, parent_id) VALUES (?,?,?);"
        guard sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK else { return nil }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        sqlite3_bind_text(stmt, 2, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if let pid = parentId {
            sqlite3_bind_int64(stmt, 3, sqlite3_int64(pid))
        }
        guard sqlite3_step(stmt) == SQLITE_DONE else { sqlite3_finalize(stmt); return nil }
        sqlite3_finalize(stmt)
        return Int(sqlite3_last_insert_rowid(db))
    }
}
