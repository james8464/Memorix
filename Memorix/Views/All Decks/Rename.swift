//
//  Rename.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation
import SQLite3
import AppKit

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// renames a folder or set node
extension AllDecksActions
{
    static func rename(_ node: Node)
    {
        if !Thread.isMainThread
        {
            DispatchQueue.main.async
            {
                AllDecksActions.rename(node)
            }
            return
        }
        guard let root = rr_resolveUserRoot() else
        {
            notImplemented("No current user session; cannot rename")
            return
        }
        switch node
        {
        case .folder(let folder):
            guard let currentURL = rr_findFolderURL(named: folder.name, under: root) else
            {
                rr_showInfo(title: "Folder Not Found", message: "Could not locate the folder to rename")
                return
            }
            if currentURL.standardizedFileURL == root.standardizedFileURL
            {
                rr_showInfo(title: "Not Allowed", message: "You can't rename your main user folder")
                return
            }
            let parentURL = currentURL.deletingLastPathComponent()
            let newName = rr_promptForName(
                title: "Rename Folder",
                informativeText: "Enter a new name for the folder",
                defaultText: folder.name
            )
            guard let entered = newName else { return }
            let trimmed = entered.trimmingCharacters(in: .whitespacesAndNewlines)
            guard rr_isValidFolderName(trimmed) else
            {
                rr_showInfo(
                    title: "Invalid Name",
                    message: "Please enter a valid folder name Names cannot be empty, '.', '..', or contain '/' or ':'"
                )
                return
            }
            var isDir: ObjCBool = false
            let destURL = parentURL.appendingPathComponent(trimmed, isDirectory: true)
            if FileManager.default.fileExists(atPath: destURL.path, isDirectory: &isDir)
            {
                rr_showInfo(
                    title: "Name Taken",
                    message: "A folder named ‘\(trimmed)’ already exists in this location"
                )
                return
            }
            do
            {
                try FileManager.default.moveItem(at: currentURL, to: destURL)
            }
            catch
            {
                rr_showInfo(
                    title: "Rename Failed",
                    message: "Could not rename the folder \(error.localizedDescription)"
                )
                return
            }
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch {}
            var db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK
            {
                notifyDataChanged()
                return
            }
            defer
            {
                if let db = db
                {
                    sqlite3_close(db)
                }
            }
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            guard let username = UserSession.currentUsername, let userId = rr_dbUserId(for: username, db: db) else
            {
                notifyDataChanged()
                return
            }
            let oldComponents = rr_relativeComponents(of: currentURL, under: root)
            if let folderId = rr_dbFindFolderId(userId: userId, components: oldComponents, db: db)
            {
                rr_dbUpdateFolderName(folderId: folderId, newName: trimmed, db: db)
            }
            rr_dbUpdateSetPaths(oldPrefix: currentURL.path, newPrefix: destURL.path, db: db)
            notifyDataChanged()
        case .set(let set):
            guard let currentURL = rr_findSetFileURL(named: set.name, under: root) else
            {
                rr_showInfo(
                    title: "Set Not Found",
                    message: "Could not locate the flashcard set to rename"
                )
                return
            }
            let parentURL = currentURL.deletingLastPathComponent()
            let newName = rr_promptForName(
                title: "Rename Flashcard Set",
                informativeText: "Enter a new name for the set",
                defaultText: set.name
            )
            guard let entered = newName else { return }
            let trimmed = entered.trimmingCharacters(in: .whitespacesAndNewlines)
            guard rr_isValidSetName(trimmed) else
            {
                rr_showInfo(
                    title: "Invalid Name",
                    message: "Please enter a valid set name Names cannot be empty, '.', '..', or contain '/' or ':'"
                )
                return
            }
            var isDir: ObjCBool = false
            let destURL = parentURL.appendingPathComponent(trimmed).appendingPathExtension("json")
            if FileManager.default.fileExists(atPath: destURL.path, isDirectory: &isDir)
            {
                rr_showInfo(
                    title: "Name Taken",
                    message: "A flashcard set named ‘\(trimmed)’ already exists in this folder"
                )
                return
            }
            do
            {
                try FileManager.default.moveItem(at: currentURL, to: destURL)
            }
            catch
            {
                rr_showInfo(
                    title: "Rename Failed",
                    message: "Could not rename the set \(error.localizedDescription)"
                )
                return
            }
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch {}
            var db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK
            {
                notifyDataChanged()
                return
            }
            defer
            {
                if let db = db
                {
                    sqlite3_close(db)
                }
            }
            let updateSQL = "UPDATE flashcard_sets SET name=?, file_path=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path=?;"
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, updateSQL, -1, &stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_text(stmt, 1, (trimmed as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 2, (destURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 3, (currentURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
                _ = sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
            notifyDataChanged()
        }
    }
}


// resolves the root folder for the current user
extension AllDecksActions
{
    static func rr_resolveUserRoot() -> URL?
    {
        guard let username = UserSession.currentUsername else { return nil }
        return DatabaseManager.userFolderURL(username: username)
    }

    // finds a folder URL by name under a root
    static func rr_findFolderURL(named name: String, under root: URL) -> URL?
    {
        if root.lastPathComponent == name { return root }
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isDirectoryKey]
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return nil }
        for case let url as URL in enumerator
        {
            if let values = try? url.resourceValues(forKeys: keys), values.isDirectory == true, url.lastPathComponent == name
            {
                return url
            }
        }
        return nil
    }

    // finds a set file URL by name under a root
    static func rr_findSetFileURL(named name: String, under root: URL) -> URL?
    {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isRegularFileKey]
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return nil }
        for case let url as URL in enumerator
        {
            if let values = try? url.resourceValues(forKeys: keys), values.isRegularFile == true
            {
                if url.deletingPathExtension().lastPathComponent == name
                {
                    return url
                }
            }
        }
        return nil
    }

