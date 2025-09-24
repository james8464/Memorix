import SwiftUI
import Foundation
import SQLite3
import AppKit

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension AllDecksActions {

    static func newFolder(in node: Node) {
        let presentPrompt: () -> Void = {
            #if os(macOS)
            let alert = NSAlert()
            alert.alertStyle = .informational
            alert.messageText = "New Folder"
            alert.informativeText = "Enter a name for the new folder."
            alert.addButton(withTitle: "Create")
            alert.addButton(withTitle: "Cancel")

            let textField = NSTextField(string: "New Folder")
            textField.frame = NSRect(x: 0, y: 0, width: 260, height: 24)
            alert.accessoryView = textField

            NSApp.activate(ignoringOtherApps: true)
            let response = alert.runModal()
            if response == .alertFirstButtonReturn {
                let name = textField.stringValue
                createFolder(named: name, in: node)
            }
            #else
            notImplemented("newFolder prompt UI not implemented on this platform")
            #endif
        }

        if Thread.isMainThread {
            presentPrompt()
        } else {
            DispatchQueue.main.async {
                presentPrompt()
            }
        }
    }

    static func createFolder(named enteredName: String, in node: Node) {
        if !Thread.isMainThread {
            DispatchQueue.main.async {
                AllDecksActions.createFolder(named: enteredName, in: node)
            }
            return
        }

        guard let username = UserSession.currentUsername else {
            #if DEBUG
            print("[AllDecksActions] No current user session; cannot create folder")
            #endif
            return
        }

        let root = DatabaseManager.userFolderURL(username: username)
        let parentURL: URL

        switch node {
        case .folder(let folder):
            guard let url = nf_findFolderURL(named: folder.name, under: root) else {
                #if DEBUG
                print("[AllDecksActions] Parent folder not found for new folder: \(folder.name)")
                #endif
                return
            }
            parentURL = url
        case .set(let set):
            guard let setURL = nf_findSetFileURL(named: set.name, under: root) else {
                #if DEBUG
                print("[AllDecksActions] Set URL not found to infer parent for new folder: \(set.name)")
                #endif
                return
            }
            parentURL = setURL.deletingLastPathComponent()
        }

        let name = enteredName.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        guard nf_isValidFolderName(name) else {
            #if DEBUG
            print("[AllDecksActions] Invalid folder name: \(enteredName)")
            #endif
            nf_showInfo(title: "Invalid Name", message: "Please enter a valid folder name. Names cannot be empty, '.', '..', or contain '/' or ':'.")
            return
        }

        let newURL = parentURL.appendingPathComponent(name, isDirectory: true)
        let fm = FileManager.default
        var isDir: ObjCBool = false
        if fm.fileExists(atPath: newURL.path, isDirectory: &isDir) {
            #if DEBUG
            print("[AllDecksActions] Name taken: A folder named ‘\(name)’ already exists at \(parentURL.path)")
            #endif
            nf_showInfo(title: "Name Taken", message: "A folder named ‘\(name)’ already exists in this location.")
            return
        }

        do {
            try fm.createDirectory(at: newURL, withIntermediateDirectories: true)
            #if DEBUG
            print("[AllDecksActions] Created folder at: \(newURL.path)")
            #endif
        } catch {
            #if DEBUG
            print("[AllDecksActions] Failed to create folder: \(error.localizedDescription)")
            #endif
            return
        }

        nf_dbInsertFolder(at: newURL, underRoot: root, username: username)
        AllDecksActions.notifyDataChanged()
    }

    private static func nf_findFolderURL(named name: String, under root: URL) -> URL? {
        if root.lastPathComponent == name {
            return root
        }
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isDirectoryKey]
        guard let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles, .skipsPackageDescendants]) else {
            return nil
        }
        for case let url as URL in enumerator {
            if let values = try? url.resourceValues(forKeys: keys) {
                if values.isDirectory == true && url.lastPathComponent == name {
                    return url
                }
            }
        }
        return nil
    }

    private static func nf_findSetFileURL(named name: String, under root: URL) -> URL? {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isRegularFileKey]
        guard let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles, .skipsPackageDescendants]) else {
            return nil
        }
        for case let url as URL in enumerator {
            if let values = try? url.resourceValues(forKeys: keys) {
                if values.isRegularFile == true {
                    if url.deletingPathExtension().lastPathComponent == name {
                        return url
                    }
                }
            }
        }
        return nil
    }

    private static func nf_isValidFolderName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        if trimmed.isEmpty {
            return false
        }
        if trimmed.contains("/") {
            return false
        }
        if trimmed.contains(":") {
            return false
        }
        if trimmed == "." {
            return false
        }
        if trimmed == ".." {
            return false
        }
        return true
    }

    @discardableResult
    private static func nf_showInfo(title: String, message: String) -> NSApplication.ModalResponse {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal()
    }

    private static func nf_dbInsertFolder(at url: URL, underRoot root: URL, username: String) {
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

        guard let userId = nf_dbUserId(for: username, db: db) else {
            #if DEBUG
            print("[AllDecksActions] Could not resolve user id for username: \(username)")
            #endif
            return
        }

        let rootPath: String
        if root.path.hasSuffix("/") {
            rootPath = root.path
        } else {
            rootPath = root.path + "/"
        }
        let rel = url.path.replacingOccurrences(of: rootPath, with: "")
        let components = rel.split(separator: "/").map { String($0) }
        if components.isEmpty {
            return
        }

        var parentId: Int? = nil
        for name in components {
            if name.isEmpty {
                continue
            }
            guard let id = nf_dbFindOrCreateFolder(userId: userId, parentId: parentId, name: name, db: db) else {
                #if DEBUG
                print("[AllDecksActions] Failed to create/find folder row for component: \(name)")
                #endif
                return
            }
            parentId = id
        }
    }

    private static func nf_dbUserId(for username: String, db: OpaquePointer?) -> Int? {
        let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var stmt: OpaquePointer?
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

    private static func nf_dbFindOrCreateFolder(userId: Int, parentId: Int?, name: String, db: OpaquePointer?) -> Int? {
        let selectSQL: String
        if parentId == nil {
            selectSQL = "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;"
        } else {
            selectSQL = "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
        }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK else {
            return nil
        }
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
        if let id = foundId {
            return id
        }

        let insertSQL: String
        if parentId == nil {
            insertSQL = "INSERT INTO folders (user_id, name, parent_id) VALUES (?,?,NULL);"
        } else {
            insertSQL = "INSERT INTO folders (user_id, name, parent_id) VALUES (?,?,?);"
        }
        guard sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK else {
            return nil
        }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        sqlite3_bind_text(stmt, 2, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if let pid = parentId {
            sqlite3_bind_int64(stmt, 3, sqlite3_int64(pid))
        }
        if sqlite3_step(stmt) != SQLITE_DONE {
            sqlite3_finalize(stmt)
            return nil
        }
        sqlite3_finalize(stmt)
        return Int(sqlite3_last_insert_rowid(db))
    }
}
