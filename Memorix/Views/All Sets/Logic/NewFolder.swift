import SwiftUI
import Foundation
import SQLite
import AppKit


extension AllSetsActions
{
    // processes new folder
    static func newFolder(in node: Node)
    {
        let _presentPrompt: () -> Void =
        {
            let _alert = NSAlert()
            _alert.alertStyle = .informational
            _alert.messageText = "New Folder"
            _alert.informativeText = "Enter a name for the new folder"
            _alert.addButton(withTitle: "Create")
            _alert.addButton(withTitle: "Cancel")
            let _textField = NSTextField(string: "New Folder")
            _textField.frame = NSRect(x: 0, y: 0, width: 260, height: 24)
            _alert.accessoryView = _textField
            NSApp.activate(ignoringOtherApps: true)
            let _response = _alert.runModal()
            if _response == .alertFirstButtonReturn
            {
                let _name = _textField.stringValue
                createFolder(named: _name, in: node)
            }
        }
        if Thread.isMainThread
        {
            _presentPrompt()
        }
        else
        {
            DispatchQueue.main.async
            {
                _presentPrompt()
            }
        }
    }

    // creates folder
    static func createFolder(named enteredName: String, in node: Node) //OBJECTIVE FS-1.3, FS-1.4
    {
        if !Thread.isMainThread
        {
            DispatchQueue.main.async
            {
                AllSetsActions.createFolder(named: enteredName, in: node)
            }
            return
        }
        guard let _root = UserSession.getCurrentUserRoot() else
        {
            return
        }
        let _parentURL: URL
        switch node
        {
        case .folder(let folder):
            guard let _url = nf_findFolderURL(named: folder.name, under: _root) else
            {
                return
            }
            _parentURL = _url
        case .set(let set):
            guard let _setURL = nf_findSetFileURL(named: set.name, under: _root) else
            {
                return
            }
            _parentURL = _setURL.deletingLastPathComponent()
        }
        let _name = enteredName.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        if !nf_isValidFolderName(_name)
        {
            Sound.error()
            _ = nf_showInfo(title: "Invalid Name", message: "Please enter a valid folder name Names cannot be empty, '.', '..', or contain '/' or ':'")
            return
        }
        let _newURL = _parentURL.appendingPathComponent(_name, isDirectory: true)
        let _fm = FileManager.default
        var _isDir: ObjCBool = false
        if _fm.fileExists(atPath: _newURL.path, isDirectory: &_isDir)
        {
            Sound.error()
            _ = nf_showInfo(title: "Name Taken", message: "A folder named '\(_name)' already exists in this location")
            return
        }
        do
        {
            try _fm.createDirectory(at: _newURL, withIntermediateDirectories: true)
        }
        catch
        {
            return
        }
        guard let _username = UserSession.currentUsername else
        {
            return
        }
        nf_dbInsertFolder(at: _newURL, underRoot: _root, username: _username) //OBJECTIVE FS-1.7
        AllSetsActions.notifyDataChanged()
    }

    // finds a folder URL by name under a root
    private static func nf_findFolderURL(named name: String, under root: URL) -> URL?
    {
        if root.lastPathComponent == name
        {
            return root
        }
        let _fm = FileManager.default
        let _keys: Set<URLResourceKey> = [.isDirectoryKey]
        guard let _enumerator = _fm.enumerator(at: root, includingPropertiesForKeys: Array(_keys), options: [.skipsHiddenFiles, .skipsPackageDescendants]) else
        {
            return nil
        }
        for case let _url as URL in _enumerator
        {
            var _values: URLResourceValues? = nil
            do
            {
                _values = try _url.resourceValues(forKeys: _keys)
            }
            catch
            {
            }
            if let _values = _values
            {
                if _values.isDirectory == true && _url.lastPathComponent == name
                {
                    return _url
                }
            }
        }
        return nil
    }

    // finds a set file URL by name under a root
    private static func nf_findSetFileURL(named name: String, under root: URL) -> URL?
    {
        let _fm = FileManager.default
        let _keys: Set<URLResourceKey> = [.isRegularFileKey]
        guard let _enumerator = _fm.enumerator(at: root, includingPropertiesForKeys: Array(_keys), options: [.skipsHiddenFiles, .skipsPackageDescendants]) else
        {
            return nil
        }
        for case let _url as URL in _enumerator
        {
            var _values: URLResourceValues? = nil
            do
            {
                _values = try _url.resourceValues(forKeys: _keys)
            }
            catch
            {
            }
            if let _values = _values
            {
                if _values.isRegularFile == true
                {
                    if _url.deletingPathExtension().lastPathComponent == name
                    {
                        return _url
                    }
                }
            }
        }
        return nil
    }

