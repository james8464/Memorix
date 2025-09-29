// SearchIndex.swift
// Builds and prints a persistent graph-based search index from the user's appData folder.

import Foundation
import SQLite3

// Provide SQLITE_TRANSIENT for Swift SQLite3 bindings
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public final class SearchIndex
{
    private let username: String
    private var db: OpaquePointer?

    // create a search index instance for a username and open the database
    public init(username: String) throws
    {
        self.username = username
        // Ensure DB exists and open it
        _ = try DatabaseManager.ensureDatabaseExists()
        var handle: OpaquePointer?
        if sqlite3_open(DatabaseManager.databaseURL.path, &handle) != SQLITE_OK
        {
            let message = String(cString: sqlite3_errmsg(handle))
            throw NSError(domain: "SearchIndex", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to open DB: \(message)"])
        }
        self.db = handle
        // Enable foreign keys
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
        guard let db else { throw NSError(domain: "SearchIndex", code: 2, userInfo: [NSLocalizedDescriptionKey: "Database not open"]) }
        let uid = try userId(for: username, db: db)

        let root = DatabaseManager.userFolderURL(username: username)
        // Ensure the user's folder exists on disk (create if missing)
        _ = try? DatabaseManager.ensureUserFolderExists(username: username)

        // Wrap indexing in a transaction for speed
        try exec("BEGIN IMMEDIATE;", db: db)
        defer { _ = try? exec("COMMIT;", db: db) }

        // Index root folder (treated as a folder node with no parent edge)
        guard let rootId = try indexFolder(at: root, userId: uid, parentNodeId: nil)
        else
        {
            return
        }
        // Recursively index children
        try indexFolderContents(at: root, userId: uid, parentNodeId: rootId)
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
        let uid = try userId(for: username, db: db)
        // Root folders: type=folder with no incoming edge
        let sql = """
        SELECT n.id, n.name
        FROM search_nodes n
        WHERE n.user_id=? AND n.type='folder' AND NOT EXISTS (
            SELECT 1 FROM search_edges e WHERE e.child_id = n.id
        )
        ORDER BY n.name COLLATE NOCASE;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK
        else
        {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "SearchIndex", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare root nodes: \(message)"])
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, sqlite3_int64(uid))

        var roots: [Int64] = []
        var rootNames: [Int64: String] = [:]
        while sqlite3_step(stmt) == SQLITE_ROW
        {
            let nid = sqlite3_column_int64(stmt, 0)
            let name = sqlite3_column_text(stmt, 1).flatMap { String(cString: $0) } ?? ""
            roots.append(nid)
            rootNames[nid] = name
        }

        var visited = Set<Int64>()
        for r in roots.sorted(by: { (rootNames[$0] ?? "") < (rootNames[$1] ?? "") })
        {
            let name = rootNames[r] ?? "(root)"
            print("- [folder] \(name)")
            try dfsPrint(from: r, indent: 1, visited: &visited)
        }
    }

    // search for a query and return ranked results
    @discardableResult
    public func search(query: String) throws -> [(Int64, String, String, Double)]
    {
        guard let db else { return [] }
        let uid = try userId(for: username, db: db)
        let tokens = tokenize(query)
        if tokens.isEmpty { return [] }

        // Precompute depths (shortest distance from any root for each node)
        let depths = try computeDepths(userId: uid)

        // Build LIKE predicate for tokens (case-insensitive)
        let likeTokens = tokens.map { "%" + $0 + "%" }
        let orClauses = Array(repeating: "(LOWER(n.name) LIKE ? OR LOWER(IFNULL(n.keywords,'')) LIKE ?)", count: likeTokens.count)
            .joined(separator: " OR ")
        let sql = "SELECT n.id, n.type, n.name, LOWER(n.name), LOWER(IFNULL(n.keywords,'')) FROM search_nodes n WHERE n.user_id=? AND (" + orClauses + ");"

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK
        else
        {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "SearchIndex", code: 20, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare search query: \(message)"])
        }
        defer { sqlite3_finalize(stmt) }

        var bindIndex: Int32 = 1
        sqlite3_bind_int64(stmt, bindIndex, sqlite3_int64(uid)); bindIndex += 1
        for t in likeTokens
        {
            let lower = t.lowercased()
            sqlite3_bind_text(stmt, bindIndex, (lower as NSString).utf8String, -1, SQLITE_TRANSIENT); bindIndex += 1
            sqlite3_bind_text(stmt, bindIndex, (lower as NSString).utf8String, -1, SQLITE_TRANSIENT); bindIndex += 1
        }

        // Scoring weights
        let wExactName = 100.0
        let wPartialName = 50.0
        let wKeyword = 20.0
        let depthPenalty = 5.0 // subtract per depth step from any root

        var results: [(Int64, String, String, Double)] = []
        while sqlite3_step(stmt) == SQLITE_ROW
        {
            let nid = sqlite3_column_int64(stmt, 0)
            let ntype = sqlite3_column_text(stmt, 1).flatMap { String(cString: $0) } ?? ""
            let nname = sqlite3_column_text(stmt, 2).flatMap { String(cString: $0) } ?? ""
            let lname = sqlite3_column_text(stmt, 3).flatMap { String(cString: $0) } ?? ""
            let lkeys = sqlite3_column_text(stmt, 4).flatMap { String(cString: $0) } ?? ""

            var score = 0.0
            for tok in tokens
            {
                if lname == tok { score += wExactName }
                else if lname.contains(tok) { score += wPartialName }
                if !lkeys.isEmpty && lkeys.contains(tok) { score += wKeyword }
            }
            let d = depths[nid] ?? 0
            score -= Double(d) * depthPenalty
            results.append((nid, ntype, nname, score))
        }

        // Sort by score desc, then by name asc for stability
        results.sort { (a, b) in
            if a.3 == b.3 { return a.2.localizedCaseInsensitiveCompare(b.2) == .orderedAscending }
            return a.3 > b.3
        }

        // Print results
        #if DEBUG
        print("[SearchIndex] Results for query: \(query)")
        for (id, type, name, s) in results
        {
            let sStr = String(format: "%.2f", s)
            print("  • [\(type)] \(name) — score: \(sStr) (id=\(id))")
        }
        #endif

        return results
    }

    // return the path from the root to a node as an array of (type, name)
    public func pathForNode(id: Int64) throws -> [(type: String, name: String)]
    {
        guard let db else { return [] }
        var pathReversed: [(String, String)] = []
        var current: Int64? = id
        while let nid = current
        {
            // Fetch node type and name
            var nodeStmt: OpaquePointer?
            let nodeSQL = "SELECT type, name FROM search_nodes WHERE id=? LIMIT 1;"
            guard sqlite3_prepare_v2(db, nodeSQL, -1, &nodeStmt, nil) == SQLITE_OK
            else
            {
                let message = String(cString: sqlite3_errmsg(db))
                throw NSError(domain: "SearchIndex", code: 30, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare node fetch: \(message)"])
            }
            sqlite3_bind_int64(nodeStmt, 1, nid)
            var t: String = ""
            var n: String = ""
            if sqlite3_step(nodeStmt) == SQLITE_ROW
            {
                t = sqlite3_column_text(nodeStmt, 0).flatMap { String(cString: $0) } ?? ""
                n = sqlite3_column_text(nodeStmt, 1).flatMap { String(cString: $0) } ?? ""
            }
            else
            {
                sqlite3_finalize(nodeStmt)
                break
            }
            sqlite3_finalize(nodeStmt)
            pathReversed.append((t, n))

            // Fetch parent edge (if any)
            var parentStmt: OpaquePointer?
            let parentSQL = "SELECT parent_id FROM search_edges WHERE child_id=? LIMIT 1;"
            if sqlite3_prepare_v2(db, parentSQL, -1, &parentStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(parentStmt, 1, nid)
                if sqlite3_step(parentStmt) == SQLITE_ROW
                {
                    current = sqlite3_column_int64(parentStmt, 0)
                }
                else
                {
                    current = nil
                }
                sqlite3_finalize(parentStmt)
            }
            else
            {
                current = nil
            }
        }
        return pathReversed.reversed()
    }

    // compute the shortest distance from any root to each node
    private func computeDepths(userId: Int32) throws -> [Int64: Int]
    {
        guard let db else { return [:] }
        // Find root folders (folder nodes with no incoming edge)
        let rootsSQL = """
        SELECT n.id
        FROM search_nodes n
        WHERE n.user_id=? AND n.type='folder' AND NOT EXISTS (
            SELECT 1 FROM search_edges e WHERE e.child_id = n.id
        );
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, rootsSQL, -1, &stmt, nil) == SQLITE_OK
        else
        {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "SearchIndex", code: 21, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare roots for depth: \(message)"])
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int(stmt, 1, userId)

        var queue: [Int64] = []
        var depth: [Int64: Int] = [:]
        while sqlite3_step(stmt) == SQLITE_ROW
        {
            let rid = sqlite3_column_int64(stmt, 0)
            queue.append(rid)
            depth[rid] = 0
        }

        // BFS from all roots to compute shortest path depths
        while !queue.isEmpty
        {
            let current = queue.removeFirst()
            let currentDepth = depth[current] ?? 0
            let childrenSQL = "SELECT child_id FROM search_edges WHERE parent_id=?;"
            var cstmt: OpaquePointer?
            if sqlite3_prepare_v2(db, childrenSQL, -1, &cstmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(cstmt, 1, current)
                while sqlite3_step(cstmt) == SQLITE_ROW
                {
                    let cid = sqlite3_column_int64(cstmt, 0)
                    if depth[cid] == nil
                    {
                        depth[cid] = currentDepth + 1
                        queue.append(cid)
                    }
                }
                sqlite3_finalize(cstmt)
            }
        }
        return depth
    }

    // index a folder url and return its node id
    private func indexFolder(at url: URL, userId: Int32, parentNodeId: Int64?) throws -> Int64?
    {
        let name = url.lastPathComponent
        return try findOrCreateNodeInParent(userId: userId, type: "folder", name: name, keywords: nil, parentId: parentNodeId)
    }

    // recursively index the contents of a folder
    private func indexFolderContents(at folderURL: URL, userId: Int32, parentNodeId: Int64) throws
    {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .isRegularFileKey]
        guard let items = try? fm.contentsOfDirectory(at: folderURL, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
        else
        {
            return
        }
        for item in items
        {
            if (try? item.resourceValues(forKeys: Set(keys)).isDirectory) == true
            {
                if let folderId = try indexFolder(at: item, userId: userId, parentNodeId: parentNodeId)
                {
                    try indexFolderContents(at: item, userId: userId, parentNodeId: folderId)
                }
            }
            else if item.pathExtension.lowercased() == "json"
            {
                let setName = item.deletingPathExtension().lastPathComponent
                let keywords = extractKeywords(fromSetAt: item, setName: setName)
                _ = try findOrCreateNodeInParent(userId: userId, type: "set", name: setName, keywords: keywords, parentId: parentNodeId)
            }
            else
            {
                // Ignore other files
            }
        }
    }

    // ensure a node exists under a parent and return its id
    private func findOrCreateNodeInParent(userId: Int32, type: String, name: String, keywords: String?, parentId: Int64?) throws -> Int64
    {
        guard let db else { throw NSError(domain: "SearchIndex", code: 4, userInfo: [NSLocalizedDescriptionKey: "Database not open"]) }

        if let parentId
        {
            // Try to find an existing child with this name and type under the parent
            let selectSQL = """
            SELECT n.id
            FROM search_nodes n
            JOIN search_edges e ON e.child_id = n.id
            WHERE n.user_id=? AND n.type=? AND n.name=? AND e.parent_id=?
            LIMIT 1;
            """
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK
            else
            {
                let message = String(cString: sqlite3_errmsg(db))
                throw NSError(domain: "SearchIndex", code: 5, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare node lookup: \(message)"])
            }
            sqlite3_bind_int(stmt, 1, userId)
            sqlite3_bind_text(stmt, 2, (type as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(stmt, 4, parentId)
            var found: Int64? = nil
            if sqlite3_step(stmt) == SQLITE_ROW { found = sqlite3_column_int64(stmt, 0) }
            sqlite3_finalize(stmt)
            if let id = found
            {
                // Optionally update keywords
                if let kw = keywords { try updateKeywordsIfNeeded(nodeId: id, keywords: kw) }
                return id
            }
        }
        else
        {
            // Root-level node with no incoming edge
            let selectRoot = """
            SELECT n.id
            FROM search_nodes n
            LEFT JOIN search_edges e ON e.child_id = n.id
            WHERE n.user_id=? AND n.type=? AND n.name=? AND e.child_id IS NULL
            LIMIT 1;
            """
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, selectRoot, -1, &stmt, nil) == SQLITE_OK
            else
            {
                let message = String(cString: sqlite3_errmsg(db))
                throw NSError(domain: "SearchIndex", code: 6, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare root node lookup: \(message)"])
            }
            sqlite3_bind_int(stmt, 1, userId)
            sqlite3_bind_text(stmt, 2, (type as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            var found: Int64? = nil
            if sqlite3_step(stmt) == SQLITE_ROW { found = sqlite3_column_int64(stmt, 0) }
            sqlite3_finalize(stmt)
            if let id = found
            {
                if let kw = keywords { try updateKeywordsIfNeeded(nodeId: id, keywords: kw) }
                return id
            }
        }

        // Insert node
        let insertNode = "INSERT INTO search_nodes (user_id, type, name, keywords) VALUES (?,?,?,?);"
        var insertStmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, insertNode, -1, &insertStmt, nil) == SQLITE_OK
        else
        {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "SearchIndex", code: 7, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare node insert: \(message)"])
        }
        sqlite3_bind_int(insertStmt, 1, userId)
        sqlite3_bind_text(insertStmt, 2, (type as NSString).utf8String, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(insertStmt, 3, (name as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if let kw = keywords
        {
            sqlite3_bind_text(insertStmt, 4, (kw as NSString).utf8String, -1, SQLITE_TRANSIENT)
        }
        else
        {
            sqlite3_bind_null(insertStmt, 4)
        }
        guard sqlite3_step(insertStmt) == SQLITE_DONE
        else
        {
            let message = String(cString: sqlite3_errmsg(db))
            sqlite3_finalize(insertStmt)
            throw NSError(domain: "SearchIndex", code: 8, userInfo: [NSLocalizedDescriptionKey: "Failed to insert node: \(message)"])
        }
        sqlite3_finalize(insertStmt)
        let nodeId = sqlite3_last_insert_rowid(db)

        // Insert edge if there is a parent
        if let parentId
        {
            let insertEdge = "INSERT OR IGNORE INTO search_edges (parent_id, child_id) VALUES (?,?);"
            var edgeStmt: OpaquePointer?
            if sqlite3_prepare_v2(db, insertEdge, -1, &edgeStmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(edgeStmt, 1, parentId)
                sqlite3_bind_int64(edgeStmt, 2, nodeId)
                _ = sqlite3_step(edgeStmt)
                sqlite3_finalize(edgeStmt)
            }
        }

        return nodeId
    }

    // update a node's keywords if the new value differs
    private func updateKeywordsIfNeeded(nodeId: Int64, keywords: String) throws
    {
        guard let db else { return }
        let select = "SELECT keywords FROM search_nodes WHERE id=?;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, select, -1, &stmt, nil) == SQLITE_OK
        else
        {
            return
        }
        sqlite3_bind_int64(stmt, 1, nodeId)
        var current: String? = nil
        if sqlite3_step(stmt) == SQLITE_ROW
        {
            current = sqlite3_column_text(stmt, 0).flatMap { String(cString: $0) }
        }
        sqlite3_finalize(stmt)
        if current == keywords { return }
        let update = "UPDATE search_nodes SET keywords=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now')) WHERE id=?;"
        var up: OpaquePointer?
        if sqlite3_prepare_v2(db, update, -1, &up, nil) == SQLITE_OK
        {
            sqlite3_bind_text(up, 1, (keywords as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(up, 2, nodeId)
            _ = sqlite3_step(up)
            sqlite3_finalize(up)
        }
    }

    // run a sql statement or throw an error
    private func exec(_ sql: String, db: OpaquePointer?) throws
    {
        var err: UnsafeMutablePointer<Int8>? = nil
        let rc = sqlite3_exec(db, sql, nil, nil, &err)
        if rc != SQLITE_OK
        {
            let message = err.flatMap { String(cString: $0) } ?? String(cString: sqlite3_errmsg(db))
            sqlite3_free(err)
            throw NSError(domain: "SearchIndex", code: 11, userInfo: [NSLocalizedDescriptionKey: "SQL error: \(message) | SQL: \(sql)"])
        }
    }

    // look up the user id for a username
    private func userId(for username: String, db: OpaquePointer?) throws -> Int32
    {
        var stmt: OpaquePointer?
        let sql = "SELECT id FROM users WHERE username=? LIMIT 1;"
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK
        else
        {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "SearchIndex", code: 9, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare user id query: \(message)"])
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, (username as NSString).utf8String, -1, SQLITE_TRANSIENT)
        if sqlite3_step(stmt) == SQLITE_ROW
        {
            return sqlite3_column_int(stmt, 0)
        }
        throw NSError(domain: "SearchIndex", code: 10, userInfo: [NSLocalizedDescriptionKey: "No such user: \(username)"])
    }

    // depth-first traversal printing helper
    private func dfsPrint(from nodeId: Int64, indent: Int, visited: inout Set<Int64>) throws
    {
        guard let db else { return }
        if visited.contains(nodeId) { return }
        visited.insert(nodeId)

        let childrenSQL = """
        SELECT n.id, n.type, n.name
        FROM search_edges e
        JOIN search_nodes n ON n.id = e.child_id
        WHERE e.parent_id = ?
        ORDER BY n.type, n.name COLLATE NOCASE;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, childrenSQL, -1, &stmt, nil) == SQLITE_OK
        else
        {
            let message = String(cString: sqlite3_errmsg(db))
            throw NSError(domain: "SearchIndex", code: 12, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare children query: \(message)"])
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, nodeId)

        while sqlite3_step(stmt) == SQLITE_ROW
        {
            let cid = sqlite3_column_int64(stmt, 0)
            let ctype = sqlite3_column_text(stmt, 1).flatMap { String(cString: $0) } ?? ""
            let cname = sqlite3_column_text(stmt, 2).flatMap { String(cString: $0) } ?? ""
            let prefix = String(repeating: "  ", count: indent)
            print("\(prefix)- [\(ctype)] \(cname)")
            if ctype == "folder"
            {
                try dfsPrint(from: cid, indent: indent + 1, visited: &visited)
            }
        }
    }

    // extract space-separated keywords from a set json file
    private func extractKeywords(fromSetAt url: URL, setName: String) -> String
    {
        var tokens: [String] = []
        tokens.append(contentsOf: tokenize(setName))
        if let data = try? Data(contentsOf: url)
        {
            if let obj = try? JSONSerialization.jsonObject(with: data, options: []),
               let dict = obj as? [String: Any]
            {
                if let cards = dict["cards"] as? [[String: Any]]
                {
                    for card in cards
                    {
                        if let t = card["term"] as? String { tokens.append(contentsOf: tokenize(t)) }
                        if let d = card["definition"] as? String { tokens.append(contentsOf: tokenize(d)) }
                    }
                }
            }
        }
        // Deduplicate while preserving order
        var seen = Set<String>()
        let deduped = tokens.filter { token in
            if token.isEmpty { return false }
            if seen.contains(token) { return false }
            seen.insert(token)
            return true
        }
        return deduped.joined(separator: " ")
    }

    // tokenise a string into lower-case words and numbers
    private func tokenize(_ input: String) -> [String]
    {
        let lower = input.lowercased()
        var scalars: [UnicodeScalar] = []
        scalars.reserveCapacity(lower.unicodeScalars.count)
        let allowed = CharacterSet.alphanumerics.union(.whitespacesAndNewlines)
        for s in lower.unicodeScalars
        {
            if allowed.contains(s)
            {
                scalars.append(s)
            }
            else
            {
                scalars.append(" ")
            }
        }
        let cleaned = String(String.UnicodeScalarView(scalars))
        let parts = cleaned.split(whereSeparator: { $0.isWhitespace })
        // Optionally drop very short tokens (like single-letter) except numbers
        return parts.map { String($0) }.filter { tok in
            if tok.count >= 2 { return true }
            // keep single-digit numbers
            return Int(tok) != nil
        }
    }
}
