// SearchIndex.swift
// builds and prints a persistent graph-based search index from the user's appData folder

import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public final class SearchIndex
{
    private let username: String
    private var db: OpaquePointer?

    // create a search index instance for a username and open the database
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
                userInfo: [
                    NSLocalizedDescriptionKey: 
                    "Failed to open DB: \(_message)"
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

    // build the search index for this user
    public func build() throws
    {
        guard let db else 
        { 
            throw NSError(
                domain: "SearchIndex",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Database not open"]
            )
        }
        let _uid = try userId(for: username, db: db)
        let _root = DatabaseManager.userFolderURL(username: username)
        _ = try? DatabaseManager.ensureUserFolderExists(username: username)
        try exec("BEGIN IMMEDIATE;", db: db)
        defer { _ = try? exec("COMMIT;", db: db) }
        guard let _rootId = try indexFolder(at: _root, userId: _uid, parentNodeId: nil) else { return }
        try indexFolderContents(at: _root, userId: _uid, parentNodeId: _rootId)
    }

    // build the index and print a traversal for verification
    public func buildAndPrintTraversal() throws
    {
        try build()
        try printTraversal()
    }

    // print a depth-first traversal of the search graph
    public func printTraversal() throws
    {
        guard let db else { return }
        let _uid = try userId(for: username, db: db)
        let _sql =
        """
        SELECT n.id, n.name
        FROM search_nodes n
        WHERE n.user_id=? AND n.type='folder' AND NOT EXISTS (
            SELECT 1 FROM search_edges e WHERE e.child_id = n.id
        )
        ORDER BY n.name COLLATE NOCASE;
        """
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
        {
            let _message = String(cString: sqlite3_errmsg(db))
            throw NSError(
                domain: "SearchIndex",
                code: 3,
                userInfo: [
                    NSLocalizedDescriptionKey: 
                    "Failed to prepare root nodes: \(_message)"
                ]
            )
        }
        defer { sqlite3_finalize(_stmt) }
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(_uid))
        var _roots: [Int64] = []
        var _rootNames: [Int64: String] = [:]
        while sqlite3_step(_stmt) == SQLITE_ROW
        {
            let _nid = sqlite3_column_int64(_stmt, 0)
            let _name = sqlite3_column_text(_stmt, 1).flatMap { String(cString: $0) } ?? ""
            _roots.append(_nid)
            _rootNames[_nid] = _name
        }
        var _visited = Set<Int64>()
        for _r in _roots.sorted(by: { (_rootNames[$0] ?? "") < (_rootNames[$1] ?? "") })
        {
            let _name = _rootNames[_r] ?? "(root)"
            print("- [folder] \(_name)")
            try dfsPrint(from: _r, indent: 1, visited: &_visited)
        }
    }

    // search for a query and return ranked results
    @discardableResult
    public func search(query: String) throws -> [(Int64, String, String, Double)]
    {
        guard let db else { return [] }
        let _uid = try userId(for: username, db: db)
        let _tokens = tokenize(query)
        if _tokens.isEmpty { return [] }
        let _depths = try computeDepths(userId: _uid)
        let _likeTokens = _tokens.map { "%" + $0 + "%" }
        let _orClauses = Array(
            repeating: "(LOWER(n.name) LIKE ? OR LOWER(IFNULL(n.keywords,'')) LIKE ?)",
            count: _likeTokens.count
        ).joined(separator: " OR ")
        let _sql = 
        "SELECT n.id, n.type, n.name, LOWER(n.name), LOWER(IFNULL(n.keywords,'')) " +
        "FROM search_nodes n WHERE n.user_id=? AND LOWER(n.name) != 'usersettings' AND (" + _orClauses + ");"
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
        {
            let _message = String(cString: sqlite3_errmsg(db))
            throw NSError(
                domain: "SearchIndex",
                code: 20,
                userInfo: [
                    NSLocalizedDescriptionKey: 
                    "Failed to prepare search query: \(_message)"
                ]
            )
        }
        defer { sqlite3_finalize(_stmt) }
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
            let _ntype = sqlite3_column_text(_stmt, 1).flatMap { String(cString: $0) } ?? ""
            let _nname = sqlite3_column_text(_stmt, 2).flatMap { String(cString: $0) } ?? ""
            let _lname = sqlite3_column_text(_stmt, 3).flatMap { String(cString: $0) } ?? ""
            let _lkeys = sqlite3_column_text(_stmt, 4).flatMap { String(cString: $0) } ?? ""
            var _score = 0.0
            for _tok in _tokens
            {
                if _lname == _tok { _score += _wExactName }
                else if _lname.contains(_tok) { _score += _wPartialName }
                if !_lkeys.isEmpty && _lkeys.contains(_tok) { _score += _wKeyword }
            }
            let _d = _depths[_nid] ?? 0
            _score -= Double(_d) * _depthPenalty
            _results.append((_nid, _ntype, _nname, _score))
        }
        _results.sort
        { _a, _b in
            if _a.3 == _b.3 
            { 
                return _a.2.localizedCaseInsensitiveCompare(_b.2) == .orderedAscending 
            }
            return _a.3 > _b.3
        }
        #if DEBUG
        print("[SearchIndex] Results for query: \(query)")
        for (_id, _type, _name, _s) in _results
        {
            let _sStr = String(format: "%.2f", _s)
            print("  • [\(_type)] \(_name) — score: \(_sStr) (id=\(_id))")
        }
        #endif
        return _results
    }

    // return the path from the root to a node as an array of (type, name)
    public func pathForNode(id: Int64) throws -> [(type: String, name: String)]
    {
        guard let db else { return [] }
        var _pathReversed: [(String, String)] = []
        var _current: Int64? = id
        while let _nid = _current
        {
            var _nodeStmt: OpaquePointer?
            let _nodeSQL = "SELECT type, name FROM search_nodes WHERE id=? LIMIT 1;"
            guard sqlite3_prepare_v2(db, _nodeSQL, -1, &_nodeStmt, nil) == SQLITE_OK else
            {
                let _message = String(cString: sqlite3_errmsg(db))
                throw NSError(
                    domain: "SearchIndex",
                    code: 30,
                    userInfo: [
                        NSLocalizedDescriptionKey: 
                        "Failed to prepare node fetch: \(_message)"
                    ]
                )
            }
            sqlite3_bind_int64(_nodeStmt, 1, _nid)
            var _t: String = ""
            var _n: String = ""
            if sqlite3_step(_nodeStmt) == SQLITE_ROW
            {
                _t = sqlite3_column_text(_nodeStmt, 0).flatMap { String(cString: $0) } ?? ""
                _n = sqlite3_column_text(_nodeStmt, 1).flatMap { String(cString: $0) } ?? ""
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
            if sqlite3_prepare_v2(db, _parentSQL, -1, &_parentStmt, nil) == SQLITE_OK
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
        return _pathReversed.reversed()
    }

    // compute the shortest distance from any root to each node
    private func computeDepths(userId: Int32) throws -> [Int64: Int]
    {
        guard let db else { return [:] }
        let _rootsSQL =
        """
        SELECT n.id
        FROM search_nodes n
        WHERE n.user_id=? AND n.type='folder' AND NOT EXISTS (
            SELECT 1 FROM search_edges e WHERE e.child_id = n.id
        );
        """
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _rootsSQL, -1, &_stmt, nil) == SQLITE_OK else
        {
            let _message = String(cString: sqlite3_errmsg(db))
            throw NSError(
                domain: "SearchIndex",
                code: 21,
                userInfo: [
                    NSLocalizedDescriptionKey: 
                    "Failed to prepare roots for depth: \(_message)"
                ]
            )
        }
        defer { sqlite3_finalize(_stmt) }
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
            let _current = _queue.removeFirst()
            let _currentDepth = _depth[_current] ?? 0
            let _childrenSQL = "SELECT child_id FROM search_edges WHERE parent_id=?;"
            var _cstmt: OpaquePointer?
            if sqlite3_prepare_v2(db, _childrenSQL, -1, &_cstmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_cstmt, 1, _current)
                while sqlite3_step(_cstmt) == SQLITE_ROW
                {
                    let _cid = sqlite3_column_int64(_cstmt, 0)
                    if _depth[_cid] == nil
                    {
                        _depth[_cid] = _currentDepth + 1
                        _queue.append(_cid)
                    }
                }
                sqlite3_finalize(_cstmt)
            }
        }
        return _depth
    }

    // index a folder url and return its node id
    private func indexFolder(
        at url: URL,
        userId: Int32,
        parentNodeId: Int64?
    ) throws -> Int64?
    {
        let _name = url.lastPathComponent
        // Skip userSettings folder - should not be indexed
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

    // recursively index the contents of a folder
    private func indexFolderContents(
        at folderURL: URL,
        userId: Int32,
        parentNodeId: Int64
    ) throws
    {
        let _fm = FileManager.default
        let _keys: [URLResourceKey] = [.isDirectoryKey, .isRegularFileKey]
        guard let _items = try? _fm.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: _keys,
            options: [.skipsHiddenFiles]
        ) else { return }
        for _item in _items
        {
            // Skip userSettings folder/file - should not be indexed
            let _itemName = _item.lastPathComponent
            if _itemName.lowercased() == "usersettings" || _itemName.lowercased() == "usersettings.json"
            {
                continue
            }
            
            if (try? _item.resourceValues(forKeys: Set(_keys)).isDirectory) == true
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

    // ensure a node exists under a parent and return its id
    private func findOrCreateNodeInParent(
        userId: Int32,
        type: String,
        name: String,
        keywords: String?,
        parentId: Int64?
    ) throws -> Int64
    {
        guard let db else 
        { 
            throw NSError(
                domain: "SearchIndex",
                code: 4,
                userInfo: [NSLocalizedDescriptionKey: "Database not open"]
            ) 
        }
        if let parentId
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
            guard sqlite3_prepare_v2(db, _selectSQL, -1, &_stmt, nil) == SQLITE_OK else
            {
                let _message = String(cString: sqlite3_errmsg(db))
                throw NSError(
                    domain: "SearchIndex",
                    code: 5,
                    userInfo: [
                        NSLocalizedDescriptionKey: 
                        "Failed to prepare node lookup: \(_message)"
                    ]
                )
            }
            sqlite3_bind_int(_stmt, 1, userId)
            sqlite3_bind_text(_stmt, 2, (type as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(_stmt, 4, parentId)
            var _found: Int64? = nil
            if sqlite3_step(_stmt) == SQLITE_ROW { _found = sqlite3_column_int64(_stmt, 0) }
            sqlite3_finalize(_stmt)
            if let _id = _found
            {
                if let _kw = keywords { try updateKeywordsIfNeeded(nodeId: _id, keywords: _kw) }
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
            guard sqlite3_prepare_v2(db, _selectRoot, -1, &_stmt, nil) == SQLITE_OK else
            {
                let _message = String(cString: sqlite3_errmsg(db))
                throw NSError(
                    domain: "SearchIndex",
                    code: 6,
                    userInfo: [
                        NSLocalizedDescriptionKey: 
                        "Failed to prepare root node lookup: \(_message)"
                    ]
                )
            }
            sqlite3_bind_int(_stmt, 1, userId)
            sqlite3_bind_text(_stmt, 2, (type as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(_stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            var _found: Int64? = nil
            if sqlite3_step(_stmt) == SQLITE_ROW { _found = sqlite3_column_int64(_stmt, 0) }
            sqlite3_finalize(_stmt)
            if let _id = _found
            {
                if let _kw = keywords { try updateKeywordsIfNeeded(nodeId: _id, keywords: _kw) }
                return _id
            }
        }
        let _nextNodeId = DatabaseManager.nextAvailableId(db: db, table: "search_nodes") ?? 1
        let _insertNode = 
        "INSERT INTO search_nodes (id, user_id, type, name, keywords) VALUES (?,?,?,?,?);"
        var _insertStmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _insertNode, -1, &_insertStmt, nil) == SQLITE_OK else
        {
            let _message = String(cString: sqlite3_errmsg(db))
            throw NSError(
                domain: "SearchIndex",
                code: 7,
                userInfo: [
                    NSLocalizedDescriptionKey: 
                    "Failed to prepare node insert: \(_message)"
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
        guard sqlite3_step(_insertStmt) == SQLITE_DONE else
        {
            let _message = String(cString: sqlite3_errmsg(db))
            sqlite3_finalize(_insertStmt)
            throw NSError(
                domain: "SearchIndex",
                code: 8,
                userInfo: [
                    NSLocalizedDescriptionKey: 
                    "Failed to insert node: \(_message)"
                ]
            )
        }
        sqlite3_finalize(_insertStmt)
        let _nodeId = _nextNodeId
        if let parentId
        {
            let _insertEdge = 
            "INSERT OR IGNORE INTO search_edges (parent_id, child_id) VALUES (?,?);"
            var _edgeStmt: OpaquePointer?
            if sqlite3_prepare_v2(db, _insertEdge, -1, &_edgeStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_edgeStmt, 1, parentId)
                sqlite3_bind_int64(_edgeStmt, 2, _nodeId)
                _ = sqlite3_step(_edgeStmt)
                sqlite3_finalize(_edgeStmt)
            }
        }
        return _nodeId
    }

    // update a node's keywords if the new value differs
    private func updateKeywordsIfNeeded(nodeId: Int64, keywords: String) throws
    {
        guard let db else { return }
        let _select = "SELECT keywords FROM search_nodes WHERE id=?;"
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _select, -1, &_stmt, nil) == SQLITE_OK else { return }
        sqlite3_bind_int64(_stmt, 1, nodeId)
        var _current: String? = nil
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            _current = sqlite3_column_text(_stmt, 0).flatMap { String(cString: $0) }
        }
        sqlite3_finalize(_stmt)
        if _current == keywords { return }
        let _update = 
        "UPDATE search_nodes SET keywords=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
        var _up: OpaquePointer?
        if sqlite3_prepare_v2(db, _update, -1, &_up, nil) == SQLITE_OK
        {
            sqlite3_bind_text(_up, 1, (keywords as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(_up, 2, nodeId)
            _ = sqlite3_step(_up)
            sqlite3_finalize(_up)
        }
    }

    // run a sql statement or throw an error
    private func exec(_ sql: String, db: OpaquePointer?) throws
    {
        var _err: UnsafeMutablePointer<Int8>? = nil
        let _rc = sqlite3_exec(db, sql, nil, nil, &_err)
        if _rc != SQLITE_OK
        {
            let _message = _err
                .flatMap { String(cString: $0) } 
                ?? String(cString: sqlite3_errmsg(db))
            sqlite3_free(_err)
            throw NSError(
                domain: "SearchIndex",
                code: 11,
                userInfo: [
                    NSLocalizedDescriptionKey: 
                    "SQL error: \(_message) | SQL: \(sql)"
                ]
            )
        }
    }

    // look up the user id for a username
    private func userId(for username: String, db: OpaquePointer?) throws -> Int32
    {
        var _stmt: OpaquePointer?
        let _sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        guard sqlite3_prepare_v2(db, _sql, -1, &_stmt, nil) == SQLITE_OK else
        {
            let _message = String(cString: sqlite3_errmsg(db))
            throw NSError(
                domain: "SearchIndex",
                code: 9,
                userInfo: [
                    NSLocalizedDescriptionKey: 
                    "Failed to prepare user id query: \(_message)"
                ]
            )
        }
        defer { sqlite3_finalize(_stmt) }
        sqlite3_bind_text(_stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if sqlite3_step(_stmt) == SQLITE_ROW
        {
            return sqlite3_column_int(_stmt, 0)
        }
        throw NSError(
            domain: "SearchIndex",
            code: 10,
            userInfo: [
                NSLocalizedDescriptionKey: "No such user: \(username)"
            ]
        )
    }

    // depth-first traversal printing helper
    private func dfsPrint(
        from nodeId: Int64,
        indent: Int,
        visited: inout Set<Int64>
    ) throws
    {
        guard let db else { return }
        if visited.contains(nodeId) { return }
        visited.insert(nodeId)
        let _childrenSQL =
        """
        SELECT n.id, n.type, n.name
        FROM search_edges e
        JOIN search_nodes n ON n.id = e.child_id
        WHERE e.parent_id = ?
        ORDER BY n.type, n.name COLLATE NOCASE;
        """
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, _childrenSQL, -1, &_stmt, nil) == SQLITE_OK else
        {
            let _message = String(cString: sqlite3_errmsg(db))
            throw NSError(
                domain: "SearchIndex",
                code: 12,
                userInfo: [
                    NSLocalizedDescriptionKey: 
                    "Failed to prepare children query: \(_message)"
                ]
            )
        }
        defer { sqlite3_finalize(_stmt) }
        sqlite3_bind_int64(_stmt, 1, nodeId)
        while sqlite3_step(_stmt) == SQLITE_ROW
        {
            let _cid = sqlite3_column_int64(_stmt, 0)
            let _ctype = sqlite3_column_text(_stmt, 1).flatMap { String(cString: $0) } ?? ""
            let _cname = sqlite3_column_text(_stmt, 2).flatMap { String(cString: $0) } ?? ""
            let _prefix = String(repeating: "  ", count: indent)
            print("\(_prefix)- [\(_ctype)] \(_cname)")
            if _ctype == "folder"
            {
                try dfsPrint(from: _cid, indent: indent + 1, visited: &visited)
            }
        }
    }

    // extract space-separated keywords from a set json file
    private func extractKeywords(fromSetAt url: URL, setName: String) -> String
    {
        var _tokens: [String] = []
        _tokens.append(contentsOf: tokenize(setName))
        if let _data = try? Data(contentsOf: url)
        {
            if let _obj = try? JSONSerialization.jsonObject(with: _data, options: []),
               let _dict = _obj as? [String: Any]
            {
                if let _cards = _dict["cards"] as? [[String: Any]]
                {
                    for _card in _cards
                    {
                        if let _t = _card["term"] as? String 
                        { 
                            _tokens.append(contentsOf: tokenize(_t)) 
                        }
                        if let _d = _card["definition"] as? String 
                        { 
                            _tokens.append(contentsOf: tokenize(_d)) 
                        }
                    }
                }
            }
        }
        var _seen = Set<String>()
        let _deduped = _tokens.filter
        { _token in
            if _token.isEmpty { return false }
            if _seen.contains(_token) { return false }
            _seen.insert(_token)
            return true
        }
        return _deduped.joined(separator: " ")
    }

    // tokenise a string into lower-case words and numbers
    private func tokenize(_ input: String) -> [String]
    {
        let _lower = input.lowercased()
        var _scalars: [UnicodeScalar] = []
        _scalars.reserveCapacity(_lower.unicodeScalars.count)
        let _allowed = CharacterSet.alphanumerics.union(.whitespacesAndNewlines)
        for _s in _lower.unicodeScalars
        {
            if _allowed.contains(_s)
            {
                _scalars.append(_s)
            }
            else
            {
                _scalars.append(" ")
            }
        }
        let _cleaned = String(String.UnicodeScalarView(_scalars))
        let _parts = _cleaned.split(whereSeparator: { $0.isWhitespace })
        return _parts.map { String($0) }.filter
        { _tok in
            if _tok.count >= 2 { return true }
            return Int(_tok) != nil
        }
    }
}
