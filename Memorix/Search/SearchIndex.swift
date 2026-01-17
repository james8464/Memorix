// SearchIndex using SQLite.swift (raw SQL) — kept intentionally simple.

// humanised

import Foundation
import SQLite

public final class SearchIndex
{
    private let username: String
    private var db: Connection?
    private typealias DBRow = [Binding?]

    public init(username: String) throws
    {
        self.username = username
        _ = try DatabaseManager.ensureDatabaseExists()
        guard let db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            throw NSError(
                domain: "SearchIndex",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Failed to open DB"]
            )
        }
        self.db = db
        try? self.db?.run("PRAGMA foreign_keys = ON;")
    }

    deinit
    {
        self.db = nil
    }

    public func build() throws
    {
        guard let _db = db else
        {
            throw NSError(
                domain: "SearchIndex",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Database not open"]
            )
        }
        let _uid = try userId(for: username, db: _db)
        let _root = DatabaseManager.userFolderURL(username: username)
        _ = try? DatabaseManager.ensureUserFolderExists(username: username)
        try _db.transaction
        {
            if let _rootId = try indexFolder(at: _root, userId: _uid, parentNodeId: nil)
            {
                try indexFolderContents(at: _root, userId: _uid, parentNodeId: _rootId)
            }
        }
    }

    @discardableResult
    public func search(query: String) throws -> [(Int64, String, String, Double)]
    {
        guard let _db = db else
        {
            return []
        }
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
            _orClauseParts.append("(LOWER(n.name) LIKE ? OR (n.keywords IS NOT NULL AND LOWER(n.keywords) LIKE ?))")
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
        "SELECT n.id, n.type, n.name, LOWER(n.name), n.keywords " +
        "FROM search_nodes n " +
        "WHERE n.user_id=? AND LOWER(n.name) != 'usersettings' AND (" + _orClauses + ");"
        
        // Build parameter array: userId first, then each token twice (for name and keywords LIKE)
        var _params: [Binding?] = [Int(_uid)]
        for _t in _likeTokens
        {
            let _lower = _t.lowercased()
            _params.append(_lower)
            _params.append(_lower)
        }
        
        let _stmt: Statement
        do
        {
            _stmt = try _db.prepare(_sql, _params)
        }
        catch
        {
            let _message = error.localizedDescription
            throw NSError(
                domain: "SearchIndex",
                code: 20,
                userInfo:
                [
                    NSLocalizedDescriptionKey: "Failed to prepare search query: \(_message)"
                ]
            )
        }
        
        let _wExactName = 100.0
        let _wPartialName = 50.0
        let _wKeyword = 20.0
        let _depthPenalty = 5.0
        var _results: [(Int64, String, String, Double)] = []
        func int64At(_ row: DBRow, _ idx: Int) -> Int64
        {
            if let v = row[idx] as? Int64 { return v }
            if let v = row[idx] as? Int { return Int64(v) }
            if let v = row[idx] as? Int32 { return Int64(v) }
            return 0
        }
        func stringAt(_ row: DBRow, _ idx: Int) -> String
        {
            return (row[idx] as? String) ?? ""
        }
        // Iterate rows
        for _row in _stmt
        {
            let _nid = int64At(_row, 0)
            let _ntype = stringAt(_row, 1)
            let _nname = stringAt(_row, 2)
            let _lname = stringAt(_row, 3)
            let _lkeys = stringAt(_row, 4)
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
        "FROM achievements a " +
        "WHERE a.is_hidden=0 AND (" + _achievementOrClauses + ");"
        
        // Build parameter array: each token twice (for title and description LIKE)
        var _achievementParams: [Binding?] = []
        for _t in _likeTokens
        {
            let _lower = _t.lowercased()
            _achievementParams.append(_lower)
            _achievementParams.append(_lower)
        }
        
        if let _achievementStmt = try? _db.prepare(_achievementSQL, _achievementParams)
        {
            for _row in _achievementStmt
            {
                let _aid = int64At(_row, 0)
                let _atitle = stringAt(_row, 1)
                let _ltitle = stringAt(_row, 2)
                let _ldesc = stringAt(_row, 3)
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
        // Sort by score (highest first), then by name
        if _results.count > 1
        {
            _results.sort
            {
                if $0.3 != $1.3 { return $0.3 > $1.3 }
                return $0.2.localizedCaseInsensitiveCompare($1.2) == .orderedAscending
            }
        }
        return _results
    }

    // gets the path from root to a node
    public func pathForNode(id: Int64) throws -> [(type: String, name: String)]
    {
        guard let _db = db else
        {
            return []
        }
        var _pathReversed: [(String, String)] = []
        var _current: Int64? = id
        func int64At(_ row: DBRow, _ idx: Int) -> Int64
        {
            if let v = row[idx] as? Int64 { return v }
            if let v = row[idx] as? Int { return Int64(v) }
            if let v = row[idx] as? Int32 { return Int64(v) }
            return 0
        }
        while let _nid = _current
        {
            let _nodeSQL = """
                SELECT type, name
                FROM search_nodes
                WHERE id=?
                LIMIT 1
                """
            let _nodeStmt: Statement
            do
            {
                _nodeStmt = try _db.prepare(_nodeSQL, _nid)
            }
            catch
            {
                let _message = error.localizedDescription
                throw NSError(
                    domain: "SearchIndex",
                    code: 30,
                    userInfo:
                    [
                        NSLocalizedDescriptionKey: "Failed to prepare node fetch: \(_message)"
                    ]
                )
            }
            var _t: String = ""
            var _n: String = ""
            if let _row = _nodeStmt.makeIterator().next()
            {
                if let _type = _row[0] as? String
                {
                    _t = _type
                }
                if let _name = _row[1] as? String
                {
                    _n = _name
                }
            }
            else
            {
                break
            }
            _pathReversed.append((_t, _n))
            let _parentSQL = """
                SELECT parent_id
                FROM search_edges
                WHERE child_id=?
                LIMIT 1
                """
            if let _row = (try? _db.prepare(_parentSQL, _nid))?.makeIterator().next()
            {
                let _pid = int64At(_row, 0)
                _current = (_pid == 0) ? nil : _pid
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
        guard let _db = db else
        {
            return [:]
        }
        let _rootsSQL =
        """
        SELECT n.id
        FROM search_nodes n
        WHERE n.user_id=? AND n.type='folder' AND NOT EXISTS (
            SELECT 1 FROM search_edges e WHERE e.child_id = n.id
        );
        """
        let _stmt: Statement
        do
        {
            _stmt = try _db.prepare(_rootsSQL, [Int(userId)])
        }
        catch
        {
            let _message = error.localizedDescription
            throw NSError(
                domain: "SearchIndex",
                code: 21,
                userInfo:
                [
                    NSLocalizedDescriptionKey: "Failed to prepare roots for depth: \(_message)"
                ]
            )
        }
        var _queue: [Int64] = []
        var _depth: [Int64: Int] = [:]
        for _row in _stmt
        {
            var _rid: Int64 = 0
            if let _id = _row[0] as? Int64
            {
                _rid = _id
            }
            else if let _id = _row[0] as? Int
            {
                _rid = Int64(_id)
            }
            _queue.append(_rid)
            _depth[_rid] = 0
        }
        while !_queue.isEmpty
        {
            let _current = _queue[0]
            _queue.remove(at: 0)
            let _currentDepth = _depth[_current] ?? 0
            let _childrenSQL = """
                SELECT child_id
                FROM search_edges
                WHERE parent_id=?
                """
            if let _cstmt = try? _db.prepare(_childrenSQL, [_current])
            {
                for _row in _cstmt
                {
                    var _cid: Int64 = 0
                    if let _id = _row[0] as? Int64
                    {
                        _cid = _id
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _cid = Int64(_id)
                    }
                    if _depth[_cid] == nil
                    {
                        let _newDepth = _currentDepth + 1
                        _depth[_cid] = _newDepth
                        _queue.append(_cid)
                    }
                }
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
        let _items = try? _fm.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: _keys,
            options: [.skipsHiddenFiles]
        )
        if let _items = _items
        {
            for _item in _items
            {
                let _itemName = _item.lastPathComponent
                if _itemName.lowercased() == "usersettings" || _itemName.lowercased() == "usersettings.json"
                {
                    continue
                }
                let _resourceValues = try? _item.resourceValues(forKeys: Set(_keys))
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
        guard let _db = db else
        {
            throw NSError(
                domain: "SearchIndex",
                code: 4,
                userInfo: [NSLocalizedDescriptionKey: "Database not open"]
            )
        }
        if let _parentId = parentId
        {
            // get all child IDs for this parent
            var _childIds: [Int64] = []
            let _getChildIdsSQL = """
                SELECT child_id
                FROM search_edges
                WHERE parent_id=?
                """
            // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
            if let _stmt = try? _db.prepare(_getChildIdsSQL, _parentId)
            {
                // SQLite.swift: Iterate rows (replaces sqlite3_step)
                for _row in _stmt
                {
                    // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                    if let _id = _row[0] as? Int64
                    {
                        _childIds.append(_id)
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _childIds.append(Int64(_id))
                    }
                }
            }
            
            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            // find the one matching user_id, type, and name
            var _found: Int64? = nil
            for _childId in _childIds
            {
                let _checkNodeSQL = """
                    SELECT id
                    FROM search_nodes
                    WHERE id=? AND user_id=? AND type=? AND name=?
                    LIMIT 1
                    """
                if let _stmt = try? _db.prepare(_checkNodeSQL, _childId, Int(userId), type, name)
                {
                    if let _row = _stmt.makeIterator().next()
                    {
                        // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                        if let _id = _row[0] as? Int64
                        {
                            _found = _id
                        }
                        else if let _id = _row[0] as? Int
                        {
                            _found = Int64(_id)
                        }
                        break
                    }
                }
            }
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
            // get all nodes matching user_id, type, and name
            var _nodeIds: [Int64] = []
            let _getNodesSQL = """
                SELECT id
                FROM search_nodes
                WHERE user_id=? AND type=? AND name=?
                """
            // SQLite.swift: Use db.prepare() to execute SELECT and iterate rows (replaces sqlite3_prepare_v2/sqlite3_step)
            if let _stmt = try? _db.prepare(_getNodesSQL, Int(userId), type, name)
            {
                // SQLite.swift: Iterate rows (replaces sqlite3_step)
                for _row in _stmt
                {
                    // SQLite.swift: Read column value using row index (replaces sqlite3_column_int64)
                    if let _id = _row[0] as? Int64
                    {
                        _nodeIds.append(_id)
                    }
                    else if let _id = _row[0] as? Int
                    {
                        _nodeIds.append(Int64(_id))
                    }
                }
            }
            
            // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
            // find one that has no parent (not a child in search_edges)
            var _found: Int64? = nil
            for _nodeId in _nodeIds
            {
                let _checkChildSQL = """
                    SELECT child_id
                    FROM search_edges
                    WHERE child_id=?
                    LIMIT 1
                    """
                if let _stmt = try? _db.prepare(_checkChildSQL, _nodeId)
                {
                    if _stmt.makeIterator().next() == nil
                    {
                        // not found as a child, so it's a root
                        _found = _nodeId
                        break
                    }
                }
            }
            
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
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        let _insertNode =
        "INSERT INTO search_nodes (id, user_id, type, name, keywords) VALUES (?,?,?,?,?);"
        do
        {
            try _db.run(_insertNode, _nextNodeId, Int(userId), type, name, keywords)
        }
        catch
        {
            let _message = error.localizedDescription
            throw NSError(
                domain: "SearchIndex",
                code: 8,
                userInfo:
                [
                    NSLocalizedDescriptionKey: "Failed to insert node: \(_message)"
                ]
            )
        }
        let _nodeId = _nextNodeId
        if let _parentId = parentId
        {
            // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
            let _insertEdge =
            "INSERT OR IGNORE INTO search_edges (parent_id, child_id) VALUES (?,?);"
            _ = try? _db.run(_insertEdge, _parentId, _nodeId)
        }
        return _nodeId
    }

    // only updates keywords if they've changed
    private func updateKeywordsIfNeeded(nodeId: Int64, keywords: String) throws
    {
        guard let _db = db else
        {
            return
        }
        let _select = """
            SELECT keywords
            FROM search_nodes
            WHERE id=?
            """
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        if let _stmt = try? _db.prepare(_select, nodeId)
        {
            var _current: String? = nil
            if let _row = _stmt.makeIterator().next()
            {
                // SQLite.swift: Read column value using row index (replaces sqlite3_column_text)
                if let _kw = _row[0] as? String
                {
                    _current = _kw
                }
            }
            if _current == keywords
            {
                return
            }
        }
        // SQLite.swift: Use db.run() with parameter binding (replaces sqlite3_prepare_v2/sqlite3_bind_*/sqlite3_step)
        let _update =
        "UPDATE search_nodes SET keywords=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
        _ = try? _db.run(_update, keywords, nodeId)
    }

    // SQLite.swift: Removed exec() helper - use db.run() directly instead
    // (This function was only used for BEGIN/COMMIT which are now handled directly)

    // SQLite.swift: Converted to use Connection? and db.prepare()
    private func userId(for username: String, db: Connection?) throws -> Int32
    {
        guard let _db = db else
        {
            throw NSError(
                domain: "SearchIndex",
                code: 9,
                userInfo:
                [
                    NSLocalizedDescriptionKey: "Database connection is nil"
                ]
            )
        }
        // SQLite.swift: Use db.prepare() to execute SELECT and get first row (replaces sqlite3_prepare_v2/sqlite3_step)
        let _sql = """
            SELECT id
            FROM users
            WHERE username=?
            LIMIT 1
            """
        let _stmt: Statement
        do
        {
            _stmt = try _db.prepare(_sql, [username])
        }
        catch
        {
            let _message = error.localizedDescription
            throw NSError(
                domain: "SearchIndex",
                code: 9,
                userInfo:
                [
                    NSLocalizedDescriptionKey: "Failed to prepare user id query: \(_message)"
                ]
            )
        }
        if let _row = _stmt.makeIterator().next()
        {
            // SQLite.swift: Read column value using row index (replaces sqlite3_column_int)
            if let _id = _row[0] as? Int32
            {
                return _id
            }
            else if let _id = _row[0] as? Int
            {
                return Int32(_id)
            }
            else if let _id = _row[0] as? Int64
            {
                return Int32(_id)
            }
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
        let _data = try? Data(contentsOf: url)
        if let _data = _data
        {
            let _obj = try? JSONSerialization.jsonObject(with: _data, options: [])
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
