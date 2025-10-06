//
//  Duplicate.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(
    -1,
    to: sqlite3_destructor_type.self
)

extension AllDecksActions
{
    // duplicates the provided node (folder or set)
    static func duplicate(_ node: Node)
    {
        guard let _root = resolveUserRoot() else
        {
            notImplemented("No current user session; cannot duplicate")
            return
        }

        let _fm = FileManager.default

        switch node
        {
        case .folder(let folder):
            guard let _sourceUrl = findFolderURL(
                named: folder.name,
                under: _root
            ) else
            {
                #if DEBUG
                print("[AllDecksActions] Folder not found for duplication: \(folder.name)")
                #endif
                return
            }
            if _sourceUrl.standardizedFileURL == _root.standardizedFileURL
            {
                rr_showInfo(
                    title: "Not Allowed",
                    message: "You can't duplicate your main user folder"
                )
                return
            }
            let _parentUrl = _sourceUrl.deletingLastPathComponent()
            let _newName = nextAvailableName(
                for: _sourceUrl.lastPathComponent,
                in: _parentUrl,
                isDirectory: true,
                fileExtension: nil
            )
            let _destUrl = _parentUrl.appendingPathComponent(
                _newName,
                isDirectory: true
            )

            do
            {
                try _fm.copyItem(at: _sourceUrl, to: _destUrl)
                #if DEBUG
                print("[AllDecksActions] Duplicated folder to: \(_destUrl.path)")
                #endif
                dbEnsureFolderRowForDuplicatedFolder(
                    sourceURL: _sourceUrl,
                    destURL: _destUrl
                )
                if let _username = UserSession.currentUsername
                {
                    let _fm = FileManager.default
                    if let _enumerator = _fm.enumerator(
                        at: _destUrl,
                        includingPropertiesForKeys: [.isRegularFileKey],
                        options: [.skipsHiddenFiles, .skipsPackageDescendants]
                    )
                    {
                        for case let _fileUrl as URL in _enumerator
                        {
                            if _fileUrl.pathExtension.lowercased() == "json"
                            {
                                let _setName = _fileUrl
                                    .deletingPathExtension()
                                    .lastPathComponent
                                SetPersistence.dbInsertSetRecord(
                                    fileURL: _fileUrl,
                                    setName: _setName,
                                    username: _username
                                )
                                SetPersistence.syncFlashcardsForSet(
                                    fileURL: _fileUrl,
                                    username: _username
                                )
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
            guard let _sourceUrl = findSetFileURL(
                named: set.name,
                under: _root
            ) else
            {
                #if DEBUG
                print("[AllDecksActions] Set file not found for duplication: \(set.name)")
                #endif
                return
            }
            let _parentUrl = _sourceUrl.deletingLastPathComponent()
            let _baseName = _sourceUrl
                .deletingPathExtension()
                .lastPathComponent
            let _ext = _sourceUrl.pathExtension
            let _newBase = nextAvailableName(
                for: _baseName,
                in: _parentUrl,
                isDirectory: false,
                fileExtension: _ext
            )
            let _destUrl = _parentUrl
                .appendingPathComponent(_newBase)
                .appendingPathExtension(_ext)

            do
            {
                try _fm.copyItem(at: _sourceUrl, to: _destUrl)
                #if DEBUG
                print("[AllDecksActions] Duplicated set to: \(_destUrl.path)")
                #endif
                dbInsertDuplicatedSet(
                    sourceURL: _sourceUrl,
                    destURL: _destUrl
                )
                if let _username = UserSession.currentUsername
                {
                    SetPersistence.syncFlashcardsForSet(
                        fileURL: _destUrl,
                        username: _username
                    )
                }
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
    // chooses a non-colliding name for a folder or file in a directory
    static func nextAvailableName(
        for base: String,
        in parent: URL,
        isDirectory: Bool,
        fileExtension: String?
    ) -> String
    {
        let _copyToken = " copy"
        let _rootBase: String
        let _startIndex: Int

        if let _range = base.range(of: _copyToken, options: .backwards)
        {
            let _suffix = base[_range.upperBound...]
            if _suffix.isEmpty
            {
                _rootBase = String(base[..<_range.lowerBound])
                _startIndex = 2
            }
            else if _suffix.allSatisfy({ $0.isNumber })
            {
                _rootBase = String(base[..<_range.lowerBound])
                let _n = Int(_suffix) ?? 1
                _startIndex = _n + 1
            }
            else
            {
                _rootBase = base
                _startIndex = 1
            }
        }
        else
        {
            _rootBase = base
            _startIndex = 1
        }

        let _fm = FileManager.default
        var _n = _startIndex
        while true
        {
            let _candidateBase = (_n == 1)
                ? "\(_rootBase) copy"
                : "\(_rootBase) copy\(_n)"
            let _candidateUrl: URL
            if isDirectory
            {
                _candidateUrl = parent.appendingPathComponent(
                    _candidateBase,
                    isDirectory: true
                )
            }
            else
            {
                if let _ext = fileExtension, !_ext.isEmpty
                {
                    _candidateUrl = parent
                        .appendingPathComponent(_candidateBase)
                        .appendingPathExtension(_ext)
                }
                else
                {
                    _candidateUrl = parent.appendingPathComponent(
                        _candidateBase
                    )
                }
            }
            if !_fm.fileExists(atPath: _candidateUrl.path)
            {
                return _candidateBase
            }
            _n += 1
        }
    }
}

extension AllDecksActions
{
    // ensures a db folder row exists for the duplicated folder
    fileprivate static func dbEnsureFolderRowForDuplicatedFolder(
        sourceURL: URL,
        destURL: URL
    )
    {
        guard let _username = UserSession.currentUsername else { return }
        var _db: OpaquePointer?
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
        {
            return
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }

        guard let _userId = SetPersistence.dbUserId(for: _username, db: _db) else
        {
            return
        }
        let _root = DatabaseManager.userFolderURL(username: _username)
        let _destRel = destURL.path.replacingOccurrences(
            of: _root.path + "/",
            with: ""
        )
        let _destComponents = _destRel.split(separator: "/").map(String.init)
        var _parentId: Int? = nil
        for _name in _destComponents where !_name.isEmpty
        {
            if let _existingId = SetPersistence.dbFindOrCreateFolder(
                userId: _userId,
                parentId: _parentId,
                name: _name,
                db: _db
            )
            {
                _parentId = _existingId
            }
            else
            {
                return
            }
        }
    }

    // inserts a flashcard_sets row for the duplicated set file
    fileprivate static func dbInsertDuplicatedSet(
        sourceURL: URL,
        destURL: URL
    )
    {
        guard let _username = UserSession.currentUsername else { return }
        SetPersistence.dbInsertSetRecord(
            fileURL: destURL,
            setName: destURL.deletingPathExtension().lastPathComponent,
            username: _username
        )
    }
}
