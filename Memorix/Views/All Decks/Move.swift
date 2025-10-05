//
//  Move.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation
import AppKit
import SQLite3
import UniformTypeIdentifiers

// provides SQLITE_TRANSIENT for SQLite3 bindings
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// drag and drop support for moving folders and sets
enum DragDropSupport
{
    struct DragItem: Codable
    {
        let kind: String
        let name: String
    }

    static func itemProvider(for node: Node) -> NSItemProvider
    {
        let drag: DragItem
        switch node
        {
        case .folder(let f):
            drag = DragItem(kind: "folder", name: f.name)
        case .set(let s):
            drag = DragItem(kind: "set", name: s.name)
        }
        let json: String
        if let data = try? JSONEncoder().encode(drag), let str = String(data: data, encoding: .utf8)
        {
            json = str
        }
        else
        {
            json = "{\"kind\":\"unknown\",\"name\":\"\"}"
        }
        return NSItemProvider(object: NSString(string: json))
    }

    @discardableResult
    static func handleDrop(providers: [NSItemProvider], destinationFolderName: String) -> Bool
    {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) }) else { return false }
        provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil)
        { item, _ in
            let text: String?
            if let data = item as? Data
            {
                text = String(data: data, encoding: .utf8)
            }
            else if let str = item as? String
            {
                text = str
            }
            else if let ns = item as? NSString
            {
                text = ns as String
            }
            else
            {
                text = nil
            }
            guard let text, let data = text.data(using: .utf8), let drag = try? JSONDecoder().decode(DragItem.self, from: data) else { return }
            let draggedNode: Node
            if drag.kind == "folder"
            {
                draggedNode = .folder(Folder(name: drag.name))
            }
            else
            {
                draggedNode = .set(FlashcardSet(name: drag.name))
            }
            AllDecksActions.move(draggedNode, intoFolderNamed: destinationFolderName)
        }
        return true
    }
}

// moves a folder or set into the destination folder and updates filesystem and database
extension AllDecksActions
{
    static func move(_ dragged: Node, intoFolderNamed destFolderName: String)
    {
        guard let root = resolveUserRoot() else { return }
        let fm = FileManager.default
        let sourceURL: URL?
        switch dragged
        {
        case .folder(let folder):
            sourceURL = findFolderURL(named: folder.name, under: root)
        case .set(let set):
            sourceURL = findSetFileURL(named: set.name, under: root)
        }
        guard let srcURL = sourceURL else { return }
        var destURL = findFolderURL(named: destFolderName, under: root)
        if destURL == nil && destFolderName == root.lastPathComponent { destURL = root }
        guard let destFolderURL = destURL else { return }
        switch dragged
        {
        case .folder:
            if srcURL.standardizedFileURL == root.standardizedFileURL { return }
            let srcPath = srcURL.standardizedFileURL.path
            let dstPath = destFolderURL.standardizedFileURL.path
            if dstPath == srcPath || dstPath.hasPrefix(srcPath + "/") { return }
            let finalURL = destFolderURL.appendingPathComponent(srcURL.lastPathComponent, isDirectory: true)
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: finalURL.path, isDirectory: &isDir) { return }
            do { try fm.moveItem(at: srcURL, to: finalURL) } catch { return }
            guard let username = UserSession.currentUsername else { notifyDataChanged(); return }
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch { notifyDataChanged(); return }
            var db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK { notifyDataChanged(); return }
            defer { if let db { sqlite3_close(db) } }
            _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
            guard let userId = md_dbUserId(for: username, db: db) else { notifyDataChanged(); return }
            let oldComponents = md_relativeComponents(of: srcURL, under: root)
            guard let movedFolderId = md_dbFindFolderId(userId: userId, components: oldComponents, db: db) else { notifyDataChanged(); return }
            let parentComponents = md_relativeComponents(of: destFolderURL, under: root)
            var parentId: Int? = nil
            for name in parentComponents where !name.isEmpty
            {
                parentId = md_dbFindOrCreateFolder(userId: userId, parentId: parentId, name: name, db: db)
                if parentId == nil { break }
            }
            var updateSQL = "UPDATE folders SET parent_id=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, updateSQL, -1, &stmt, nil) == SQLITE_OK
            {
                if let pid = parentId
                {
                    sqlite3_bind_int64(stmt, 1, sqlite3_int64(pid))
                }
                else
                {
                    sqlite3_bind_null(stmt, 1)
                }
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(movedFolderId))
                _ = sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
            md_dbUpdateSetPaths(oldPrefix: srcURL.path, newPrefix: finalURL.path, db: db)
            Sound.move()
            notifyDataChanged()
        case .set:
            let baseName = srcURL.deletingPathExtension().lastPathComponent
            let ext = srcURL.pathExtension
            let finalURL = destFolderURL.appendingPathComponent(baseName).appendingPathExtension(ext)
            if finalURL.standardizedFileURL == srcURL.standardizedFileURL { return }
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: finalURL.path, isDirectory: &isDir) { return }
            do { try fm.moveItem(at: srcURL, to: finalURL) } catch { return }
            guard let username = UserSession.currentUsername else { notifyDataChanged(); return }
            do { _ = try DatabaseManager.ensureDatabaseExists() } catch { notifyDataChanged(); return }
            var db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK { notifyDataChanged(); return }
            defer { if let db { sqlite3_close(db) } }
            guard let userId = md_dbUserId(for: username, db: db) else { notifyDataChanged(); return }
            let parentComponents = md_relativeComponents(of: destFolderURL, under: root)
            var parentId: Int? = nil
            for name in parentComponents where !name.isEmpty
            {
                parentId = md_dbFindOrCreateFolder(userId: userId, parentId: parentId, name: name, db: db)
                if parentId == nil { break }
            }
            let updateSQL = "UPDATE flashcard_sets SET folder_id=?, file_path=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path=?;"
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, updateSQL, -1, &stmt, nil) == SQLITE_OK
            {
                if let pid = parentId
                {
                    sqlite3_bind_int64(stmt, 1, sqlite3_int64(pid))
                }
                else
                {
                    sqlite3_bind_null(stmt, 1)
                }
                sqlite3_bind_text(stmt, 2, (finalURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 3, (srcURL.path as NSString).utf8String, -1, SQLITE_TRANSIENT)
                _ = sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
            Sound.move()
            notifyDataChanged()
        }
    }
}

