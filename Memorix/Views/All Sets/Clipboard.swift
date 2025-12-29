// humanised

import SwiftUI
import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(
    -1,
    to: sqlite3_destructor_type.self
)

extension AllSetsActions
{
    fileprivate enum ClipboardItem
    {
        case folder(name: String)
        case set(name: String)
    }

    fileprivate static var _clipboard: ClipboardItem? = nil

    static func copy(_ node: Node)
    {
        guard let _username = UserSession.currentUsername else
        {
            return
        }
        
        let _itemType: String
        let _itemName: String
        switch node
        {
        case .folder(let _folder):
            _itemType = "folder"
            _itemName = _folder.name
        case .set(let _set):
            _itemType = "set"
            _itemName = _set.name
        }
        
        requireUnlockIfLocked(itemType: _itemType, itemName: _itemName, username: _username)
        {
        switch node
        {
        case .folder(let _f):
            _clipboard = .folder(name: _f.name)
        case .set(let _s):
            _clipboard = .set(name: _s.name)
            }
        }
    }

    static func hasClipboardItem() -> Bool
    {
        if _clipboard != nil
        {
            return true
        }
        return false
    }

    static func canPaste(into node: Node) -> Bool
    {
        if _clipboard != nil
        {
            return true
        }
        return false
    }

    static func paste(into node: Node)
    {
        guard let _root = resolveUserRoot(),
              let _username = UserSession.currentUsername else
        {
            return
        }
        guard let _item = _clipboard else
        {
            return
        }
        
        let _sourceItemType: String
        let _sourceItemName: String
        switch _item
        {
        case .folder(let _name):
            _sourceItemType = "folder"
            _sourceItemName = _name
        case .set(let _name):
            _sourceItemType = "set"
            _sourceItemName = _name
        }
        
        // require unlock before pasting (checking the source item, not the destination)
        requireUnlockIfLocked(itemType: _sourceItemType, itemName: _sourceItemName, username: _username)
        {
            performPaste(into: node, item: _item, root: _root, username: _username)
        }
    }
    
    // performs the actual paste operation after unlock verification
    private static func performPaste(into node: Node, item: ClipboardItem, root: URL, username: String)
    {

        let _destFolderUrl: URL?
        switch node
        {
        case .folder(let _f):
            _destFolderUrl = findFolderURL(named: _f.name, under: root)
        case .set(let _s):
            if let _setUrl = findSetFileURL(named: _s.name, under: root)
            {
                _destFolderUrl = _setUrl.deletingLastPathComponent()
            }
            else
            {
                _destFolderUrl = nil
            }
        }
        guard let _destination = _destFolderUrl else
        {
            return
        }

        do
        {
            switch item
            {
            case .folder(let _name):
                try cp_pasteFolder(
                    named: _name,
                    to: _destination,
                    underRoot: root,
                    username: username
                )
            case .set(let _name):
                try cp_pasteSet(
                    named: _name,
                    to: _destination,
                    underRoot: root,
                    username: username
                )
            }
        }
        catch
        {
        }

        notifyDataChanged()
    }
}