    // checks if a folder name is valid
    private static func nf_isValidFolderName(_ name: String) -> Bool
    {
        let _trimmed = name.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        if _trimmed.isEmpty
        {
            return false
        }
        if _trimmed.contains("/")
        {
            return false
        }
        if _trimmed.contains(":")
        {
            return false
        }
        if _trimmed == "."
        {
            return false
        }
        if _trimmed == ".."
        {
            return false
        }
        return true
    }

    // shows an info alert to the user
    private static func nf_showInfo(title: String, message: String) -> NSApplication.ModalResponse
    {
        let _alert = NSAlert()
        _alert.alertStyle = .informational
        _alert.messageText = title
        _alert.informativeText = message
        _alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        return _alert.runModal()
    }

    // inserts a folder into the database
    private static func nf_dbInsertFolder(at url: URL, underRoot root: URL, username: String)
    {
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
        guard let _userId = nf_dbUserId(for: username, database: _database) else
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
        let _rawComponents = _rel.split(separator: "/")
        var _components: [String] = []
        _components.reserveCapacity(_rawComponents.count)
        for _part in _rawComponents
        {
            _components.append(String(_part))
        }
        if _components.isEmpty
        {
            return
        }
        var _parentId: Int? = nil
        for _name in _components
        {
            if _name.isEmpty
            {
                continue
            }
            guard let _id = nf_dbFindOrCreateFolder(userId: _userId, parentId: _parentId, name: _name, database: _database) else
            {
                return
            }
            _parentId = _id
        }
    }

    // gets the user id from the database
    private static func nf_dbUserId(for username: String, database _database: Connection?) -> Int?
    {
        guard let _database = _database else { return nil }
        let _sql =
            """
            SELECT id
            FROM users
            WHERE username=?
            LIMIT 1;
            """

        if let _row = (try? _database.prepare(_sql, username))?.makeIterator().next()
        {
            if let _id = _row[0] as? Int64
            {
                return Int(_id)
            }
            else if let _id = _row[0] as? Int
            {
                return _id
            }
        }
        return nil
    }

    // finds or creates a folder row in the database
    private static func nf_dbFindOrCreateFolder(userId: Int, parentId: Int?, name: String, database _database: Connection?) -> Int?
    {
        guard let _database = _database else { return nil }
        let _selectRootSQL =
            """
            SELECT id
            FROM folders
            WHERE user_id=? AND parent_id IS NULL AND name=?
            LIMIT 1;
            """

        let _selectChildSQL =
            """
            SELECT id
            FROM folders
            WHERE user_id=? AND parent_id=? AND name=?
            LIMIT 1;
            """

        let _selectSQL: String
        if parentId == nil
        {
            _selectSQL = _selectRootSQL
        }
        else
        {
            _selectSQL = _selectChildSQL
        }
        
        var _foundId: Int? = nil
        if parentId == nil
        {
            if let _row = (try? _database.prepare(_selectSQL, userId, name))?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    _foundId = Int(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _foundId = _id
                }
            }
        }
        else
        {
            if let _row = (try? _database.prepare(_selectSQL, userId, parentId!, name))?.makeIterator().next()
            {
                if let _id = _row[0] as? Int64
                {
                    _foundId = Int(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _foundId = _id
                }
            }
        }
        
        if let _id = _foundId
        {
            return _id
        }

        let _nextFolderIdOption = DatabaseManager.nextAvailableId(database: _database, table: "folders")
        let _nextFolderId: Int64
        if let _resolvedNextFolderId = _nextFolderIdOption
        {
            _nextFolderId = _resolvedNextFolderId
        }
        else
        {
            _nextFolderId = 1
        }

        let _insertRootSQL =
            """
            INSERT INTO folders (id, user_id, name, parent_id)
            VALUES (?,?,?,NULL);
            """

        let _insertChildSQL =
            """
            INSERT INTO folders (id, user_id, name, parent_id)
            VALUES (?,?,?,?);
            """

        let _insertSQL: String
        if parentId == nil
        {
            _insertSQL = _insertRootSQL
        }
        else
        {
            _insertSQL = _insertChildSQL
        }
        
        if parentId == nil
        {
            _ = try? _database.run(_insertSQL, _nextFolderId, Int64(userId), name)
        }
        else
        {
            _ = try? _database.run(_insertSQL, _nextFolderId, Int64(userId), name, Int64(parentId!))
        }
        
        return Int(_nextFolderId)
    }
}
