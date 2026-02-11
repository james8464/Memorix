
import SwiftUI
import Foundation
import SQLite


extension AllSetsActions
{
    // processes duplicate
    static func duplicate(_ node: Node) //OBJECTIVE FS-2.6
    {
        guard let _root = resolveUserRoot() else
        {
            notImplemented("No current user session; cannot duplicate")
            return
        }

        let _fm = FileManager.default

        switch node
        {
        case .folder(let _folder):
            guard let _sourceUrl = findFolderURL(named: _folder.name, under: _root) else
            {
                return
            }
            if _sourceUrl.standardizedFileURL == _root.standardizedFileURL
            {
                rr_showInfo(title: "Not Allowed", message: "You can't duplicate your main user folder")
                return
            }
            let _parentUrl = _sourceUrl.deletingLastPathComponent()
            let _newName = nextAvailableName(for: _sourceUrl.lastPathComponent, in: _parentUrl, isDirectory: true, fileExtension: nil)
            let _destUrl = _parentUrl.appendingPathComponent(_newName, isDirectory: true)

            do
            {
                try _fm.copyItem(at: _sourceUrl, to: _destUrl)
                dbEnsureFolderRowForDuplicatedFolder(sourceURL: _sourceUrl, destURL: _destUrl)
                if let _username = UserSession.currentUsername
                {
                    let _fm = FileManager.default
                    if let _enumerator = _fm.enumerator(at: _destUrl, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles, .skipsPackageDescendants])
                    {
                        for case let _fileUrl as URL in _enumerator
                        {
                            if _fileUrl.pathExtension.lowercased() == "json"
                            {
                                let _setName = _fileUrl
                                    .deletingPathExtension()
                                    .lastPathComponent
                                SetPersistence.databaseInsertSetRecord(fileURL: _fileUrl, setName: _setName, username: _username)
                                SetPersistence.syncFlashcardsForSet(fileURL: _fileUrl, username: _username)
                            }
                        }
                    }
                }
                AllSetsActions.notifyDataChanged()
                Sound.duplicate()
            }
            catch
            {
            }

        case .set(let _set):
            guard let _sourceUrl = findSetFileURL(named: _set.name, under: _root) else
            {
                return
            }
            let _parentUrl = _sourceUrl.deletingLastPathComponent()
            let _baseName = _sourceUrl
                .deletingPathExtension()
                .lastPathComponent
            let _ext = _sourceUrl.pathExtension
            let _newBase = nextAvailableName(for: _baseName, in: _parentUrl, isDirectory: false, fileExtension: _ext)
            let _destUrl = _parentUrl
                .appendingPathComponent(_newBase)
                .appendingPathExtension(_ext)

            do
            {
                try _fm.copyItem(at: _sourceUrl, to: _destUrl)
                dbInsertDuplicatedSet(sourceURL: _sourceUrl, destURL: _destUrl)
                if let _username = UserSession.currentUsername
                {
                    SetPersistence.syncFlashcardsForSet(fileURL: _destUrl, username: _username)
                }
                AllSetsActions.notifyDataChanged()
            }
            catch
            {
            }
        }
    }
}

extension AllSetsActions
{
    // chooses a non-colliding name for a folder or file in a directory
    static func nextAvailableName(for base: String, in parent: URL, isDirectory: Bool, fileExtension: String?) -> String
    {
        let _copyToken = " copy"
        var _rootBase = base
        var _startIndex = 1

        if let _range = base.range(of: _copyToken, options: .backwards)
        {
            let _suffixSlice = base[_range.upperBound...]
            let _suffix = String(_suffixSlice)
            if _suffix.isEmpty
            {
                _rootBase = String(base[..<_range.lowerBound])
                _startIndex = 2
            }
            else if _suffix.allSatisfy({ $0.isNumber })
            {
                _rootBase = String(base[..<_range.lowerBound])
                let _parsedNumberOption = Int(_suffix)
                let _n: Int
                if let _parsedNumber = _parsedNumberOption
                {
                    _n = _parsedNumber
                }
                else
                {
                    _n = 1
                }
                _startIndex = _n + 1
            }
            else
            {
                _rootBase = base
                _startIndex = 1
            }
        }

        let _fm = FileManager.default
        var _n = _startIndex
        while true
        {
            let _candidateBase: String
            if _n == 1
            {
                _candidateBase = "\(_rootBase) copy"
            }
            else
            {
                _candidateBase = "\(_rootBase) copy\(_n)"
            }
            let _candidateUrl: URL
            if isDirectory
            {
                _candidateUrl = parent.appendingPathComponent(_candidateBase, isDirectory: true)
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


extension AllSetsActions
{
    // ensures a db folder row exists for the duplicated folder
    fileprivate static func dbEnsureFolderRowForDuplicatedFolder(sourceURL: URL, destURL: URL)
    {
        guard let _username = UserSession.currentUsername else
        {
            return
        }
        do
        {
            _ = try DatabaseManager.checkIfDatabaseExists()
        }
        catch
        {
            return
        }
        guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return
        }

        guard let _userId = SetPersistence.databaseUserId(for: _username, database: _database) else
        {
            return
        }
        let _root = DatabaseManager.userFolderURL(username: _username)
        let _destRel = destURL.path.replacingOccurrences(of: _root.path + "/", with: "")
        let _rawComponents = _destRel.split(separator: "/")
        var _destComponents: [String] = []
        _destComponents.reserveCapacity(_rawComponents.count)
        for _part in _rawComponents
        {
            _destComponents.append(String(_part))
        }
        var _parentId: Int? = nil
        for _name in _destComponents where !_name.isEmpty
        {
            if let _existingId = SetPersistence.databaseFindOrCreateFolder(userId: _userId, parentId: _parentId, name: _name, database: _database)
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
    fileprivate static func dbInsertDuplicatedSet(sourceURL: URL, destURL: URL)
    {
        guard let _username = UserSession.currentUsername else
        {
            return
        }
        SetPersistence.databaseInsertSetRecord(fileURL: destURL, setName: destURL.deletingPathExtension().lastPathComponent, username: _username)
    }
}
