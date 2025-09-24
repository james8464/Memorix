import SwiftUI
import Foundation
import SQLite3
import AppKit

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension AllDecksActions {
    static func newFlashcardSet(in node: Node) {
        if Thread.isMainThread == false {
            DispatchQueue.main.async {
                AllDecksActions.newFlashcardSet(in: node)
            }
            return
        }

        switch node {
        case .folder(let folder):
            break
        default:
            notImplemented("newFlashcardSet can only be used on folders")
            return
        }

        guard let username = UserSession.currentUsername else {
            #if DEBUG
            print("[AllDecksActions] No current user session; cannot create flashcard set")
            #endif
            return
        }

        let root = DatabaseManager.userFolderURL(username: username)
        var parentURL: URL? = nil
        switch node {
        case .folder(let folder):
            parentURL = AllDecksActions.nsf_findFolderURL(named: folder.name, under: root)
        default:
            parentURL = nil
        }
        if parentURL == nil {
            #if DEBUG
            var folderName: String = ""
            switch node {
            case .folder(let folder):
                folderName = folder.name
            default:
                folderName = ""
            }
            print("[AllDecksActions] Parent folder not found for new set: \(folderName)")
            #endif
            return
        }

        #if os(macOS)
        let alert = NSAlert()
        alert.alertStyle = NSAlert.Style.informational
        alert.messageText = "New Flashcard Set"
        alert.informativeText = "Enter a name for the new set."
        alert.addButton(withTitle: "Create")
        alert.addButton(withTitle: "Cancel")

        let textField = NSTextField(string: "New Set")
        textField.frame = NSRect(x: 0, y: 0, width: 260, height: 24)
        alert.accessoryView = textField

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if response != NSApplication.ModalResponse.alertFirstButtonReturn {
            return
        }

        let enteredName = textField.stringValue.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)

        if AllDecksActions.nsf_isValidSetName(enteredName) == false {
            AllDecksActions.nsf_showInfo(title: "Invalid Name", message: "Please enter a valid name. Names cannot be empty, '.', '..', or contain '/' or ':'.")
            return
        }

        let destURL = parentURL!.appendingPathComponent(enteredName).appendingPathExtension("json")
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: destURL.path, isDirectory: &isDir) {
            AllDecksActions.nsf_showInfo(title: "Name Taken", message: "A flashcard set named ‘\(enteredName)’ already exists in this folder.")
            return
        }

        let payload: [String: Any] = [
            "name": enteredName,
            "cards": []
        ]

        do {
            let data = try JSONSerialization.data(withJSONObject: payload, options: [JSONSerialization.WritingOptions.prettyPrinted])
            try data.write(to: destURL, options: [Data.WritingOptions.atomic])
            #if DEBUG
            print("[AllDecksActions] Created flashcard set file at: \(destURL.path)")
            #endif
        } catch {
            #if DEBUG
            print("[AllDecksActions] Failed to write new set JSON: \(error.localizedDescription)")
            #endif
            return
        }

        do {
            _ = try DatabaseManager.ensureDatabaseExists()
        } catch {
            #if DEBUG
            print("[AllDecksActions] DB ensure failed: \(error.localizedDescription)")
            #endif
            AllDecksActions.notifyDataChanged()
            return
        }

        var db: OpaquePointer? = nil
        let dbOpenResult = sqlite3_open(DatabaseManager.databaseURL.path, &db)
        if dbOpenResult != SQLITE_OK {
            #if DEBUG
            if db != nil {
                print("[AllDecksActions] DB open error: \(String(cString: sqlite3_errmsg(db)))")
            }
            #endif
            AllDecksActions.notifyDataChanged()
            return
        }
        defer {
            if db != nil {
                sqlite3_close(db)
            }
        }

        let userId = AllDecksActions.nsf_dbUserId(for: username, db: db)
        if userId == nil {
            #if DEBUG
            print("[AllDecksActions] Could not resolve user id for username: \(username)")
            #endif
            AllDecksActions.notifyDataChanged()
            return
        }

        let components = AllDecksActions.nsf_relativeComponents(of: parentURL!, under: root)
        var parentId: Int? = nil
        for name in components {
            if name.isEmpty == false {
                let id = AllDecksActions.nsf_dbFindOrCreateFolder(userId: userId!, parentId: parentId, name: name, db: db)
                if id == nil {
                    #if DEBUG
                    print("[AllDecksActions] Failed to create/find folder row for component: \(name)")
                    #endif
                    AllDecksActions.notifyDataChanged()
                    return
                }
                parentId = id
            }
        }

        let setName = enteredName
        let filePath = destURL.path
        let insertSQL = "INSERT OR IGNORE INTO flashcard_sets (user_id, folder_id, name, file_path) VALUES (?,?,?,?);"
        var stmt: OpaquePointer? = nil
        let prepareResult = sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil)
        if prepareResult == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId!))
            if parentId != nil {
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(parentId!))
            } else {
                sqlite3_bind_null(stmt, 2)
            }
            sqlite3_bind_text(stmt, 3, (setName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, (filePath as NSString).utf8String, -1, SQLITE_TRANSIENT)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        } else {
            #if DEBUG
            print("[AllDecksActions] Failed to prepare INSERT for flashcard_sets: \(String(cString: sqlite3_errmsg(db)))")
            #endif
        }

        AllDecksActions.notifyDataChanged()
        #else
        notImplemented("newFlashcardSet prompt UI not implemented on this platform")
        #endif
    }
}

