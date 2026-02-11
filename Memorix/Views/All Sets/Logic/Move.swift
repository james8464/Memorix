
import SwiftUI
import Foundation
import AppKit
import SQLite
import UniformTypeIdentifiers

enum DragDropSupport
{
    struct DragItem: Codable
    {
        let kind: String
        let name: String
    }

    // processes item provider
    static func itemProvider(for node: Node) -> NSItemProvider
    {
        let _drag: DragItem
        switch node
        {
        case .folder(let _f):
            _drag = DragItem(kind: "folder", name: _f.name)
        case .set(let _s):
            _drag = DragItem(kind: "set", name: _s.name)
        }
        let _json: String
        var _data: Data? = nil
        do
        {
            _data = try JSONEncoder().encode(_drag)
        }
        catch
        {
            // if encoding fails, just continue
        }
        if let _data = _data
        {
            if let _str = String(data: _data, encoding: .utf8)
            {
                _json = _str
            }
            else
            {
                _json = "{\"kind\":\"unknown\",\"name\":\"\"}"
            }
        }
        else
        {
            _json = "{\"kind\":\"unknown\",\"name\":\"\"}"
        }
        return NSItemProvider(object: NSString(string: _json))
    }

    static func handleDrop(providers: [NSItemProvider], destinationFolderName: String) -> Bool
    {
        guard let _provider = providers.first else
        {
            return false
        }
        if !_provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier)
        {
            return false
        }
        _provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil)
        { _item, _ in
            let _text: String?
            if let _data = _item as? Data
            {
                _text = String(data: _data, encoding: .utf8)
            }
            else if let _str = _item as? String
            {
                _text = _str
            }
            else if let _ns = _item as? NSString
            {
                _text = _ns as String
            }
            else
            {
                _text = nil
            }
            guard let _text else
            {
                return
            }
            guard let _data = _text.data(using: .utf8) else
            {
                return
            }
            var _drag: DragItem? = nil
            do
            {
                _drag = try JSONDecoder().decode(DragItem.self, from: _data)
            }
            catch
            {
                // if decoding fails, just return
            }
            guard let _drag = _drag
            else
            {
                return
            }
            let _draggedNode: Node
            if _drag.kind == "folder"
            {
                _draggedNode = .folder(Folder(name: _drag.name))
            }
            else
            {
                _draggedNode = .set(FlashcardSet(name: _drag.name))
            }
            AllSetsActions.move(_draggedNode, intoFolderNamed: destinationFolderName)
        }
        return true
    }
}

