// humanised

import SwiftUI
import Foundation
import AppKit
import SQLite3
import UniformTypeIdentifiers

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(
    -1,
    to: sqlite3_destructor_type.self
)

enum DragDropSupport
{
    struct DragItem: Codable
    {
        let kind: String
        let name: String
    }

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

    @discardableResult
    static func handleDrop(
        providers: [NSItemProvider],
        destinationFolderName: String
    ) -> Bool
    {
        guard let _provider = providers.first else
        {
            return false
        }
        if !_provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier)
        {
            return false
        }
        _provider.loadItem(
            forTypeIdentifier: UTType.plainText.identifier,
            options: nil
        )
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
            AllSetsActions.move(
                _draggedNode,
                intoFolderNamed: destinationFolderName
            )
        }
        return true
    }
}

// moves a folder or set into the destination folder and updates filesystem and database
extension AllSetsActions
{
    static func move(_ dragged: Node, intoFolderNamed destFolderName: String)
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
            let _finalUrl = _destFolderUrl.appendingPathComponent(
                _srcUrl.lastPathComponent,
                isDirectory: true
            )
            var _isDir: ObjCBool = false
            if _fm.fileExists(atPath: _finalUrl.path, isDirectory: &_isDir)
            {
                // show error message and play sound for duplicate folder name
                Sound.error()
                showAlert(
                    "A folder named '\(_srcUrl.lastPathComponent)' already exists in the destination folder.",
                    title: "Cannot Move Folder"
                )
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
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                notifyDataChanged()
                return
            }
            var _db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
            {
                notifyDataChanged()
                return
            }
            defer
            {
                if let _db
                {
                    sqlite3_close(_db)
                }
            }
            _ = sqlite3_exec(
                _db,
                "PRAGMA foreign_keys = ON;",
                nil,
                nil,
                nil
            )
            guard let _userId = md_dbUserId(for: _username, db: _db) else
            {
                notifyDataChanged()
                return
            }
            let _oldComponents = md_relativeComponents(of: _srcUrl, under: _root)
            guard let _movedFolderId = md_dbFindFolderId(
                userId: _userId,
                components: _oldComponents,
                db: _db
            ) else
            {
                notifyDataChanged()
                return
            }
            let _parentComponents = md_relativeComponents(
                of: _destFolderUrl,
                under: _root
            )
            var _parentId: Int? = nil
            for _name in _parentComponents where !_name.isEmpty
            {
                _parentId = md_dbFindOrCreateFolder(
                    userId: _userId,
                    parentId: _parentId,
                    name: _name,
                    db: _db
                )
                if _parentId == nil
                {
                    break
                }
            }
            let _updateSql = "UPDATE folders SET parent_id=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
            var _stmt: OpaquePointer?
            if sqlite3_prepare_v2(_db, _updateSql, -1, &_stmt, nil) == SQLITE_OK
            {
                if let _pid = _parentId
                {
                    sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_pid))
                }
                else
                {
                    sqlite3_bind_null(_stmt, 1)
                }
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(_movedFolderId))
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
            md_dbUpdateSetPaths(
                oldPrefix: _srcUrl.path,
                newPrefix: _finalUrl.path,
                db: _db
            )
            Sound.move()
            notifyDataChanged()
        case .set:
            let _baseName = _srcUrl.deletingPathExtension().lastPathComponent
            let _ext = _srcUrl.pathExtension
            let _finalUrl = _destFolderUrl
                .appendingPathComponent(_baseName)
                .appendingPathExtension(_ext)
            if _finalUrl.standardizedFileURL == _srcUrl.standardizedFileURL
            {
                return
            }
            var _isDir: ObjCBool = false
            if _fm.fileExists(atPath: _finalUrl.path, isDirectory: &_isDir)
            {
                // show error message and play sound for duplicate set name
                Sound.error()
                showAlert(
                    "A flashcard set named '\(_baseName)' already exists in the destination folder.",
                    title: "Cannot Move Set"
                )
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
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                notifyDataChanged()
                return
            }
            var _db: OpaquePointer?
            if sqlite3_open(DatabaseManager.databaseURL.path, &_db) != SQLITE_OK
            {
                notifyDataChanged()
                return
            }
            defer
            {
                if let _db
                {
                    sqlite3_close(_db)
                }
            }
            guard let _userId = md_dbUserId(for: _username, db: _db) else
            {
                notifyDataChanged()
                return
            }
            let _parentComponents = md_relativeComponents(
                of: _destFolderUrl,
                under: _root
            )
            var _parentId: Int? = nil
            for _name in _parentComponents where !_name.isEmpty
            {
                _parentId = md_dbFindOrCreateFolder(
                    userId: _userId,
                    parentId: _parentId,
                    name: _name,
                    db: _db
                )
                if _parentId == nil
                {
                    break
                }
            }
            let _updateSql = "UPDATE flashcard_sets SET folder_id=?, file_path=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path=?;"
            var _stmt: OpaquePointer?
            if sqlite3_prepare_v2(_db, _updateSql, -1, &_stmt, nil) == SQLITE_OK
            {
                if let _pid = _parentId
                {
                    sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_pid))
                }
                else
                {
                    sqlite3_bind_null(_stmt, 1)
                }
                sqlite3_bind_text(
                    _stmt,
                    2,
                    (_finalUrl.path as NSString).utf8String,
                    -1,
                    SQLITE_TRANSIENT
                )
                sqlite3_bind_text(
                    _stmt,
                    3,
                    (_srcUrl.path as NSString).utf8String,
                    -1,
                    SQLITE_TRANSIENT
                )
                _ = sqlite3_step(_stmt)
                sqlite3_finalize(_stmt)
            }
            
            // update search_nodes parent relationship
            guard let _username = UserSession.currentUsername,
                  let _userId = md_dbUserId(for: _username, db: _db) else
            {
                Sound.move()
                notifyDataChanged()
                return
            }
            let _setName = _srcUrl.deletingPathExtension().lastPathComponent
            let _newParentId: Int64? = _parentId != nil ? Int64(_parentId!) : nil
            si_updateSetNodeParent(userId: _userId, setName: _setName, newParentId: _newParentId, db: _db)
            
            Sound.move()
            notifyDataChanged()
        }
    }
}