fileprivate extension AllSetsActions
{
    // copies a set file and inserts it into the database
    static func cp_pasteSet(
        named setName: String,
        to destinationFolder: URL,
        underRoot root: URL,
        username: String
    ) throws
    {
        let _fm = FileManager.default
        guard let _sourceUrl = findSetFileURL(named: setName, under: root) else
        {
            throw NSError(
                domain: "AllSetsActions",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Source set not found"]
            )
        }
        let _ext = _sourceUrl.pathExtension
        let _base = _sourceUrl.deletingPathExtension().lastPathComponent
        let _newBase = nextAvailableName(
            for: _base,
            in: destinationFolder,
            isDirectory: false,
            fileExtension: _ext
        )
        let _destUrl = destinationFolder
            .appendingPathComponent(_newBase)
            .appendingPathExtension(_ext)
        try _fm.copyItem(at: _sourceUrl, to: _destUrl)
        SetPersistence.dbInsertSetRecord(
            fileURL: _destUrl,
            setName: _destUrl.deletingPathExtension().lastPathComponent,
            username: username
        )
        SetPersistence.syncFlashcardsForSet(
            fileURL: _destUrl,
            username: username
        )
    }

    // copies a folder and its contents, then inserts into the database
    static func cp_pasteFolder(
        named folderName: String,
        to destinationFolder: URL,
        underRoot root: URL,
        username: String
    ) throws
    {
        let _fm = FileManager.default
        guard let _sourceUrl = findFolderURL(named: folderName, under: root) else
        {
            throw NSError(
                domain: "AllSetsActions",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Source folder not found"]
            )
        }
        let _newName = nextAvailableName(
            for: _sourceUrl.lastPathComponent,
            in: destinationFolder,
            isDirectory: true,
            fileExtension: nil
        )
        let _destUrl = destinationFolder.appendingPathComponent(
            _newName,
            isDirectory: true
        )
        try _fm.copyItem(at: _sourceUrl, to: _destUrl)
        cp_dbInsertFolder(
            at: _destUrl,
            underRoot: root,
            username: username
        )
        cp_dbInsertSetsRecursively(
            under: _destUrl,
            underRoot: root,
            username: username
        )
    }

    // recursively inserts sets and folders into the database
    static func cp_dbInsertSetsRecursively(
        under folder: URL,
        underRoot root: URL,
        username: String
    )
    {
        let _fm = FileManager.default
        guard let _enumerator = _fm.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else
        {
            return
        }
        for case let _url as URL in _enumerator
        {
            var _isDir = false
            do
            {
                if let _dirValue = try _url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory
                {
                    _isDir = _dirValue
                }
            }
            catch
            {
                // if directory check fails, assume it's not a directory
            }
            if _isDir
            {
                cp_dbInsertFolder(
                    at: _url,
                    underRoot: root,
                    username: username
                )
            }
            else
            {
                if _url.pathExtension.lowercased() == "json"
                {
                    SetPersistence.dbInsertSetRecord(
                        fileURL: _url,
                        setName: _url.deletingPathExtension().lastPathComponent,
                        username: username
                    )
                    SetPersistence.syncFlashcardsForSet(
                        fileURL: _url,
                        username: username
                    )
                }
            }
        }
    }
}

fileprivate extension AllSetsActions
{
    // inserts a set into the database and synchronises its flashcards
    static func cp_dbInsertSet(
        fileURL: URL,
        underRoot root: URL,
        username: String
    )
    {
        SetPersistence.dbInsertSetRecord(
            fileURL: fileURL,
            setName: fileURL.deletingPathExtension().lastPathComponent,
            username: username
        )
        SetPersistence.syncFlashcardsForSet(
            fileURL: fileURL,
            username: username
        )
    }

    // inserts a folder into the database, creating parent folders as needed
    static func cp_dbInsertFolder(
        at url: URL,
        underRoot root: URL,
        username: String
    )
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return
        }
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK else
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

        guard let _userId = SetPersistence.dbUserId(for: username, db: _db) else
        {
            return
        }

        let _rootPath: String
        if root.path.hasSuffix("/")
        {
            _rootPath = root.path
        }
        else
        {
            _rootPath = root.path + "/"
        }
        let _rel = url.path.replacingOccurrences(of: _rootPath, with: "")
        let _components = _rel.split(separator: "/").map(String.init)
        if _components.isEmpty
        {
            return
        }

        var _parentId: Int? = nil
        for _name in _components where !_name.isEmpty
        {
            if let _id = SetPersistence.dbFindOrCreateFolder(
                userId: _userId,
                parentId: _parentId,
                name: _name,
                db: _db
            )
            {
                _parentId = _id
            }
            else
            {
                return
            }
        }
    }
}
