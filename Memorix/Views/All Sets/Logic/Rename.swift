
import SwiftUI
import Foundation
import SQLite
import AppKit

extension AllSetsActions
{
    // processes rename
    static func rename(_ node: Node) //OBJECTIVE FS-2.3
    {
        if !Thread.isMainThread
        {
            DispatchQueue.main.async
            {
                AllSetsActions.rename(node)
            }
            return
        }
        guard let _root = resolveUserRoot(), let _username = UserSession.currentUsername
        else
        {
            notImplemented("No current user session; cannot rename")
            return
        }
        
        let _itemType: String
        let _itemName: String
        switch node
        {
        case .folder(let folder):
            _itemType = "folder"
            _itemName = folder.name
        case .set(let set):
            _itemType = "set"
            _itemName = set.name
        }
        
        requireUnlockIfLocked(itemType: _itemType, itemName: _itemName, username: _username)
        {
            performRename(node: node, root: _root)
        }
    }
    
    // processes perform rename
    private static func performRename(node: Node, root: URL)
    {
        switch node
        {
        case .folder(let folder):
            guard let _currentUrl = findFolderURL(named: folder.name, under: root) else
            {
                showInfo(title: "Folder Not Found", message: "Could not locate the folder to rename")
                return
            }
            if _currentUrl.standardizedFileURL == root.standardizedFileURL
            {
                showInfo(title: "Not Allowed", message: "You can't rename your main user folder")
                return
            }
            let _parentUrl = _currentUrl.deletingLastPathComponent()
            let _promptMessage = "Enter a new name for the folder"
            let _newName = promptForName(title: "Rename Folder", informativeText: _promptMessage, defaultText: folder.name)
            guard let _entered = _newName else { return }
            let _trimmed = _entered.trimmingCharacters(in: .whitespacesAndNewlines)
            guard isValidFolderName(_trimmed) else
            {
                let _invalidMessage = "Please enter a valid folder name Names cannot be empty, '.', '..', or contain '/' or ':'"
                showInfo(title: "Invalid Name", message: _invalidMessage)
                return
            }
            let _destUrl = _parentUrl.appendingPathComponent(_trimmed, isDirectory: true)
            if FileOperations.fileExists(at: _destUrl)
            {
                let _takenMessage = "A folder named ‘\(_trimmed)’ already exists in this location"
                showInfo(title: "Name Taken", message: _takenMessage)
                return
            }
            do
            {
                try FileOperations.moveItem(from: _currentUrl, to: _destUrl)
            }
            catch
            {
                showInfo(title: "Rename Failed", message: "Could not rename the folder \(error.localizedDescription)")
                return
            }
            do
            {
                _ = try DatabaseManager.checkIfDatabaseExists()
            }
            catch
            {
            }
            guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
            {
                notifyDataChanged()
                return
            }
            _ = try? _database.run("PRAGMA foreign_keys = ON;")
            
            guard let _username = UserSession.currentUsername, let _userId = findUserId(for: _username, database: _database) else
            {
                notifyDataChanged()
                return
            }
            let _oldComponents = relativePathComponents(of: _currentUrl, under: root)
            if let _folderId = findFolderId(userId: _userId, components: _oldComponents, database: _database)
            {
                updateFolderName(folderId: _folderId, newName: _trimmed, database: _database)
            }
            updateSetPaths(oldPrefix: _currentUrl.path, newPrefix: _destUrl.path, database: _database)
            notifyDataChanged()
        case .set(let set):
            guard let _currentUrl = findSetFileURL(named: set.name, under: root) else
            {
                showInfo(title: "Set Not Found", message: "Could not locate the flashcard set to rename")
                return
            }
            let _parentUrl = _currentUrl.deletingLastPathComponent()
            let _promptMessage = "Enter a new name for the set"
            let _newName = promptForName(title: "Rename Flashcard Set", informativeText: _promptMessage, defaultText: set.name)
            guard let _entered = _newName else { return }
            let _trimmed = _entered.trimmingCharacters(in: .whitespacesAndNewlines)
            guard isValidSetName(_trimmed) else
            {
                let _invalidMessage = "Please enter a valid set name Names cannot be empty, '.', '..', or contain '/' or ':'"
                showInfo(title: "Invalid Name", message: _invalidMessage)
                return
            }
            let _destUrl = _parentUrl
                .appendingPathComponent(_trimmed)
                .appendingPathExtension("json")
            if FileOperations.fileExists(at: _destUrl)
            {
                showInfo(title: "Name Taken", message: "A flashcard set named ‘\(_trimmed)’ already exists in this folder")
                return
            }
            do
            {
                try FileOperations.moveItem(from: _currentUrl, to: _destUrl)
            }
            catch
            {
                showInfo(title: "Rename Failed", message: "Could not rename the set \(error.localizedDescription)")
                return
            }

            updateSetNameInJson(fileURL: _destUrl, newName: _trimmed)

            do
            {
                _ = try DatabaseManager.checkIfDatabaseExists()
            }
            catch
            {
            }
            guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
            {
                notifyDataChanged()
                return
            }
            
            let _sqlUpdateSet =
                """
                UPDATE flashcard_sets
                SET name=?, file_path=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
                WHERE file_path=?;
                """

            _ = try? _database.run(_sqlUpdateSet, _trimmed, _destUrl.path, _currentUrl.path)
            
            // update search_nodes
            guard let _username = UserSession.currentUsername else
            {
                notifyDataChanged()
                return
            }
            guard let _userId = SetPersistence.databaseUserId(for: _username, database: _database) else
            {
                notifyDataChanged()
                return
            }
            renameSetSearchNode(userId: _userId, oldName: set.name, newName: _trimmed, database: _database)
            
            notifyDataChanged()
        }
    }
}

