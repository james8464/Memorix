// humanised

import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public final class SearchIndex
{
    private let username: String
    private var db: OpaquePointer?

    public init(username: String) throws
    {
        self.username = username
        _ = try DatabaseManager.ensureDatabaseExists()
        var _handle: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &_handle) != SQLITE_OK
        {
            let _message = String(cString: sqlite3_errmsg(_handle))
            throw NSError(
                domain: "SearchIndex",
                code: 1,
                userInfo:
                [
                    NSLocalizedDescriptionKey: "Failed to open DB: \(_message)"
                ]
            )
        }
        self.db = _handle
        _ = sqlite3_exec(self.db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
    }

    deinit
    {
        if let db
        {
            sqlite3_close(db)
        }
    }

    public func build() throws
    {
        if db == nil
        {
            throw NSError(
                domain: "SearchIndex",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Database not open"]
            )
        }
        let _db = db!
        let _uid = try userId(for: username, db: _db)
        let _root = DatabaseManager.userFolderURL(username: username)
        do
        {
            _ = try DatabaseManager.ensureUserFolderExists(username: username)
        }
        catch
        {
        }
        try exec("BEGIN IMMEDIATE;", db: _db)
        defer
        {
            do
            {
                _ = try exec("COMMIT;", db: _db)
            }
            catch
            {
            }
        }
        if let _rootId = try indexFolder(at: _root, userId: _uid, parentNodeId: nil)
        {
            try indexFolderContents(at: _root, userId: _uid, parentNodeId: _rootId)
        }
    }

    @discardableResult
    public func search(query: String) throws -> [(Int64, String, String, Double)]
    {
        if db == nil
        {
            return []
        }
        let _db = db!
        let _uid = try userId(for: username, db: _db)
        let _tokens = tokenize(query)
        if _tokens.isEmpty
        {
            return []
        }
        let _depths = try computeDepths(userId: _uid)
        var _likeTokens: [String] = []
        for _token in _tokens
        {
            _likeTokens.append("%" + _token + "%")
        }
        var _orClauseParts: [String] = []
        for _ in 0..<_likeTokens.count
        {
            _orClauseParts.append("(LOWER(n.name) LIKE ? OR LOWER(IFNULL(n.keywords,'')) LIKE ?)")
        }
        var _orClauses = ""
        for _i in 0..<_orClauseParts.count
        {
            if _i > 0
            {
                _orClauses += " OR "
            }
            _orClauses += _orClauseParts[_i]
        }
        let _sql =
        "SELECT n.id, n.type, n.name, LOWER(n.name), LOWER(IFNULL(n.keywords,'')) " +
        "FROM search_nodes n WHERE n.user_id=? AND LOWER(n.name) != 'usersettings' AND (" + _orClauses + ");"
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) != SQLITE_OK
        {
            let _message = String(cString: sqlite3_errmsg(_db))
            throw NSError(
                domain: "SearchIndex",
                code: 20,
                userInfo:
                [
                    NSLocalizedDescriptionKey: "Failed to prepare search query: \(_message)"
                ]
            )
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }
        var _bindIndex: Int32 = 1
        sqlite3_bind_int64(_stmt, _bindIndex, sqlite3_int64(_uid))
        _bindIndex += 1
        for _t in _likeTokens
        {
            let _lower = _t.lowercased()
            sqlite3_bind_text(
                _stmt,
                _bindIndex,
                (_lower as NSString).utf8String,
                -1,
                SQLITE_TRANSIENT
            )
            _bindIndex += 1
            sqlite3_bind_text(
                _stmt,
                _bindIndex,
                (_lower as NSString).utf8String,
                -1,
                SQLITE_TRANSIENT
            )
            _bindIndex += 1
        }
        let _wExactName = 100.0
        let _wPartialName = 50.0
        let _wKeyword = 20.0
        let _depthPenalty = 5.0
        var _results: [(Int64, String, String, Double)] = []
        while sqlite3_step(_stmt) == SQLITE_ROW
        {
            let _nid = sqlite3_column_int64(_stmt, 0)
            
            var _ntype = ""
            let _ntypePtr = sqlite3_column_text(_stmt, 1)
            if let _ntypePtr = _ntypePtr
            {
                _ntype = String(cString: _ntypePtr)
            }
            
            var _nname = ""
            let _nnamePtr = sqlite3_column_text(_stmt, 2)
            if let _nnamePtr = _nnamePtr
            {
                _nname = String(cString: _nnamePtr)
            }
            
            var _lname = ""
            let _lnamePtr = sqlite3_column_text(_stmt, 3)
            if let _lnamePtr = _lnamePtr
            {
                _lname = String(cString: _lnamePtr)
            }
            
            var _lkeys = ""
            let _lkeysPtr = sqlite3_column_text(_stmt, 4)
            if let _lkeysPtr = _lkeysPtr
            {
                _lkeys = String(cString: _lkeysPtr)
            }
            
            var _score = 0.0
            for _tok in _tokens
            {
                if _lname == _tok
                {
                    _score += _wExactName
                }
                else if _lname.contains(_tok)
                {
                    _score += _wPartialName
                }
                if !_lkeys.isEmpty && _lkeys.contains(_tok)
                {
                    _score += _wKeyword
                }
            }
            let _d = _depths[_nid] ?? 0
            let _penalty = Double(_d) * _depthPenalty
            _score -= _penalty
            _results.append((_nid, _ntype, _nname, _score))
        }
        
        // Also search achievements
        var _achievementOrClauseParts: [String] = []
        for _ in 0..<_likeTokens.count
        {
            _achievementOrClauseParts.append("(LOWER(a.title) LIKE ? OR LOWER(a.description) LIKE ?)")
        }
        var _achievementOrClauses = ""
        for _i in 0..<_achievementOrClauseParts.count
        {
            if _i > 0
            {
                _achievementOrClauses += " OR "
            }
            _achievementOrClauses += _achievementOrClauseParts[_i]
        }
        let _achievementSQL =
        "SELECT a.id, a.title, LOWER(a.title), LOWER(a.description) " +
        "FROM achievements a WHERE a.is_hidden=0 AND (" + _achievementOrClauses + ");"
        var _achievementStmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _achievementSQL, -1, &_achievementStmt, nil) == SQLITE_OK
        {
            defer
            {
                sqlite3_finalize(_achievementStmt)
            }
            var _bindIndex: Int32 = 1
            for _t in _likeTokens
            {
                let _lower = _t.lowercased()
                sqlite3_bind_text(
                    _achievementStmt,
                    _bindIndex,
                    (_lower as NSString).utf8String,
                    -1,
                    SQLITE_TRANSIENT
                )
                _bindIndex += 1
                sqlite3_bind_text(
                    _achievementStmt,
                    _bindIndex,
                    (_lower as NSString).utf8String,
                    -1,
                    SQLITE_TRANSIENT
                )
                _bindIndex += 1
            }
            while sqlite3_step(_achievementStmt) == SQLITE_ROW
            {
                let _aid = sqlite3_column_int64(_achievementStmt, 0)
                
                var _atitle = ""
                let _atitlePtr = sqlite3_column_text(_achievementStmt, 1)
                if let _atitlePtr = _atitlePtr
                {
                    _atitle = String(cString: _atitlePtr)
                }
                
                var _ltitle = ""
                let _ltitlePtr = sqlite3_column_text(_achievementStmt, 2)
                if let _ltitlePtr = _ltitlePtr
                {
                    _ltitle = String(cString: _ltitlePtr)
                }
                
                var _ldesc = ""
                let _ldescPtr = sqlite3_column_text(_achievementStmt, 3)
                if let _ldescPtr = _ldescPtr
                {
                    _ldesc = String(cString: _ldescPtr)
                }
                
                var _score = 0.0
                for _tok in _tokens
                {
                    if _ltitle == _tok
                    {
                        _score += _wExactName
                    }
                    else if _ltitle.contains(_tok)
                    {
                        _score += _wPartialName
                    }
                    if !_ldesc.isEmpty && _ldesc.contains(_tok)
                    {
                        _score += _wKeyword
                    }
                }
                // Use achievement id with offset to avoid conflicts (add 1 billion)
                let _achievementId = Int64(1_000_000_000) + _aid
                _results.append((_achievementId, "achievement", _atitle, _score))
            }
        }
        // sort by score (highest first), then by name
        // skip sorting if we have 0 or 1 results (already sorted)
        if _results.count > 1
        {
            for _i in 0..<(_results.count - 1)
            {
                for _j in (_i + 1)..<_results.count
                {
                    let _scoreI = _results[_i].3
                    let _scoreJ = _results[_j].3
                    var _shouldSwap = false
                    if _scoreI < _scoreJ
                    {
                        _shouldSwap = true
                    }
                    else if _scoreI == _scoreJ
                    {
                        let _nameI = _results[_i].2
                        let _nameJ = _results[_j].2
                        let _comparison = _nameI.localizedCaseInsensitiveCompare(_nameJ)
                        if _comparison == .orderedDescending
                        {
                            _shouldSwap = true
                        }
                    }
                    if _shouldSwap
                    {
                        let _temp = _results[_i]
                        _results[_i] = _results[_j]
                        _results[_j] = _temp
                    }
                }
            }
        }
        return _results
    }

    // gets the path from root to a node
    public func pathForNode(id: Int64) throws -> [(type: String, name: String)]
    {
        if db == nil
        {
            return []
        }
        let _db = db!
        var _pathReversed: [(String, String)] = []
        var _current: Int64? = id
        while let _nid = _current
        {
            var _nodeStmt: OpaquePointer?
            let _nodeSQL = "SELECT type, name FROM search_nodes WHERE id=? LIMIT 1;"
            if sqlite3_prepare_v2(_db, _nodeSQL, -1, &_nodeStmt, nil) != SQLITE_OK
            {
                let _message = String(cString: sqlite3_errmsg(_db))
                throw NSError(
                    domain: "SearchIndex",
                    code: 30,
                    userInfo:
                    [
                        NSLocalizedDescriptionKey: "Failed to prepare node fetch: \(_message)"
                    ]
                )
            }
            sqlite3_bind_int64(_nodeStmt, 1, _nid)
            var _t: String = ""
            var _n: String = ""
            if sqlite3_step(_nodeStmt) == SQLITE_ROW
            {
                let _tPtr = sqlite3_column_text(_nodeStmt, 0)
                if let _tPtr = _tPtr
                {
                    _t = String(cString: _tPtr)
                }
                let _nPtr = sqlite3_column_text(_nodeStmt, 1)
                if let _nPtr = _nPtr
                {
                    _n = String(cString: _nPtr)
                }
            }
            else
            {
                sqlite3_finalize(_nodeStmt)
                break
            }
            sqlite3_finalize(_nodeStmt)
            _pathReversed.append((_t, _n))
            var _parentStmt: OpaquePointer?
            let _parentSQL = "SELECT parent_id FROM search_edges WHERE child_id=? LIMIT 1;"
            if sqlite3_prepare_v2(_db, _parentSQL, -1, &_parentStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_parentStmt, 1, _nid)
                if sqlite3_step(_parentStmt) == SQLITE_ROW
                {
                    _current = sqlite3_column_int64(_parentStmt, 0)
                }
                else
                {
                    _current = nil
                }
                sqlite3_finalize(_parentStmt)
            }
            else
            {
                _current = nil
            }
        }
        // reverse it so it goes root -> node
        var _path: [(String, String)] = []
        for _i in (0..<_pathReversed.count).reversed()
        {
            _path.append(_pathReversed[_i])
        }
        return _path
    }

    // works out how deep each node is from the root folders
    private func computeDepths(userId: Int32) throws -> [Int64: Int]
    {
        if db == nil
        {
            return [:]
        }
        let _db = db!
        let _rootsSQL =
        """
        SELECT n.id
        FROM search_nodes n
        WHERE n.user_id=? AND n.type='folder' AND NOT EXISTS (
            SELECT 1 FROM search_edges e WHERE e.child_id = n.id
        );
        """
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _rootsSQL, -1, &_stmt, nil) != SQLITE_OK
        {
            let _message = String(cString: sqlite3_errmsg(_db))
            throw NSError(
                domain: "SearchIndex",
                code: 21,
                userInfo:
                [
                    NSLocalizedDescriptionKey: "Failed to prepare roots for depth: \(_message)"
                ]
            )
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }
        sqlite3_bind_int(_stmt, 1, userId)
        var _queue: [Int64] = []
        var _depth: [Int64: Int] = [:]
        while sqlite3_step(_stmt) == SQLITE_ROW
        {
            let _rid = sqlite3_column_int64(_stmt, 0)
            _queue.append(_rid)
            _depth[_rid] = 0
        }
        while !_queue.isEmpty
        {
            let _current = _queue[0]
            _queue.remove(at: 0)
            let _currentDepth = _depth[_current] ?? 0
            let _childrenSQL = "SELECT child_id FROM search_edges WHERE parent_id=?;"
            var _cstmt: OpaquePointer?
            if sqlite3_prepare_v2(_db, _childrenSQL, -1, &_cstmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_cstmt, 1, _current)
                while sqlite3_step(_cstmt) == SQLITE_ROW
                {
                    let _cid = sqlite3_column_int64(_cstmt, 0)
                    if _depth[_cid] == nil
                    {
                        let _newDepth = _currentDepth + 1
                        _depth[_cid] = _newDepth
                        _queue.append(_cid)
                    }
                }
                sqlite3_finalize(_cstmt)
            }
        }
        return _depth
    }

    private func indexFolder(
        at url: URL,
        userId: Int32,
        parentNodeId: Int64?
    ) throws -> Int64?
    {
        let _name = url.lastPathComponent
        // skip userSettings folder
        if _name.lowercased() == "usersettings"
        {
            return nil
        }
        return try findOrCreateNodeInParent(
            userId: userId,
            type: "folder",
            name: _name,
            keywords: nil,
            parentId: parentNodeId
        )
    }

    private func indexFolderContents(
        at folderURL: URL,
        userId: Int32,
        parentNodeId: Int64
    ) throws
    {
        let _fm = FileManager.default
        let _keys: [URLResourceKey] =
        [
            .isDirectoryKey,
            .isRegularFileKey
        ]
        var _items: [URL]? = nil
        do
        {
            _items = try _fm.contentsOfDirectory(
                at: folderURL,
                includingPropertiesForKeys: _keys,
                options: [.skipsHiddenFiles]
            )
        }
        catch
        {
        }
        if let _items = _items
        {
            for _item in _items
            {
                // skip userSettings stuff
                let _itemName = _item.lastPathComponent
                if _itemName.lowercased() == "usersettings" || _itemName.lowercased() == "usersettings.json"
                {
                    continue
                }
                
                var _resourceValues: URLResourceValues? = nil
                do
                {
                    _resourceValues = try _item.resourceValues(forKeys: Set(_keys))
                }
                catch
                {
                }
                let _isDirectory = _resourceValues?.isDirectory ?? false
                if _isDirectory == true
                {
                    if let _folderId = try indexFolder(
                        at: _item,
                        userId: userId,
                        parentNodeId: parentNodeId
                    )
                    {
                        try indexFolderContents(
                            at: _item,
                            userId: userId,
                            parentNodeId: _folderId
                        )
                    }
                }
                else if _item.pathExtension.lowercased() == "json"
                {
                    let _setName = _item.deletingPathExtension().lastPathComponent
                    let _keywords = extractKeywords(fromSetAt: _item, setName: _setName)
                    _ = try findOrCreateNodeInParent(
                        userId: userId,
                        type: "set",
                        name: _setName,
                        keywords: _keywords,
                        parentId: parentNodeId
                    )
                }
            }
        }
    }

    // finds a node if it exists, otherwise creates it
    private func findOrCreateNodeInParent(
        userId: Int32,
        type: String,
        name: String,
        keywords: String?,
        parentId: Int64?
    ) throws -> Int64
    {
        if db == nil
        {
            throw NSError(
                domain: "SearchIndex",
                code: 4,
                userInfo: [NSLocalizedDescriptionKey: "Database not open"]
            )
        }
        let _db = db!
        if let _parentId = parentId
        {
            let _selectSQL =
            """
            SELECT n.id
            FROM search_nodes n
            JOIN search_edges e ON e.child_id = n.id
            WHERE n.user_id=? AND n.type=? AND n.name=? AND e.parent_id=?
            LIMIT 1;
            """
            var _stmt: OpaquePointer?
            if sqlite3_prepare_v2(_db, _selectSQL, -1, &_stmt, nil) != SQLITE_OK
            {
                let _message = String(cString: sqlite3_errmsg(_db))
                throw NSError(
                    domain: "SearchIndex",
                    code: 5,
                    userInfo:
                    [
                        NSLocalizedDescriptionKey: "Failed to prepare node lookup: \(_message)"
                    ]
                )
            }
            sqlite3_bind_int(_stmt, 1, userId)
            sqlite3_bind_text(_stmt, 2, (type as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(_stmt, 4, _parentId)
            var _found: Int64? = nil
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _found = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
            if let _id = _found
            {
                if let _kw = keywords
                {
                    try updateKeywordsIfNeeded(nodeId: _id, keywords: _kw)
                }
                return _id
            }
        }
        else
        {
            let _selectRoot =
            """
            SELECT n.id
            FROM search_nodes n
            LEFT JOIN search_edges e ON e.child_id = n.id
            WHERE n.user_id=? AND n.type=? AND n.name=? AND e.child_id IS NULL
            LIMIT 1;
            """
            var _stmt: OpaquePointer?
            if sqlite3_prepare_v2(_db, _selectRoot, -1, &_stmt, nil) != SQLITE_OK
            {
                let _message = String(cString: sqlite3_errmsg(_db))
                throw NSError(
                    domain: "SearchIndex",
                    code: 6,
                    userInfo:
                    [
                        NSLocalizedDescriptionKey: "Failed to prepare root node lookup: \(_message)"
                    ]
                )
            }
            sqlite3_bind_int(_stmt, 1, userId)
            sqlite3_bind_text(_stmt, 2, (type as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            var _found: Int64? = nil
            if sqlite3_step(_stmt) == SQLITE_ROW
            {
                _found = sqlite3_column_int64(_stmt, 0)
            }
            sqlite3_finalize(_stmt)
            if let _id = _found
            {
                if let _kw = keywords
                {
                    try updateKeywordsIfNeeded(nodeId: _id, keywords: _kw)
                }
                return _id
            }
        }
        // node doesn't exist, create it
        var _nextNodeId: Int64 = 1
        if let _id = DatabaseManager.nextAvailableId(db: _db, table: "search_nodes")
        {
            _nextNodeId = _id
        }
        let _insertNode =
        "INSERT INTO search_nodes (id, user_id, type, name, keywords) VALUES (?,?,?,?,?);"
        var _insertStmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _insertNode, -1, &_insertStmt, nil) != SQLITE_OK
        {
            let _message = String(cString: sqlite3_errmsg(_db))
            throw NSError(
                domain: "SearchIndex",
                code: 7,
                userInfo:
                [
                    NSLocalizedDescriptionKey: "Failed to prepare node insert: \(_message)"
                ]
            )
        }
        sqlite3_bind_int64(_insertStmt, 1, _nextNodeId)
        sqlite3_bind_int(_insertStmt, 2, userId)
        sqlite3_bind_text(_insertStmt, 3, (type as NSString).utf8String, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(_insertStmt, 4, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if let _kw = keywords
        {
            sqlite3_bind_text(_insertStmt, 5, (_kw as NSString).utf8String, -1, SQLITE_TRANSIENT)
        }
        else
        {
            sqlite3_bind_null(_insertStmt, 5)
        }
        if sqlite3_step(_insertStmt) != SQLITE_DONE
        {
            let _message = String(cString: sqlite3_errmsg(_db))
            sqlite3_finalize(_insertStmt)
            throw NSError(
                domain: "SearchIndex",
                code: 8,
                userInfo:
                [
                    NSLocalizedDescriptionKey: "Failed to insert node: \(_message)"
                ]
            )
        }
        sqlite3_finalize(_insertStmt)
        let _nodeId = _nextNodeId
        if let _parentId = parentId
        {
            let _insertEdge =
            "INSERT OR IGNORE INTO search_edges (parent_id, child_id) VALUES (?,?);"
            var _edgeStmt: OpaquePointer?
            if sqlite3_prepare_v2(_db, _insertEdge, -1, &_edgeStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_edgeStmt, 1, _parentId)
                sqlite3_bind_int64(_edgeStmt, 2, _nodeId)
                _ = sqlite3_step(_edgeStmt)
                sqlite3_finalize(_edgeStmt)
            }
        }
        return _nodeId
    }

    // only updates keywords if they've changed
    private func updateKeywordsIfNeeded(nodeId: Int64, keywords: String) throws
    {
        if db == nil
        {
            return
        }
        let _db = db!
        let _select = "SELECT keywords FROM search_nodes WHERE id=?;"
        var _stmt: OpaquePointer?
        if sqlite3_prepare_v2(_db, _select, -1, &_stmt, nil) != SQLITE_OK
        {
            return
        }
        sqlite3_bind_int64(_stmt, 1, nodeId)
        var _current: String? = nil
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            let _currentPtr = sqlite3_column_text(_stmt, 0)
            if let _currentPtr = _currentPtr
            {
                _current = String(cString: _currentPtr)
            }
        }
        sqlite3_finalize(_stmt)
        if _current == keywords
        {
            return
        }
        let _update =
        "UPDATE search_nodes SET keywords=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
        var _up: OpaquePointer?
        if sqlite3_prepare_v2(_db, _update, -1, &_up, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_up, 1, (keywords as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(_up, 2, nodeId)
            _ = sqlite3_step(_up)
            sqlite3_finalize(_up)
        }
    }

    private func exec(_ sql: String, db: OpaquePointer?) throws
    {
        var _err: UnsafeMutablePointer<Int8>? = nil
        let _rc = sqlite3_exec(db, sql, nil, nil, &_err)
        if _rc != SQLITE_OK
        {
            var _message = ""
            if let _err = _err
            {
                _message = String(cString: _err)
            }
            else
            {
                _message = String(cString: sqlite3_errmsg(db))
            }
            sqlite3_free(_err)
            throw NSError(
                domain: "SearchIndex",
                code: 11,
                userInfo:
                [
                    NSLocalizedDescriptionKey: "SQL error: \(_message) | SQL: \(sql)"
                ]
            )
        }
    }

    private func userId(for username: String, db: OpaquePointer?) throws -> Int32
    {
        var _stmt: OpaquePointer?
        let _sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        if sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) != SQLITE_OK
        {
            let _message = String(cString: sqlite3_errmsg(db))
            throw NSError(
                domain: "SearchIndex",
                code: 9,
                userInfo:
                [
                    NSLocalizedDescriptionKey: "Failed to prepare user id query: \(_message)"
                ]
            )
        }
        defer
        {
            sqlite3_finalize(_stmt)
        }
        sqlite3_bind_text(_stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            return sqlite3_column_int(_stmt, 0)
        }
        throw NSError(
            domain: "SearchIndex",
            code: 10,
            userInfo:
            [
                NSLocalizedDescriptionKey: "No such user: \(username)"
            ]
        )
    }

    // gets keywords from a flashcard set JSON file
    private func extractKeywords(fromSetAt url: URL, setName: String) -> String
    {
        var _tokens: [String] = []
        let _setNameTokens = tokenize(setName)
        for _token in _setNameTokens
        {
            _tokens.append(_token)
        }
        
        var _data: Data? = nil
        do
        {
            _data = try Data(contentsOf: url)
        }
        catch
        {
        }
        if let _data = _data
        {
            var _obj: Any? = nil
            do
            {
                _obj = try JSONSerialization.jsonObject(with: _data, options: [])
            }
            catch
            {
            }
            if let _obj = _obj
            {
                if let _dict = _obj as? [String: Any]
                {
                    if let _cards = _dict["cards"] as? [[String: Any]]
                    {
                        for _card in _cards
                        {
                            if let _t = _card["term"] as? String
                            {
                                let _termTokens = tokenize(_t)
                                for _termToken in _termTokens
                                {
                                    _tokens.append(_termToken)
                                }
                            }
                            if let _d = _card["definition"] as? String
                            {
                                let _defTokens = tokenize(_d)
                                for _defToken in _defTokens
                                {
                                    _tokens.append(_defToken)
                                }
                            }
                        }
                    }
                }
            }
        }
        
        // remove duplicates
        var _deduped: [String] = []
        for _token in _tokens
        {
            if _token.isEmpty
            {
                continue
            }
            var _found = false
            for _existing in _deduped
            {
                if _existing == _token
                {
                    _found = true
                    break
                }
            }
            if !_found
            {
                _deduped.append(_token)
            }
        }
        // join them with spaces
        var _result = ""
        for _i in 0..<_deduped.count
        {
            if _i > 0
            {
                _result += " "
            }
            _result += _deduped[_i]
        }
        return _result
    }

    // splits a string into words and numbers
    private func tokenize(_ input: String) -> [String]
    {
        let _lower = input.lowercased()
        var _cleaned = ""
        for _char in _lower
        {
            if _char.isLetter || _char.isNumber || _char.isWhitespace
            {
                _cleaned.append(_char)
            }
            else
            {
                _cleaned.append(" ")
            }
        }
        let _words = _cleaned.components(separatedBy: .whitespacesAndNewlines)
        var _result: [String] = []
        for _word in _words
        {
            if _word.isEmpty
            {
                continue
            }
            if _word.count >= 2
            {
                _result.append(_word)
            }
            else
            {
                if let _num = Int(_word)
                {
                    _result.append(String(_num))
                }
            }
        }
        return _result
    }
}