// MARK: - Private DB Helpers

// gets the user id from the database
fileprivate extension AllSetsActions
{
    static func md_dbUserId(for username: String, db: OpaquePointer?) -> Int?
    {
        let _sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return nil
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }
        sqlite3_bind_text(
            _stmt,
            1,
            (username as NSString).utf8String,
            -1,
            SQLITE_TRANSIENT
        )
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            return Int(sqlite3_column_int64(_stmt, 0))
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
    static func md_dbFindFolderId(
        userId: Int,
        components: [String],
        db: OpaquePointer?
    ) -> Int?
    {
        var _parent: Int32? = nil
        for _name in components where !_name.isEmpty
        {
            let _sql = _parent == nil ?
            "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;" :
            "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
            var _stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
            {
                return nil
            }
            sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
            if let _p = _parent
            {
                sqlite3_bind_int64(_stmt, 2, sqlite3_int64(_p))
                sqlite3_bind_text(
                    _stmt,
                    3,
                    (_name as NSString).utf8String,
                    -1,
                    SQLITE_TRANSIENT
                )
            }
            else
            {
                sqlite3_bind_text(
                    _stmt,
                    2,
                    (_name as NSString).utf8String,
                    -1,
                    SQLITE_TRANSIENT
                )
            }
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _parent = sqlite3_column_int(_stmt, 0)
            }
            else
            {
                sqlite3_finalize(_stmt)
                return nil
            }
            sqlite3_finalize(_stmt)
        }
        return _parent == nil ? nil : Int(_parent!)
    }

    // finds or creates a folder row in the database
    static func md_dbFindOrCreateFolder(
        userId: Int,
        parentId: Int?,
        name: String,
        db: OpaquePointer?
    ) -> Int?
    {
        let _nextFolderId = DatabaseManager.nextAvailableId(
            db: db,
            table: "folders"
        ) ?? 1
        let _selectSql = parentId == nil ?
        "SELECT id FROM folders WHERE user_id=? AND parent_id IS NULL AND name=? LIMIT 1;" :
        "SELECT id FROM folders WHERE user_id=? AND parent_id=? AND name=? LIMIT 1;"
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _selectSql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return nil
        }
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
        if let _pid = parentId
        {
            sqlite3_bind_int64(_stmt, 2, sqlite3_int64(_pid))
            sqlite3_bind_text(
                _stmt,
                3,
                (name as NSString).utf8String,
                -1,
                SQLITE_TRANSIENT
            )
        }
        else
        {
            sqlite3_bind_text(
                _stmt,
                2,
                (name as NSString).utf8String,
                -1,
                SQLITE_TRANSIENT
            )
        }
        var _foundId: Int? = nil
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            _foundId = Int(sqlite3_column_int64(_stmt, 0))
        }
        sqlite3_finalize(_stmt)
        if let _id = _foundId
        {
            return _id
        }
        let _insertSql = parentId == nil ?
        "INSERT INTO folders (id, user_id, name, parent_id) VALUES (?,?,?,NULL);" :
        "INSERT INTO folders (id, user_id, name, parent_id) VALUES (?,?,?,?);"
        guard sqlite3_prepare_v2(db, _insertSql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return nil
        }
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_nextFolderId))
        sqlite3_bind_int64(_stmt, 2, sqlite3_int64(userId))
        sqlite3_bind_text(
            _stmt,
            3,
            (name as NSString).utf8String,
            -1,
            SQLITE_TRANSIENT
        )
        if let _pid = parentId
        {
            sqlite3_bind_int64(_stmt, 4, sqlite3_int64(_pid))
        }
        guard sqlite3_step(_stmt) == SQLITE_DONE else
        {
            sqlite3_finalize(_stmt)
            return nil
        }
        sqlite3_finalize(_stmt)
        return Int(_nextFolderId)
    }

    // updates set file paths in the database after a folder move
    static func md_dbUpdateSetPaths(
        oldPrefix: String,
        newPrefix: String,
        db: OpaquePointer?
    )
    {
        let _likePrefix = oldPrefix.hasSuffix("/") ? oldPrefix + "%" : oldPrefix + "/%"
        let _sql = "UPDATE flashcard_sets SET file_path = REPLACE(file_path, ?, ?), updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE file_path LIKE ?;"
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
        {
            return
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }
        sqlite3_bind_text(
            _stmt,
            1,
            (oldPrefix as NSString).utf8String,
            -1,
            SQLITE_TRANSIENT
        )
        sqlite3_bind_text(
            _stmt,
            2,
            (newPrefix as NSString).utf8String,
            -1,
            SQLITE_TRANSIENT
        )
        sqlite3_bind_text(
            _stmt,
            3,
            (_likePrefix as NSString).utf8String,
            -1,
            SQLITE_TRANSIENT
        )
        _ = sqlite3_step(_stmt)
    }
}

