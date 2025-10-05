//
//  Duplicate.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension AllDecksActions
{
    // duplicate the provided node (folder or set)
    static func duplicate(_ node: Node)
    {
        guard let root = resolveUserRoot() else
        {
            notImplemented("No current user session; cannot duplicate")
            return
        }

        let fm = FileManager.default

        switch node
        {
        case .folder(let folder):
            guard let sourceURL = findFolderURL(named: folder.name, under: root) else
            {
                #if DEBUG
                print("[AllDecksActions] Folder not found for duplication: \(folder.name)")
                #endif
                return
            }
            if sourceURL.standardizedFileURL == root.standardizedFileURL
            {
                rr_showInfo(title: "Not Allowed", message: "You can't duplicate your main user folder.")
                return
            }
            let parentURL = sourceURL.deletingLastPathComponent()
            let newName = nextAvailableName(for: sourceURL.lastPathComponent, in: parentURL, isDirectory: true, fileExtension: nil)
            let destURL = parentURL.appendingPathComponent(newName, isDirectory: true)

            do
            {
                try fm.copyItem(at: sourceURL, to: destURL)
                #if DEBUG
                print("[AllDecksActions] Duplicated folder to: \(destURL.path)")
                #endif
                dbEnsureFolderRowForDuplicatedFolder(sourceURL: sourceURL, destURL: destURL)
                if let username = UserSession.currentUsername {
                    // Enumerate copied JSON sets and register them in DB, then sync flashcards
                    let fm = FileManager.default
                    if let enumerator = fm.enumerator(at: destURL, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles, .skipsPackageDescendants]) {
                        for case let fileURL as URL in enumerator {
                            if fileURL.pathExtension.lowercased() == "json" {
                                let setName = fileURL.deletingPathExtension().lastPathComponent
                                SetPersistence.dbInsertSetRecord(fileURL: fileURL, setName: setName, username: username)
                                SetPersistence.syncFlashcardsForSet(fileURL: fileURL, username: username)
                            }
                        }
                    }
                }
                AllDecksActions.notifyDataChanged()
                Sound.duplicate()
            }
            catch
            {
                #if DEBUG
                print("[AllDecksActions] Failed to duplicate folder: \(error.localizedDescription)")
                #endif
            }

        case .set(let set):
            guard let sourceURL = findSetFileURL(named: set.name, under: root) else
            {
                #if DEBUG
                print("[AllDecksActions] Set file not found for duplication: \(set.name)")
                #endif
                return
            }
            let parentURL = sourceURL.deletingLastPathComponent()
            let baseName = sourceURL.deletingPathExtension().lastPathComponent
            let ext = sourceURL.pathExtension
            let newBase = nextAvailableName(for: baseName, in: parentURL, isDirectory: false, fileExtension: ext)
            let destURL = parentURL.appendingPathComponent(newBase).appendingPathExtension(ext)

            do
            {
                try fm.copyItem(at: sourceURL, to: destURL)
                #if DEBUG
                print("[AllDecksActions] Duplicated set to: \(destURL.path)")
                #endif
                dbInsertDuplicatedSet(sourceURL: sourceURL, destURL: destURL)
                if let username = UserSession.currentUsername { SetPersistence.syncFlashcardsForSet(fileURL: destURL, username: username) }
                AllDecksActions.notifyDataChanged()
            }
            catch
            {
                #if DEBUG
                print("[AllDecksActions] Failed to duplicate set: \(error.localizedDescription)")
                #endif
            }
        }
    }
}

extension AllDecksActions
{
    // choose a non-colliding name for a folder or file in a directory
    static func nextAvailableName(for base: String, in parent: URL, isDirectory: Bool, fileExtension: String?) -> String
    {
        let copyToken = " copy"
        let rootBase: String
        let startIndex: Int

        if let range = base.range(of: copyToken, options: .backwards)
        {
            let suffix = base[range.upperBound...]
            if suffix.isEmpty
            {
                rootBase = String(base[..<range.lowerBound])
                startIndex = 2
            }
            else if suffix.allSatisfy({ $0.isNumber })
            {
                rootBase = String(base[..<range.lowerBound])
                let n = Int(suffix) ?? 1
                startIndex = n + 1
            }
            else
            {
                rootBase = base
                startIndex = 1
            }
        }
        else
        {
            rootBase = base
            startIndex = 1
        }

        let fm = FileManager.default
        var n = startIndex
        while true
        {
            let candidateBase = (n == 1) ? "\(rootBase) copy" : "\(rootBase) copy\(n)"
            let candidateURL: URL
            if isDirectory
            {
                candidateURL = parent.appendingPathComponent(candidateBase, isDirectory: true)
            }
            else
            {
                if let ext = fileExtension, !ext.isEmpty
                {
                    candidateURL = parent.appendingPathComponent(candidateBase).appendingPathExtension(ext)
                }
                else
                {
                    candidateURL = parent.appendingPathComponent(candidateBase)
                }
            }
            if !fm.fileExists(atPath: candidateURL.path)
            {
                return candidateBase
            }
            n += 1
        }
    }
}

extension AllDecksActions
{
    // ensure a DB folder row exists for the duplicated folder
    fileprivate static func dbEnsureFolderRowForDuplicatedFolder(sourceURL: URL, destURL: URL)
    {
        guard let username = UserSession.currentUsername else { return }
        var db: OpaquePointer?
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        if sqlite3_open(DatabaseManager.databaseURL.path, &db) != SQLITE_OK { return }
        defer { if let db { sqlite3_close(db) } }

        guard let userId = SetPersistence.dbUserId(for: username, db: db) else { return }
        let root = DatabaseManager.userFolderURL(username: username)
        let destRel = destURL.path.replacingOccurrences(of: root.path + "/", with: "")
        let destComponents = destRel.split(separator: "/").map(String.init)
        var parentId: Int? = nil
        for name in destComponents where !name.isEmpty
        {
            if let existingId = SetPersistence.dbFindOrCreateFolder(userId: userId, parentId: parentId, name: name, db: db)
            {
                parentId = existingId
            }
            else
            {
                return
            }
        }
    }

    // insert a flashcard_sets row for the duplicated set file
    fileprivate static func dbInsertDuplicatedSet(sourceURL: URL, destURL: URL)
    {
        guard let username = UserSession.currentUsername else { return }
        SetPersistence.dbInsertSetRecord(fileURL: destURL, setName: destURL.deletingPathExtension().lastPathComponent, username: username)
    }
}