extension AllSetsActions
{
    // checks if a folder name is valid
    static func isValidFolderName(_ name: String) -> Bool
    {
        let _trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if _trimmed.isEmpty {return false}
        if _trimmed.contains("/") || _trimmed.contains(":") {return false}
        if _trimmed == "." || _trimmed == ".." {return false}
        return true
    }

    // checks if a set name is valid
    static func isValidSetName(_ name: String) -> Bool
    {
        isValidFolderName(name)
    }

    // shows an info alert to the user
    static func showInfo(title: String, message: String)
    {
        Sound.error()
        let _alert = NSAlert()
        _alert.alertStyle = .informational
        _alert.messageText = title
        _alert.informativeText = message
        _alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        _ = _alert.runModal()
    }

    // prompts the user for a new name
    static func promptForName(title: String, informativeText: String, defaultText: String) -> String?
    {
        let _alert = NSAlert()
        _alert.alertStyle = .informational
        _alert.messageText = title
        _alert.informativeText = informativeText
        _alert.addButton(withTitle: "OK")
        _alert.addButton(withTitle: "Cancel")
        let _textField = NSTextField(string: defaultText)
        _textField.frame = NSRect(x: 0, y: 0, width: 260, height: 24)
        _alert.accessoryView = _textField
        NSApp.activate(ignoringOtherApps: true)
        let _response = _alert.runModal()
        if _response == .alertFirstButtonReturn {return _textField.stringValue}
        else
        {
            return nil
        }
    }

    // gets the user id from the database
    static func findUserId(for username: String, database _database: Connection?) -> Int?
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
            if let _id = _row[0] as? Int64 {return Int(_id)}
            else if let _id = _row[0] as? Int
            {
                return _id
            }
        }
        return nil
    }

    // gets relative path components of a url under a root
    static func relativePathComponents(of url: URL, under root: URL) -> [String]
    {
        SetPersistence.relativeComponents(of: url, under: root)
    }

    // finds a folder id in the database
    static func findFolderId(userId: Int, components: [String], database _database: Connection?) -> Int?
    {
        guard let _database = _database else { return nil }
        let _sqlRootFolder =
            """
            SELECT id
            FROM folders
            WHERE user_id=? AND parent_id IS NULL AND name=?
            LIMIT 1;
            """

        let _sqlChildFolder =
            """
            SELECT id
            FROM folders
            WHERE user_id=? AND parent_id=? AND name=?
            LIMIT 1;
            """

        var _parent: Int? = nil
        for _name in components
        {
            if _name.isEmpty {continue}
            let _sql: String
            if _parent == nil
            {
                _sql = _sqlRootFolder
            }
            else
            {
                _sql = _sqlChildFolder
            }

            typealias DBRow = [SQLite.Binding?]
            var _row: DBRow? = nil
            if _parent == nil
            {
                _row = (try? _database.prepare(_sql, [Int64(userId), _name]))?.makeIterator().next()
            }
            else
            {
                _row = (try? _database.prepare(_sql, [Int64(userId), Int64(_parent!), _name]))?.makeIterator().next()
            }

            if let _row = _row
            {
                if let _id = _row[0] as? Int64
                {
                    _parent = Int(_id)
                }
                else if let _id = _row[0] as? Int
                {
                    _parent = _id
                }
                else
                {
                    return nil
                }
            }
            else
            {
                return nil
            }
        }
        return _parent
    }

    // updates a folder name in the database
    static func updateFolderName(folderId: Int, newName: String, database _database: Connection?)
    {
        guard let _database = _database else { return }
        let _sqlUpdateFolder =
            """
            UPDATE folders
            SET name=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
            WHERE id=?;
            """

        _ = try? _database.run(_sqlUpdateFolder, newName, folderId)
    }

    // updates set file paths in the database after a folder rename
    static func updateSetPaths(oldPrefix: String, newPrefix: String, database _database: Connection?)
    {
        guard let _database = _database else { return }
        let _likePrefix: String
        if oldPrefix.hasSuffix("/")
        {
            _likePrefix = oldPrefix + "%"
        }
        else
        {
            _likePrefix = oldPrefix + "/%"
        }

        let _sqlUpdatePaths =
            """
            UPDATE flashcard_sets
            SET file_path = REPLACE(file_path, ?, ?), updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
            WHERE file_path LIKE ?;
            """

        _ = try? _database.run(_sqlUpdatePaths, oldPrefix, newPrefix, _likePrefix)
    }

    // updates the set name stored inside the json file
    static func updateSetNameInJson(fileURL: URL, newName: String)
    {
        guard let _fileData = try? Data(contentsOf: fileURL) else { return }
        guard let _parsedJsonObject = try? JSONSerialization.jsonObject(with: _fileData, options: []) else { return }
        guard var _setJsonDictionary = _parsedJsonObject as? [String: Any] else { return }

        _setJsonDictionary["name"] = newName

        guard let _updatedFileData = try? JSONSerialization.data(withJSONObject: _setJsonDictionary, options: [.prettyPrinted]) else { return }
        _ = try? _updatedFileData.write(to: fileURL, options: [.atomic])
    }
}