// moves a folder or set into the destination folder and updates filesystem and database
extension AllSetsActions
{
    // processes move
    static func move(_ dragged: Node, intoFolderNamed destFolderName: String) //OBJECTIVE FS-2.4
    {
        guard let _root = resolveUserRoot() else
        {
            return
        }
        let _fm = FileManager.default
        let _sourceUrl: URL?
        switch dragged
        {
        case .folder(let _folder):
            _sourceUrl = findFolderURL(named: _folder.name, under: _root)
        case .set(let _set):
            _sourceUrl = findSetFileURL(named: _set.name, under: _root)
        }
        guard let _srcUrl = _sourceUrl else
        {
            return
        }
        var _destUrl = findFolderURL(named: destFolderName, under: _root)
        if _destUrl == nil && destFolderName == _root.lastPathComponent
        {
            _destUrl = _root
        }
        guard let _destFolderUrl = _destUrl else
        {
            return
        }
        switch dragged
        {
        case .folder:
            if _srcUrl.standardizedFileURL == _root.standardizedFileURL
            {
                return
            }
            let _srcPath = _srcUrl.standardizedFileURL.path
            let _dstPath = _destFolderUrl.standardizedFileURL.path
            if _dstPath == _srcPath || _dstPath.hasPrefix(_srcPath + "/")
            {
                return
            }
            let _finalUrl = _destFolderUrl.appendingPathComponent(_srcUrl.lastPathComponent, isDirectory: true)
            var _isDir: ObjCBool = false
            if _fm.fileExists(atPath: _finalUrl.path, isDirectory: &_isDir)
            {
                // show error message and play sound for duplicate folder name
                Sound.error()
                let _message = "A folder named '\(_srcUrl.lastPathComponent)' already exists in the destination folder."
                _ = showAlert(_message, title: "Cannot Move Folder")
                return
            }
            do
            {
                try _fm.moveItem(at: _srcUrl, to: _finalUrl)
            }
            catch
            {
                return
            }
            guard let _username = UserSession.currentUsername else
            {
                notifyDataChanged()
                return
            }
            do
            {
                _ = try DatabaseManager.checkIfDatabaseExists()
            }
            catch
            {
                notifyDataChanged()
                return
            }
            guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
            {
                notifyDataChanged()
                return
            }
            _ = try? _database.run("PRAGMA foreign_keys = ON;")

            let _sqlUpdateFolderParent =
                """
                UPDATE folders
                SET parent_id=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
                WHERE id=?;
                """

            let _sqlUpdateFolderParentToRoot =
                """
                UPDATE folders
                SET parent_id=NULL, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
                WHERE id=?;
                """
            
            guard let _userId = md_dbUserId(for: _username, database: _database) else
            {
                notifyDataChanged()
                return
            }
            let _oldComponents = md_relativeComponents(of: _srcUrl, under: _root)
            guard let _movedFolderId = md_dbFindFolderId(userId: _userId, components: _oldComponents, database: _database) else
            {
                notifyDataChanged()
                return
            }
            let _parentComponents = md_relativeComponents(of: _destFolderUrl, under: _root)
            var _parentId: Int? = nil
            for _name in _parentComponents where !_name.isEmpty
            {
                _parentId = md_dbFindOrCreateFolder(userId: _userId, parentId: _parentId, name: _name, database: _database)
                if _parentId == nil
                {
                    break
                }
            }
            
            if let _pid = _parentId
            {
                _ = try? _database.run(_sqlUpdateFolderParent, _pid, _movedFolderId)
            }
            else
            {
                _ = try? _database.run(_sqlUpdateFolderParentToRoot, _movedFolderId)
            }
            
            md_dbUpdateSetPaths(oldPrefix: _srcUrl.path, newPrefix: _finalUrl.path, database: _database)
            Sound.move()
            notifyDataChanged()
        case .set:
            let _baseName = _srcUrl.deletingPathExtension().lastPathComponent
            let _ext = _srcUrl.pathExtension
            let _finalUrl = _destFolderUrl.appendingPathComponent(_baseName).appendingPathExtension(_ext)
            if _finalUrl.standardizedFileURL == _srcUrl.standardizedFileURL
            {
                return
            }
            var _isDir: ObjCBool = false
            if _fm.fileExists(atPath: _finalUrl.path, isDirectory: &_isDir)
            {
                // show error message and play sound for duplicate set name
                Sound.error()
                let _message = "A flashcard set named '\(_baseName)' already exists in the destination folder."
                _ = showAlert(_message, title: "Cannot Move Set")
                return
            }
            do
            {
                try _fm.moveItem(at: _srcUrl, to: _finalUrl)
            }
            catch
            {
                return
            }
            guard let _username = UserSession.currentUsername else
            {
                notifyDataChanged()
                return
            }
            do
            {
                _ = try DatabaseManager.checkIfDatabaseExists()
            }
            catch
            {
                notifyDataChanged()
                return
            }
            guard let _database = try? Connection(DatabaseManager.databaseURL.path) else
            {
                notifyDataChanged()
                return
            }
            
            guard let _userId = md_dbUserId(for: _username, database: _database) else
            {
                notifyDataChanged()
                return
            }
            let _parentComponents = md_relativeComponents(of: _destFolderUrl, under: _root)
            var _parentId: Int? = nil
            for _name in _parentComponents where !_name.isEmpty
            {
                _parentId = md_dbFindOrCreateFolder(userId: _userId, parentId: _parentId, name: _name, database: _database)
                if _parentId == nil
                {
                    break
                }
            }
            
            if let _pid = _parentId
            {
                let _sqlUpdateSetWithFolder =
                    """
                    UPDATE flashcard_sets
                    SET folder_id=?, file_path=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
                    WHERE file_path=?;
                    """

                _ = try? _database.run(_sqlUpdateSetWithFolder, _pid, _finalUrl.path, _srcUrl.path)
            }
            else
            {
                let _sqlUpdateSetToRootFolder =
                    """
                    UPDATE flashcard_sets
                    SET folder_id=NULL, file_path=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
                    WHERE file_path=?;
                    """

                _ = try? _database.run(_sqlUpdateSetToRootFolder, _finalUrl.path, _srcUrl.path)
            }
            
            // update search_nodes parent relationship
            let _setName = _srcUrl.deletingPathExtension().lastPathComponent
            let _newParentId: Int64?
            if let _parentId = _parentId
            {
                _newParentId = Int64(_parentId)
            }
            else
            {
                _newParentId = nil
            }
            si_updateSetNodeParent(userId: _userId, setName: _setName, newParentId: _newParentId, database: _database)
            
            Sound.move()
            notifyDataChanged()
        }
    }
}