fileprivate extension AllDecksActions {
    static func nsf_findFolderURL(named name: String, under root: URL) -> URL? {
        if root.lastPathComponent == name {
            return root
        }
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [URLResourceKey.isDirectoryKey]
        let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: Array(keys), options: [FileManager.DirectoryEnumerationOptions.skipsHiddenFiles, FileManager.DirectoryEnumerationOptions.skipsPackageDescendants])
        if enumerator == nil {
            return nil
        }
        for item in enumerator! {
            if let url = item as? URL {
                let values = try? url.resourceValues(forKeys: keys)
                if values != nil && values!.isDirectory == true && url.lastPathComponent == name {
                    return url
                }
            }
        }
        return nil
    }

    static func nsf_nextAvailableFile(inParent parent: URL, base: String, ext: String) -> (url: URL, base: String) {
        let fm = FileManager.default
        var candidateBase = base
        var candidateURL = parent.appendingPathComponent(candidateBase).appendingPathExtension(ext)
        var counter = 2
        while fm.fileExists(atPath: candidateURL.path) {
            candidateBase = base + " " + String(counter)
            candidateURL = parent.appendingPathComponent(candidateBase).appendingPathExtension(ext)
            counter = counter + 1
        }
        return (candidateURL, candidateBase)
    }

    static func nsf_dbUserId(for username: String, db: OpaquePointer?) -> Int? {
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
            return Int(sqlite3_column_int64(stmt, 0))
        }
        return nil
    }

    static func nsf_dbFindOrCreateFolder(userId: Int, parentId: Int?, name: String, db: OpaquePointer?) -> Int? {
        var selectSQL: String = ""
        if parentId == nil {
            selectSQL = "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;"
        } else {
            selectSQL = "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
        }
        var stmt: OpaquePointer? = nil
        let prepareResult = sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil)
        if prepareResult != SQLITE_OK {
            return nil
        }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        if parentId != nil {
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(parentId!))
            sqlite3_bind_text(stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        } else {
            sqlite3_bind_text(stmt, 2, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        }
        var foundId: Int? = nil
        let stepResult = sqlite3_step(stmt)
        if stepResult == SQLITE_ROW {
            foundId = Int(sqlite3_column_int64(stmt, 0))
        }
        sqlite3_finalize(stmt)
        if foundId != nil {
            return foundId
        }

        var insertSQL: String = ""
        if parentId == nil {
            insertSQL = "INSERT INTO folders (user_id, name, parent_id) VALUES (?,?,NULL);"
        } else {
            insertSQL = "INSERT INTO folders (user_id, name, parent_id) VALUES (?,?,?);"
        }
        let insertPrepareResult = sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil)
        if insertPrepareResult != SQLITE_OK {
            return nil
        }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
        sqlite3_bind_text(stmt, 2, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if parentId != nil {
            sqlite3_bind_int64(stmt, 3, sqlite3_int64(parentId!))
        }
        let insertStepResult = sqlite3_step(stmt)
        if insertStepResult != SQLITE_DONE {
            sqlite3_finalize(stmt)
            return nil
        }
        sqlite3_finalize(stmt)
        return Int(sqlite3_last_insert_rowid(db))
    }

    static func nsf_isValidSetName(_ name: String) -> Bool {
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
    static func nsf_showInfo(title: String, message: String) -> NSApplication.ModalResponse {
        #if os(macOS)
        let alert = NSAlert()
        alert.alertStyle = NSAlert.Style.informational
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal()
        #else
        notImplemented("Info alert not implemented on this platform: \(title) - \(message)")
        return NSApplication.ModalResponse.abort
        #endif
    }

    static func nsf_relativeComponents(of url: URL, under root: URL) -> [String] {
        let uComps = url.standardizedFileURL.pathComponents
        let rComps = root.standardizedFileURL.pathComponents
        if uComps.count >= rComps.count {
            let prefix = uComps.prefix(rComps.count)
            var isEqual = true
            for (a, b) in zip(prefix, rComps) {
                if a != b {
                    isEqual = false
                    break
                }
            }
            if isEqual {
                return Array(uComps.dropFirst(rComps.count))
            }
        }
        return []
    }
}
