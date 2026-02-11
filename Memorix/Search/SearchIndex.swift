import Foundation
import SQLite

public final class SearchIndex
{
    private let username: String
    private let database: Connection
    private typealias DatabaseRow = [Binding?]

    // opens the database for the user
    public init(username: String) throws
    {
        self.username = username
        _ = try DatabaseManager.checkIfDatabaseExists()
        let _optionalDatabaseConnection = {
            do {
                return Optional(try Connection(DatabaseManager.databaseURL.path))
            }
            catch {
                return nil
            }
        }()
        guard let _databaseConnection : Connection = _optionalDatabaseConnection
        else
        {
            throw NSError(domain: "SearchIndex", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to open database"])
        }
        database = _databaseConnection
        do {
            _ = try database.run("PRAGMA foreign_keys = ON;")
        }
        catch {
            _ = error
        }
    }


    // builds the index for the user folder
    public func build() throws
    {
        let _userID: Int32 = try userId(for: username, database: database)
        let _root: URL = DatabaseManager.userFolderURL(username: username)
        do {
            _ = try DatabaseManager.checkIfUserFolderExists(username: username)
        }
        catch {
            _ = error
        }
        try database.transaction
        {
            if let _rootId = try indexFolder(at: _root, userId: _userID, parentNodeId: nil)
            {
                try indexFolderContents(at: _root, userId: _userID, parentNodeId: _rootId)
            }
        }
    }

    // returns search hits for the given query
    public func search(query: String) throws -> [(Int64, String, String, Double)] //OBJECTIVE SR-1.1
    {
        // gets the user id for filtering
        let _userID: Int32 = try userId(for: username, database: database)

        // tokenises the search text
        let _tokens: [String] = tokenize(query)
        if _tokens.isEmpty
        {
            return []
        }


        // calculate node depths for scoring
        let _depths: [Int64: Int] = try getDepths(userId: _userID)

        // builds like patterns for the query
        var _likeTokens: [String] = []
        for _token in _tokens
        {
            _likeTokens.append("%" + _token + "%")
        }

        // builds the or clause for name and keywords
        var _orClauseParts: [String] = []
        for _ in 0..<_likeTokens.count
        {
            _orClauseParts.append("(LOWER(n.name) LIKE ? OR (n.keywords IS NOT NULL AND LOWER(n.keywords) LIKE ?))")
        }

        var _orClauses = ""
        for _index in 0..<_orClauseParts.count
        {
            if _index > 0
            {
                _orClauses += " OR "
            }
            _orClauses += _orClauseParts[_index]
        }

        // node search query
        let _sql =
            """
            SELECT n.id, n.type, n.name, LOWER(n.name), n.keywords
            FROM search_nodes n
            WHERE n.user_id=? AND LOWER(n.name) != 'usersettings' AND (\(_orClauses));
            """

        //  search query parameters
        var _parameters: [Binding?] = [Int(_userID)]
        for _likeToken in _likeTokens
        {
            let _lowerToken: String = _likeToken.lowercased()
            _parameters.append(_lowerToken)
            _parameters.append(_lowerToken)
        }

        // builds the statement for node searching
        let _statement: Statement
        do
        {
            _statement = try database.prepare(_sql, _parameters)
        }
        catch
        {
            let _message: String = error.localizedDescription
            throw NSError(domain: "SearchIndex", code: 20, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare search query: \(_message)"]
            )
        }

        // initialises scoring weights used for ranking
        let _exactNameWeight: Double = 100.0
        let _partialNameWeight: Double = 50.0
        let _keywordWeight: Double = 20.0
        let _depthPenalty: Double = 5.0
        var _results: [(Int64, String, String, Double)] = []

        // scores search nodes against the query
        for _record in _statement
        {
            // reads the searchable fields
            let _nodeId = int64At(_record, 0)
            let _nodeType = stringAt(_record, 1)
            let _nodeName = stringAt(_record, 2)
            let _lowerName = stringAt(_record, 3)
            let _lowerKeywords = stringAt(_record, 4)
            var _score = 0.0

            for _token in _tokens
            {
                if _lowerName == _token
                {
                    _score += _exactNameWeight
                }
                else if _lowerName.contains(_token)
                {
                    _score += _partialNameWeight
                }
                if !_lowerKeywords.isEmpty && _lowerKeywords.contains(_token)
                {
                    _score += _keywordWeight
                }
            }

            // applies depth penalty then stores result
            var _depthValue = 0
            if let _savedDepth = _depths[_nodeId]
            {
                _depthValue = _savedDepth
            }
            let _depthPenaltyValue = Double(_depthValue) * _depthPenalty
            _score -= _depthPenaltyValue
            _results.append((_nodeId, _nodeType, _nodeName, _score))
        }


        // scores achievements against the query
        var _achievementOrClauseParts: [String] = []
        for _ in 0..<_likeTokens.count
        {
            _achievementOrClauseParts.append("(LOWER(a.title) LIKE ? OR LOWER(a.description) LIKE ?)")
        }
        var _achievementOrClauses = ""
        for _index in 0..<_achievementOrClauseParts.count
        {
            if _index > 0
            {
                _achievementOrClauses += " OR "
            }
            _achievementOrClauses += _achievementOrClauseParts[_index]
        }

        // achievements search query
        let _achievementSQL =
            """
            SELECT a.id, a.title, LOWER(a.title), LOWER(a.description)
            FROM achievements a
            WHERE a.is_hidden=0 AND (\(_achievementOrClauses));
            """

        //  achievement search parameters
        var _achievementParams: [Binding?] = []
        for _likeToken in _likeTokens
        {
            let _lowerToken: String = _likeToken.lowercased()
            _achievementParams.append(_lowerToken)
            _achievementParams.append(_lowerToken)
        }

        // reads + scores achievement rows
        var _achievementStatement: Statement?
        do {
            _achievementStatement = try database.prepare(_achievementSQL, _achievementParams)
        }
        catch {
            _achievementStatement = nil
        }
        if let _achievementStatement = _achievementStatement
        {
            for _row in _achievementStatement
            {
                // reads the searchable fields
                let _achievementRowId = int64At(_row, 0)
                let _achievementTitle = stringAt(_row, 1)
                let _lowerTitle = stringAt(_row, 2)
                let _lowerDescription = stringAt(_row, 3)
                var _score = 0.0
                for _token in _tokens
                {
                    if _lowerTitle == _token
                    {
                        _score += _exactNameWeight
                    }
                    else if _lowerTitle.contains(_token)
                    {
                        _score += _partialNameWeight
                    }
                    if !_lowerDescription.isEmpty && _lowerDescription.contains(_token)
                    {
                        _score += _keywordWeight
                    }
                }


                // offsets ids to avoid collisions
                let _achievementId = Int64(1_000_000_000) + _achievementRowId
                _results.append((_achievementId, "achievement", _achievementTitle, _score))
            }
        }

        // sorts by score and by name. score first
        if _results.count > 1
        {
            var _outerIndex = 0
            while _outerIndex < _results.count
            {
                var _bestIndex = _outerIndex
                var _innerIndex = _outerIndex + 1
                while _innerIndex < _results.count
                {
                    let _bestScore = _results[_bestIndex].3
                    let _currentScore = _results[_innerIndex].3
                    var _shouldReplace = false
                    if _currentScore > _bestScore
                    {
                        _shouldReplace = true
                    }
                    else if _currentScore == _bestScore
                    {
                        let _bestName = _results[_bestIndex].2
                        let _currentName = _results[_innerIndex].2
                        if _currentName.localizedCaseInsensitiveCompare(_bestName) == .orderedAscending
                        {
                            _shouldReplace = true
                        }
                    }
                    if _shouldReplace
                    {
                        _bestIndex = _innerIndex
                    }
                    _innerIndex += 1
                }
                if _bestIndex != _outerIndex
                {
                    let _swap = _results[_outerIndex]
                    _results[_outerIndex] = _results[_bestIndex]
                    _results[_bestIndex] = _swap
                }
                _outerIndex += 1
            }
        }
        return _results
    }

    // builds the path from root to a node
    public func pathForNode(id: Int64) throws -> [(type: String, name: String)]
    {
        var _pathReversed: [(String, String)] = []
        var _current: Int64? = id
        while let _nodeId = _current
        {
            let _nodeSQL =
                """
                SELECT type, name
                FROM search_nodes
                WHERE id=?
                LIMIT 1
                """

            let _nodeStatement: Statement
            do
            {
                _nodeStatement = try database.prepare(_nodeSQL, _nodeId)
            }
            catch
            {
                let _message: String = error.localizedDescription
                throw NSError(domain: "SearchIndex", code: 30, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare node fetch: \(_message)"])
            }
            var _nodeTypeValue: String = ""
            var _nodeNameValue: String = ""
            if let _row = _nodeStatement.makeIterator().next()
            {
                if let _type = _row[0] as? String
                {
                    _nodeTypeValue = _type
                }
                if let _name = _row[1] as? String
                {
                    _nodeNameValue = _name
                }
            }
            else
            {
                _current = nil
                continue
            }
            _pathReversed.append((_nodeTypeValue, _nodeNameValue))
            let _parentSQL =
                """
                SELECT parent_id
                FROM search_edges
                WHERE child_id=?
                LIMIT 1
                """

            if let _row = (try? database.prepare(_parentSQL, _nodeId))?.makeIterator().next()
            {
                let _parentId = int64At(_row, 0)
                _current = (_parentId == 0) ? nil : _parentId
            }
            else
            {
                _current = nil
            }
        }
        var _path: [(String, String)] = []
        for _index in (0..<_pathReversed.count).reversed()
        {
            _path.append(_pathReversed[_index])
        }
        return _path
    }

    // calculates node depths from the root
    private func getDepths(userId: Int32) throws -> [Int64: Int]
    {
        // selects root folder nodes for the user
        let _rootsSQL =
            """
            SELECT n.id
            FROM search_nodes n
            WHERE n.user_id=? AND n.type='folder' AND NOT EXISTS ( SELECT 1
            FROM search_edges e
            WHERE e.child_id = n.id );
            """

        // prepares the query. means that invalid SQL is caught early
        let _statement: Statement = try database.prepare(_rootsSQL, [Int(userId)])

        // stores pending nodes for a breadth first traversal
        var _queue: [Int64] = []

        // stores the index of next node to look at
        var _queueHead: Int = 0

        // stores the depth for each visited node id
        var _visited: [Int64: Int] = [:]
        for _row in _statement
        {
            // initialises each root folder at depth zero
            let _source: Int64 = int64At(_row, 0)
            _queue.append(_source)
            _visited[_source] = 0
        }

        // processes nodes level by level
        while _queueHead < _queue.count
        {
            // removes the next node to process
            let _currentNode: Int64 = _queue[_queueHead]
            _queueHead += 1

            // reads the already known depth for this node
            let _currentDepth: Int
            if let _savedDepth: Int = _visited[_currentNode]
            {
                _currentDepth = _savedDepth
            }
            else
            {
                _currentDepth = 0
            }

            // loads all children for this node id
            let _childrenSQL =
                """
                SELECT child_id
                FROM search_edges
                WHERE parent_id=?
                """

            let _childrenStatement: Statement?
            do
            {
                _childrenStatement = try database.prepare(_childrenSQL, [_currentNode])
            }
            catch
            {
                _childrenStatement = nil
            }
            if let _childrenStatement
            {
                for _row in _childrenStatement
                {
                    // reads the child id from the edge row
                    let _neighbour: Int64 = int64At(_row, 0)
                    if _visited[_neighbour] == nil
                    {
                        // stores the first depth found for the child
                        _visited[_neighbour] = _currentDepth + 1

                        // queues the child so its children can be visited later
                        _queue.append(_neighbour)
                    }
                }
            }
        }
        return _visited
    }


    // indexes a folder and returns the node id
    private func indexFolder(at url: URL, userId: Int32, parentNodeId: Int64?) throws -> Int64?
    {
        let _name = url.lastPathComponent
        if _name.lowercased() == "usersettings"
        {
            return nil
        }
        return try findOrCreateNodeInParent(userId: userId, type: "folder", name: _name, keywords: nil, parentId: parentNodeId)
    }

    // indexes the contents of a folder node
    private func indexFolderContents(at folderURL: URL, userId: Int32, parentNodeId: Int64) throws
    {
        let _fileManager = FileManager.default
        let _resourceKeys: [URLResourceKey] = [.isDirectoryKey, .isRegularFileKey]
        let _items = {
            do {
                return Optional(try _fileManager.contentsOfDirectory(at: folderURL, includingPropertiesForKeys: _resourceKeys, options: [.skipsHiddenFiles]))
            }
            catch {
                return nil
            }
        }()
        if let _items = _items
        {
            for _item in _items
            {
                let _itemName = _item.lastPathComponent
                if _itemName.lowercased() == "usersettings" || _itemName.lowercased() == "usersettings.json"
                {
                    continue
                }
                let _resourceValues = {
                    do {
                        return Optional(try _item.resourceValues(forKeys: Set(_resourceKeys)))
                    }
                    catch {
                        return nil
                    }
                }()
                let _isDirectory: Bool
                if let _resolvedIsDirectory = _resourceValues?.isDirectory
                {
                    _isDirectory = _resolvedIsDirectory
                }
                else
                {
                    _isDirectory = false
                }
                if _isDirectory == true
                {
                    if let _folderId = try indexFolder(at: _item, userId: userId, parentNodeId: parentNodeId)
                    {
                        try indexFolderContents(at: _item, userId: userId, parentNodeId: _folderId)
                    }
                }
                else if _item.pathExtension.lowercased() == "json"
                {
                    let _setName = _item.deletingPathExtension().lastPathComponent
                    let _keywords = extractKeywords(fromSetAt: _item, setName: _setName)
                    _ = try findOrCreateNodeInParent(userId: userId, type: "set", name: _setName, keywords: _keywords, parentId: parentNodeId)
                }
            }
        }
    }

    // finds a node or creates it if missing
    private func findOrCreateNodeInParent(userId: Int32, type: String, name: String, keywords: String?, parentId: Int64?) throws -> Int64
    {
        if let _parentId = parentId
        {
            var _childIds: [Int64] = []
            let _getChildIdsSQL =
                """
                SELECT child_id
                FROM search_edges
                WHERE parent_id=?
                """

            if let _statement = try? database.prepare(_getChildIdsSQL, _parentId)
            {
                for _row in _statement
                {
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
            var _found: Int64? = nil
            for _childId in _childIds
            {
                let _checkNodeSQL =
                    """
                    SELECT id
                    FROM search_nodes
                    WHERE id=? AND user_id=? AND type=? AND name=?
                    LIMIT 1
                    """

                if let _statement = try? database.prepare(_checkNodeSQL, _childId, Int(userId), type, name)
                {
                    if let _row = _statement.makeIterator().next()
                    {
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
                if let _keywordsValue = keywords
                {
                    try updateKeywordsIfNeeded(nodeId: _id, keywords: _keywordsValue)
                }
                return _id
            }
        }
        else
        {
            var _nodeIds: [Int64] = []
            let _getNodesSQL =
                """
                SELECT id
                FROM search_nodes
                WHERE user_id=? AND type=? AND name=?
                """

            if let _statement = try? database.prepare(_getNodesSQL, Int(userId), type, name)
            {
                for _row in _statement
                {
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
            var _found: Int64? = nil
            for _nodeId in _nodeIds
            {
                let _checkChildSQL =
                    """
                    SELECT child_id
                    FROM search_edges
                    WHERE child_id=?
                    LIMIT 1
                    """

                if let _statement = try? database.prepare(_checkChildSQL, _nodeId)
                {
                    if _statement.makeIterator().next() == nil
                    {
                        _found = _nodeId
                        break
                    }
                }
            }

            if let _id = _found
            {
                if let _keywordsValue = keywords
                {
                    try updateKeywordsIfNeeded(nodeId: _id, keywords: _keywordsValue)
                }
                return _id
            }
        }

        var _nextNodeId: Int64 = 1
        if let _id = DatabaseManager.nextAvailableId(database: database, table: "search_nodes")
        {
            _nextNodeId = _id
        }
        let _insertNode =
            """
            INSERT INTO search_nodes (id, user_id, type, name, keywords)
            VALUES (?,?,?,?,?);
            """

        do
        {
            try database.run(_insertNode, _nextNodeId, Int(userId), type, name, keywords)
        }
        catch
        {
            let _message: String = error.localizedDescription
            throw NSError(domain: "SearchIndex", code: 8, userInfo: [NSLocalizedDescriptionKey: "Failed to insert node: \(_message)"])
        }
        let _nodeId = _nextNodeId
        if let _parentId = parentId
        {
            let _insertEdge =
                """
                INSERT OR IGNORE INTO search_edges (parent_id, child_id)
                VALUES (?,?);
                """

            do {
                _ = try database.run(_insertEdge, _parentId, _nodeId)
            }
            catch {
                _ = error
            }
        }
        return _nodeId
    }

    // updates keywords only when they change
    private func updateKeywordsIfNeeded(nodeId: Int64, keywords: String) throws
    {
        let _select =
            """
            SELECT keywords
            FROM search_nodes
            WHERE id=?
            """

        if let _statement = try? database.prepare(_select, nodeId)
        {
            var _current: String? = nil
            if let _row = _statement.makeIterator().next()
            {
                if let _keywordsValue = _row[0] as? String
                {
                    _current = _keywordsValue
                }
            }
            if _current == keywords
            {
                return
            }
        }
        let _update =
            """
            UPDATE search_nodes
            SET keywords=?, updated_at=(strftime('%Y-%m-%dT%H:%M:%fZ','now'))
            WHERE id=?;
            """

        do {
            _ = try database.run(_update, keywords, nodeId)
        }
        catch {
            _ = error
        }
    }

    // resolves a user id from a username
    private func userId(for username: String, database: Connection) throws -> Int32
    {
        let _sql =
            """
            SELECT id
            FROM users
            WHERE username=?
            LIMIT 1
            """

        let _statement: Statement
        do
        {
            _statement = try database.prepare(_sql, [username])
        }
        catch
        {
            let _message: String = error.localizedDescription
            throw NSError(domain: "SearchIndex", code: 9, userInfo: [NSLocalizedDescriptionKey: "Failed to prepare user id query: \(_message)"])
        }
        if let _row = _statement.makeIterator().next()
        {
            if let _id64 = _row[0] as? Int64
            {
                return Int32(_id64)
            }
            if let _id = _row[0] as? Int
            {
                return Int32(_id)
            }
        }
        throw NSError(domain: "SearchIndex", code: 10, userInfo: [NSLocalizedDescriptionKey: "No such user: \(username)"])
    }


    // extracts keywords from a set json file
    private func extractKeywords(fromSetAt url: URL, setName: String) -> String
    {
        var _tokens: [String] = []
        let _setNameTokens = tokenize(setName)
        for _token in _setNameTokens
        {
            _tokens.append(_token)
        }
        let _data = {
            do {
                return Optional(try Data(contentsOf: url))
            }
            catch {
                return nil
            }
        }()
        if let _data = _data
        {
            let _jsonObject = {
                do {
                    return Optional(try JSONSerialization.jsonObject(with: _data, options: []))
                }
                catch {
                    return nil
                }
            }()
            if let _jsonObject = _jsonObject
            {
                if let _dictionary = _jsonObject as? [String: Any]
                {
                    if let _cards = _dictionary["cards"] as? [[String: Any]]
                    {
                        for _card in _cards
                        {
                            if let _termText = _card["term"] as? String
                            {
                                let _termTokens = tokenize(_termText)
                                for _termToken in _termTokens
                                {
                                    _tokens.append(_termToken)
                                }
                            }
                            if let _definitionText = _card["definition"] as? String
                            {
                                let _defTokens = tokenize(_definitionText)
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

        var _result = ""
        for _index in 0..<_deduped.count
        {
            if _index > 0
            {
                _result += " "
            }
            _result += _deduped[_index]
        }
        return _result
    }

    // splits a string into searchable tokens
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
                if let _number = Int(_word)
                {
                    _result.append(String(_number))
                }
            }
        }
        return _result
    }


    // reads an int64 value from a database row
    private func int64At(_ row: DatabaseRow, _ idx: Int) -> Int64
    {
        if let _value = row[idx] as? Int64
        {
            return _value
        }
        if let _value = row[idx] as? Int
        {
            return Int64(_value)
        }
        return 0
    }

    // reads a string value from a database row
    private func stringAt(_ row: DatabaseRow, _ idx: Int) -> String
    {
        if let _text = row[idx] as? String
        {
            return _text
        }
        return ""
    }
}