    // checks if a folder name is valid
    static func rr_isValidFolderName(_ name: String) -> Bool
    {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return false }
        if trimmed.contains("/") || trimmed.contains(":") { return false }
        if trimmed == "." || trimmed == ".." { return false }
        return true
    }

    // checks if a set name is valid
    static func rr_isValidSetName(_ name: String) -> Bool
    {
        return rr_isValidFolderName(name)
    }

    // shows an info alert to the user
    static func rr_showInfo(title: String, message: String)
    {
        #if os(macOS)
        Sound.error()
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        _ = alert.runModal()
        #else
        notImplemented("Alert: \(title) - \(message)")
        #endif
    }

    // prompts the user for a new name
    static func rr_promptForName(title: String, informativeText: String, defaultText: String) -> String?
    {
        #if os(macOS)
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = title
        alert.informativeText = informativeText
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")
        let textField = NSTextField(string: defaultText)
        textField.frame = NSRect(x: 0, y: 0, width: 260, height: 24)
        alert.accessoryView = textField
        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if response == .alertFirstButtonReturn
        {
            return textField.stringValue
        }
        else
        {
            return nil
        }
        #else
        notImplemented("Prompt not implemented on this platform")
        return nil
        #endif
    }

    // gets the user id from the database
    static func rr_dbUserId(for username: String, db: OpaquePointer?) -> Int?
    {
        let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if sqlite3_step(stmt) == SQLITE_ROW
        {
            return Int(sqlite3_column_int64(stmt, 0))
        }
        return nil
    }

    // gets relative path components of a url under a root
    static func rr_relativeComponents(of url: URL, under root: URL) -> [String]
    {
        return SetPersistence.relativeComponents(of: url, under: root)
    }

    // finds a folder id in the database
    static func rr_dbFindFolderId(userId: Int, components: [String], db: OpaquePointer?) -> Int?
    {
        var parent: Int32? = nil
        for name in components
        {
            if name.isEmpty { continue }
            let sql: String
            if parent == nil
            {
                sql = "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;"
            }
            else
            {
                sql = "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
            }
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            if let p = parent
            {
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(p))
                sqlite3_bind_text(stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            }
            else
            {
                sqlite3_bind_text(stmt, 2, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            }
            let step = sqlite3_step(stmt)
            if step == SQLITE_ROW
            {
                parent = sqlite3_column_int(stmt, 0)
            }
            else
            {
                sqlite3_finalize(stmt)
                return nil
            }
            sqlite3_finalize(stmt)
        }
        if let parent = parent
        {
            return Int(parent)
        }
        else
        {
            return nil
        }
    }

    // updates a folder name in the database
    static func rr_dbUpdateFolderName(folderId: Int, newName: String, db: OpaquePointer?)
    {
        let sql = "UPDATE folders SET name=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, (newName as NSString).utf8String, -1, SQLITE_TRANSIENT)
        sqlite3_bind_int64(stmt, 2, sqlite3_int64(folderId))
        _ = sqlite3_step(stmt)
    }

    // updates set file paths in the database after a folder rename
    static func rr_dbUpdateSetPaths(oldPrefix: String, newPrefix: String, db: OpaquePointer?)
    {
        let likePrefix: String
        if oldPrefix.hasSuffix("/")
        {
            likePrefix = oldPrefix + "%"
        }
        else
        {
            likePrefix = oldPrefix + "/%"
        }
        let sql = "UPDATE flashcard_sets SET file_path = REPLACE(file_path, ?, ?), updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path LIKE ?;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, (oldPrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 2, (newPrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 3, (likePrefix as NSString).utf8String, -1, SQLITE_TRANSIENT)
        _ = sqlite3_step(stmt)
    }
}