// mARK: - Private DB Helpers

// gets the user id from the database
fileprivate extension AllSetsActions
{
    typealias DBRow = [SQLite.Binding?]
    // processes md db user id
    static func md_dbUserId(for username: String, database _database: Connection?) -> Int?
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

    // gets relative path components of a url under a root
    static func md_relativeComponents(of url: URL, under root: URL) -> [String]
    {
        let _uComps = url.standardizedFileURL.pathComponents
        let _rComps = root.standardizedFileURL.pathComponents
        if _uComps.count >= _rComps.count &&
            _uComps.prefix(_rComps.count).elementsEqual(_rComps)
        {
            return Array(_uComps.dropFirst(_rComps.count))
        }
        return []
    }

    // finds a folder id in the database
    static func md_dbFindFolderId(userId: Int, components: [String], database _database: Connection?) -> Int?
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
        for _name in components where !_name.isEmpty
        {
            let _sql: String
            if _parent == nil
            {
                _sql = _sqlRootFolder
            }
            else
            {
                _sql = _sqlChildFolder
            }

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

    // finds or creates a folder row in the database
	    static func md_dbFindOrCreateFolder(userId: Int, parentId: Int?, name: String, database _database: Connection?) -> Int?
	    {
	        guard let _database = _database else { return nil }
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

	        let _selectRootSql =
	            """
	            SELECT id
	            FROM folders
	            WHERE user_id=? AND parent_id IS NULL AND name=?
	            LIMIT 1;
	            """

	        let _selectChildSql =
	            """
	            SELECT id
	            FROM folders
	            WHERE user_id=? AND parent_id=? AND name=?
	            LIMIT 1;
	            """

	        let _selectSql: String
	        if parentId == nil
	        {
	            _selectSql = _selectRootSql
	        }
	        else
	        {
	            _selectSql = _selectChildSql
	        }

	        var _foundId: Int? = nil
	        if parentId == nil
	        {
            if let _row = (try? _database.prepare(_selectSql, [Int64(userId), name]))?.makeIterator().next()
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
            if let _row = (try? _database.prepare(_selectSql, [Int64(userId), Int64(parentId!), name]))?.makeIterator().next()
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

	        let _insertRootSql =
	            """
	            INSERT INTO folders (id, user_id, name, parent_id)
	            VALUES (?,?,?,NULL);
	            """

	        let _insertChildSql =
	            """
	            INSERT INTO folders (id, user_id, name, parent_id)
	            VALUES (?,?,?,?);
	            """

	        let _insertSql: String
	        if parentId == nil
	        {
	            _insertSql = _insertRootSql
	        }
	        else
	        {
	            _insertSql = _insertChildSql
	        }

	        if parentId == nil
	        {
	            _ = try? _database.run(_insertSql, _nextFolderId, Int64(userId), name)
	        }
        else
        {
            _ = try? _database.run(_insertSql, _nextFolderId, Int64(userId), name, Int64(parentId!))
        }

        return Int(_nextFolderId)
    }

    // updates set file paths in the database after a folder move
    static func md_dbUpdateSetPaths(oldPrefix: String, newPrefix: String, database _database: Connection?)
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
}