// MARK: - Private DB Helpers


// gets the user id from the database
fileprivate extension AllDecksActions
{
    static func md_dbUserId(for username: String, db: OpaquePointer?) -> Int?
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
    static func md_relativeComponents(of url: URL, under root: URL) -> [String]
    {
        let uComps = url.standardizedFileURL.pathComponents
        let rComps = root.standardizedFileURL.pathComponents
        if uComps.count >= rComps.count && uComps.prefix(rComps.count).elementsEqual(rComps)
        {
            return Array(uComps.dropFirst(rComps.count))
        }
        return []
    }

    // finds a folder id in the database
    static func md_dbFindFolderId(userId: Int, components: [String], db: OpaquePointer?) -> Int?
    {
        var parent: Int32? = nil
        for name in components where !name.isEmpty
        {
            let sql = parent == nil ?
            "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;" :
            "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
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
            if sqlite3_step(stmt) == SQLITE_ROW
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
        return parent == nil ? nil : Int(parent!)
    }

    // finds or creates a folder row in the database
    static func md_dbFindOrCreateFolder(userId: Int, parentId: Int?, name: String, db: OpaquePointer?) -> Int?
    {
        let nextFolderId = DatabaseManager.nextAvailableId(db: db, table: "folders") ?? 1
        let selectSQL = parentId == nil ?
        "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;" :
        "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK else { return nil }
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
        if let id = foundId { return id }
        let insertSQL = parentId == nil ?
        "INSERT INTO folders (id, user_id, name, parent_id) VALUES (?,?,?,NULL);" :
        "INSERT INTO folders (id, user_id, name, parent_id) VALUES (?,?,?,?);"
        guard sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK else { return nil }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(nextFolderId))
        sqlite3_bind_int64(stmt, 2, sqlite3_int64(userId))
        sqlite3_bind_text(stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if let pid = parentId
        {
            sqlite3_bind_int64(stmt, 4, sqlite3_int64(pid))
        }
        guard sqlite3_step(stmt) == SQLITE_DONE else { sqlite3_finalize(stmt); return nil }
        sqlite3_finalize(stmt)
        return Int(nextFolderId)
    }

    // updates set file paths in the database after a folder move
    static func md_dbUpdateSetPaths(oldPrefix: String, newPrefix: String, db: OpaquePointer?)
    {
        let likePrefix = oldPrefix.hasSuffix("/") ? oldPrefix + "%" : oldPrefix + "/%"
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
