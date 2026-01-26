import Foundation
import SQLite

// handles database errors
enum BlocksPersistenceError: Error
{
    case databaseError(String)

    var message: String
    {
        switch self
        {
        case .databaseError(let msg):
            return msg
        }
    }
}

// manages blocks session data
final class BlocksSessionDAO
{
    static let shared = BlocksSessionDAO()

    private init() {}

    func startSession(userId: Int, setId: Int) -> Int64?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }

        // create database connection
        guard let db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return nil
        }

        // enable foreign keys
        _ = try? db.run("PRAGMA foreign_keys = ON;")

        // check for existing open session
        let selectSQL =
        """
        SELECT id
        FROM blocks_sessions
        WHERE user_id=? AND set_id=? AND ended_at IS NULL
        LIMIT 1
        """
        var existingId: Int64 = 0

        let selectStmt = try? db.prepare(selectSQL, userId, setId)
        if let row = selectStmt?.makeIterator().next()
        {
            // read column value
            if let id = row[0] as? Int64
            {
                existingId = id
            }
            else if let id = row[0] as? Int
            {
                existingId = Int64(id)
            }
        }

        if existingId != 0
        {
            return existingId
        }

        // create new session if none exists
        let nextId = DatabaseManager.nextAvailableId(db: db, table: "blocks_sessions") ?? 1
        let insertSQL =
        """
        INSERT INTO blocks_sessions (id, user_id, set_id, started_at, score, blocks_placed, lines_cleared)
        VALUES (?, ?, ?, ?, 0, 0, 0)
        """

        do
        {
            let now = ISO8601DateFormatter().string(from: Date())
            try db.run(insertSQL, nextId, userId, setId, now)
            return nextId
        }
        catch
        {
            print("[Blocks][DAO ERROR] Failed to create session")
            return nil
        }
    }

    // end the active session for user and set
    func endSession(userId: Int, setId: Int)
    {
        DatabaseManager.databaseQueue.async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
                return
            }

            // create database connection
            guard let db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                print("[Blocks][DAO ERROR] Failed to open database")
                return
            }

            // enable foreign keys
            _ = try? db.run("PRAGMA foreign_keys = ON;")

            // find the open session
            let selectSQL = "SELECT id FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var sessionId: Int64 = 0

            let selectStmt = try? db.prepare(selectSQL, userId, setId)
            if let row = selectStmt?.makeIterator().next()
            {
                // read column value
                if let id = row[0] as? Int64
                {
                    sessionId = id
                }
                else if let id = row[0] as? Int
                {
                    sessionId = Int64(id)
                }
            }

            guard sessionId != 0
            else
            {
                return
            }

            // update session end time
            let updateSQL =
            """
            UPDATE blocks_sessions
            SET ended_at=?
            WHERE id=?
            """
            let now = ISO8601DateFormatter().string(from: Date())
            _ = try? db.run(updateSQL, now, sessionId)
        }
    }

    // MARK: - Session Updates

    // update session stats during gameplay
    func updateSessionStats(userId: Int, setId: Int, score: Int, blocksPlaced: Int, linesCleared: Int)
    {
        DatabaseManager.databaseQueue.async
        {
            do
            {
                _ = try DatabaseManager.ensureDatabaseExists()
            }
            catch
            {
                print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
                return
            }

            // create database connection
            guard let db = try? Connection(DatabaseManager.databaseURL.path) else
            {
                print("[Blocks][DAO ERROR] Failed to open database")
                return
            }

            // enable foreign keys
            _ = try? db.run("PRAGMA foreign_keys = ON;")

            // find the open session
            let selectSQL = "SELECT id FROM blocks_sessions WHERE user_id=? AND set_id=? AND ended_at IS NULL LIMIT 1;"
            var sessionId: Int64 = 0

            let selectStmt = try? db.prepare(selectSQL, userId, setId)
            if let row = selectStmt?.makeIterator().next()
            {
                // read column value
                if let id = row[0] as? Int64
                {
                    sessionId = id
                }
                else if let id = row[0] as? Int
                {
                    sessionId = Int64(id)
                }
            }

            guard sessionId != 0
            else
            {
                return
            }

            // update the stats
            let updateSQL =
            """
            UPDATE blocks_sessions
            SET score=?, blocks_placed=?, lines_cleared=?
            WHERE id=?
            """
            _ = try? db.run(updateSQL, score, blocksPlaced, linesCleared, sessionId)
        }
    }
    
    // MARK: - High Score Queries
    
    // get the high score for a user and set
    func getHighScore(userId: Int, setId: Int) -> Int
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return 0
        }
        
        // create database connection
        guard let db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return 0
        }
        
        // enable foreign keys
        _ = try? db.run("PRAGMA foreign_keys = ON;")
        
        // execute select query
        let selectSQL = """
            SELECT MAX(score)
            FROM blocks_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
            """
        
        var highScore: Int = 0
        let stmt = try? db.prepare(selectSQL, userId, setId)
        if let row = stmt?.makeIterator().next()
        {
            // read column value
            if let score = row[0] as? Int64
            {
                highScore = Int(score)
            }
            else if let score = row[0] as? Int
            {
                highScore = score
            }
        }
        
        return highScore
    }
    
    // get session statistics for a user and set
    func getSessionStats(userId: Int, setId: Int) -> (totalSessions: Int, avgScore: Double, bestScore: Int)
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return (0, 0.0, 0)
        }
        
        // create database connection
        guard let db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return (0, 0.0, 0)
        }
        
        // enable foreign keys
        _ = try? db.run("PRAGMA foreign_keys = ON;")
        
        // execute select query
        var totalSessions: Int = 0
        var avgScore: Double = 0.0
        var bestScore: Int = 0
        
        let selectSQL = """
            SELECT 
                COUNT(*) as total_sessions,
                AVG(score) as avgscore,
                MAX(score) as bestscore
            FROM blocks_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        
        let stmt = try? db.prepare(selectSQL, userId, setId)
        if let row = stmt?.makeIterator().next()
        {
            // read column values
            if let total = row[0] as? Int64
            {
                totalSessions = Int(total)
            }
            else if let total = row[0] as? Int
            {
                totalSessions = total
            }

            if let avg = row[1] as? Double
            {
                avgScore = avg
            }
            else if let avg = row[1] as? Int64
            {
                avgScore = Double(avg)
            }
            else if let avg = row[1] as? Int
            {
                avgScore = Double(avg)
            }

            if let best = row[2] as? Int64
            {
                bestScore = Int(best)
            }
            else if let best = row[2] as? Int
            {
                bestScore = best
            }
        }
        
        return (totalSessions, avgScore, bestScore)
    }
    
    // MARK: - Transactional Session Completion
    
    // complete a session using an existing database connection (for use with GameSessionTracker)
    func completeSessionWithConnection(
        db: Connection,
        userId: Int,
        setId: Int,
        finalScore: Int,
        blocksPlaced: Int,
        linesCleared: Int,
        hintsUsed: Int,
        questionsCorrect: Int,
        questionsTotal: Int,
        placementData: String
    ) -> Swift.Result<Int64, BlocksPersistenceError>
    {
        let db = db
        var sessionId: Int64 = 0
        let now = ISO8601DateFormatter().string(from: Date())

        do
        {
            // use transaction for atomic operations
            try db.transaction
            {
                // find open session if exists
                let selectSessionSQL = """
                    SELECT id
                    FROM blocks_sessions
                    WHERE user_id=? AND set_id=? AND ended_at IS NULL
                    LIMIT 1
                    """

                if let row = try db.prepare(selectSessionSQL, userId, setId).makeIterator().next()
                {
                    if let id = row[0] as? Int64
                    {
                        sessionId = id
                    }
                    else if let id = row[0] as? Int
                    {
                        sessionId = Int64(id)
                    }
                }

                // create new session if none exists with empty values
                if sessionId == 0
                {
                    let nextId = DatabaseManager.nextAvailableId(db: db, table: "blocks_sessions") ?? 1
                    let insertSessionSQL =
                    """
                    INSERT INTO blocks_sessions (id, user_id, set_id, started_at, score, blocks_placed, lines_cleared, hints_used, questions_correct, questions_total, placement_data)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """
                    try db.run(insertSessionSQL, nextId, userId, setId, now, finalScore, blocksPlaced, linesCleared, hintsUsed, questionsCorrect, questionsTotal, placementData)
                    sessionId = nextId
                }

                // update session with final stats
                let updateSessionSQL =
                """
                UPDATE blocks_sessions
                SET score=?, blocks_placed=?, lines_cleared=?,
                    hints_used=?, questions_correct=?, questions_total=?,
                    placement_data=?, ended_at=?
                WHERE id=?;
                """

                try db.run(updateSessionSQL, finalScore, blocksPlaced, linesCleared, hintsUsed, questionsCorrect, questionsTotal, placementData, now, sessionId)

               
                // update set progress count
                let checkExistsSQL =
                """
                SELECT id
                FROM set_progress
                WHERE user_id=? AND set_id=?
                LIMIT 1
                """

                let exists = (try db.prepare(checkExistsSQL, userId, setId).makeIterator().next() != nil)

                if exists
                {
                    let updateSQL =
                    """
                    UPDATE set_progress
                    SET sessions_count_blocks = sessions_count_blocks + 1, last_reviewed_at=?
                    WHERE user_id=? AND set_id=?
                    """
                    try db.run(updateSQL, now, userId, setId)
                }
                else
                {
                    let insertSQL =
                    """
                    INSERT INTO set_progress (user_id, set_id, last_reviewed_at, sessions_count_blocks)
                    VALUES (?,?,?,1)
                    """
                    try db.run(insertSQL, userId, setId, now)
                }
            }

            

            return .success(sessionId)
        }
        catch
        {
            return .failure(.databaseError("Failed to save Blocks session: \(error.localizedDescription)"))
        }
    }
    
    // complete a session with final stats in a single transaction (opens its own DB connection)
    func completeSession(
        userId: Int,
        setId: Int,
        finalScore: Int,
        blocksPlaced: Int,
        linesCleared: Int,
        hintsUsed: Int,
        questionsCorrect: Int,
        questionsTotal: Int,
        placementData: String
    ) -> Swift.Result<Int64, BlocksPersistenceError>
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return .failure(.databaseError("Database initialization failed: \(error.localizedDescription)"))
        }
        
        // create database connection
        guard let db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            return .failure(.databaseError("Failed to open database"))
        }
        
        return completeSessionWithConnection(
            db: db,
            userId: userId,
            setId: setId,
            finalScore: finalScore,
            blocksPlaced: blocksPlaced,
            linesCleared: linesCleared,
            hintsUsed: hintsUsed,
            questionsCorrect: questionsCorrect,
            questionsTotal: questionsTotal,
            placementData: placementData
        )
    }
    
    // MARK: - Analytics Queries
    
    // get aggregated placement heat map data for a user and set
    func getPlacementHeatMapData(userId: Int, setId: Int) -> [[Int]]
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return Array(repeating: Array(repeating: 0, count: 10), count: 10)
        }
        
        // create database connection
        guard let db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return Array(repeating: Array(repeating: 0, count: 10), count: 10)
        }
        
        // enable foreign keys
        _ = try? db.run("PRAGMA foreign_keys = ON;")
        
        // execute select query and iterate results
        var heatMap = Array(repeating: Array(repeating: 0, count: 10), count: 10)
        
        let selectSQL = setId == 0
            ? """
                SELECT placement_data
                FROM blocks_sessions
                WHERE user_id=? AND ended_at IS NOT NULL AND placement_data IS NOT NULL
                """
            : """
                SELECT placement_data
                FROM blocks_sessions
                WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL AND placement_data IS NOT NULL
                """
        
        // handle different query parameters based on setId
        if setId == 0
        {
            if let stmt = try? db.prepare(selectSQL, userId)
            {
                for row in stmt
                {
                    // read column value
                    if let jsonString = row[0] as? String
                    {
                        if let tracker = PlacementTracker.fromJSON(jsonString)
                        {
                            let sessionHeatMap = tracker.getHeatMapData()
                            for rowIndex in 0..<10
                            {
                                for col in 0..<10
                                {
                                    heatMap[rowIndex][col] += sessionHeatMap[rowIndex][col]
                                }
                            }
                        }
                    }
                }
            }
        }
        else
        {
            if let stmt = try? db.prepare(selectSQL, userId, setId)
            {
                for row in stmt
                {
                    // read column value
                    if let jsonString = row[0] as? String
                    {
                        if let tracker = PlacementTracker.fromJSON(jsonString)
                        {
                            let sessionHeatMap = tracker.getHeatMapData()
                            for rowIndex in 0..<10
                            {
                                for col in 0..<10
                                {
                                    heatMap[rowIndex][col] += sessionHeatMap[rowIndex][col]
                                }
                            }
                        }
                    }
                }
            }
        }
        
        return heatMap
    }
    
    // get comprehensive analytics data for a user and set
    func getAnalyticsData(userId: Int, setId: Int) -> BlocksAnalyticsData?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }
        
        // create database connection
        guard let db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return nil
        }
        
        // enable foreign keys
        _ = try? db.run("PRAGMA foreign_keys = ON;")
        
         // execute select query. get aggregated stats.
        let statsSQL = setId == 0 ? """
            SELECT COUNT(*) as total_sessions, AVG(score) as avgscore, MAX(score) as bestscore, SUM(blocks_placed) as total_blocks, SUM(lines_cleared) as total_lines, SUM(hints_used) as total_hints, SUM(questions_correct) as total_correct, SUM(questions_total) as total_questions
            FROM blocks_sessions
            WHERE user_id=? AND ended_at IS NOT NULL;
        """ : """
            SELECT COUNT(*) as total_sessions, AVG(score) as avgscore, MAX(score) as bestscore, SUM(blocks_placed) as total_blocks, SUM(lines_cleared) as total_lines, SUM(hints_used) as total_hints, SUM(questions_correct) as total_correct, SUM(questions_total) as total_questions
            FROM blocks_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL;
        """
        
        var totalSessions = 0
        var averageScore = 0.0
        var bestScore = 0
        var totalBlocksPlaced = 0
        var totalLinesCleared = 0
        var totalHintsUsed = 0
        var totalQuestionsCorrect = 0
        var totalQuestionsAsked = 0
        
        if setId == 0
        {
            let stmt = try? db.prepare(statsSQL, userId)
            if let row = stmt?.makeIterator().next()
            {
                // read column values
                if let total = row[0] as? Int64
                {
                    totalSessions = Int(total)
                }
                else if let total = row[0] as? Int
                {
                    totalSessions = total
                }

                if let avg = row[1] as? Double
                {
                    averageScore = avg
                }
                else if let avg = row[1] as? Int64
                {
                    averageScore = Double(avg)
                }
                else if let avg = row[1] as? Int
                {
                    averageScore = Double(avg)
                }

                if let best = row[2] as? Int64
                {
                    bestScore = Int(best)
                }
                else if let best = row[2] as? Int
                {
                    bestScore = best
                }

                if let blocks = row[3] as? Int64
                {
                    totalBlocksPlaced = Int(blocks)
                }
                else if let blocks = row[3] as? Int
                {
                    totalBlocksPlaced = blocks
                }

                if let lines = row[4] as? Int64
                {
                    totalLinesCleared = Int(lines)
                }
                else if let lines = row[4] as? Int
                {
                    totalLinesCleared = lines
                }

                if let hints = row[5] as? Int64
                {
                    totalHintsUsed = Int(hints)
                }
                else if let hints = row[5] as? Int
                {
                    totalHintsUsed = hints
                }

                if let correct = row[6] as? Int64
                {
                    totalQuestionsCorrect = Int(correct)
                }
                else if let correct = row[6] as? Int
                {
                    totalQuestionsCorrect = correct
                }

                if let total = row[7] as? Int64
                {
                    totalQuestionsAsked = Int(total)
                }
                else if let total = row[7] as? Int
                {
                    totalQuestionsAsked = total
                }
            }
        }
        else
        {
            let stmt = try? db.prepare(statsSQL, userId, setId)
            if let row = stmt?.makeIterator().next()
            {
                // read column values
                if let total = row[0] as? Int64
                {
                    totalSessions = Int(total)
                }
                else if let total = row[0] as? Int
                {
                    totalSessions = total
                }

                if let avg = row[1] as? Double
                {
                    averageScore = avg
                }
                else if let avg = row[1] as? Int64
                {
                    averageScore = Double(avg)
                }
                else if let avg = row[1] as? Int
                {
                    averageScore = Double(avg)
                }

                if let best = row[2] as? Int64
                {
                    bestScore = Int(best)
                }
                else if let best = row[2] as? Int
                {
                    bestScore = best
                }

                if let blocks = row[3] as? Int64
                {
                    totalBlocksPlaced = Int(blocks)
                }
                else if let blocks = row[3] as? Int
                {
                    totalBlocksPlaced = blocks
                }

                if let lines = row[4] as? Int64
                {
                    totalLinesCleared = Int(lines)
                }
                else if let lines = row[4] as? Int
                {
                    totalLinesCleared = lines
                }

                if let hints = row[5] as? Int64
                {
                    totalHintsUsed = Int(hints)
                }
                else if let hints = row[5] as? Int
                {
                    totalHintsUsed = hints
                }

                if let correct = row[6] as? Int64
                {
                    totalQuestionsCorrect = Int(correct)
                }
                else if let correct = row[6] as? Int
                {
                    totalQuestionsCorrect = correct
                }

                if let total = row[7] as? Int64
                {
                    totalQuestionsAsked = Int(total)
                }
                else if let total = row[7] as? Int
                {
                    totalQuestionsAsked = total
                }
            }
        }
        
        // get heat map data
        let heatMapData = getPlacementHeatMapData(userId: userId, setId: setId)

        // get score progression (last 20 sessions)
        let progressionSQL = setId == 0 ? """
            SELECT score FROM blocks_sessions 
            WHERE user_id=? AND ended_at IS NOT NULL 
            ORDER BY ended_at DESC 
            LIMIT 20;
        """ : """
            SELECT score FROM blocks_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL 
            ORDER BY ended_at DESC 
            LIMIT 20;
        """
        
        var scoreProgression: [Int] = []
        if setId == 0
        {
            if let stmt = try? db.prepare(progressionSQL, userId)
            {
                for row in stmt
                {
                    if let score = row[0] as? Int64
                    {
                        scoreProgression.append(Int(score))
                    }
                    else if let score = row[0] as? Int
                    {
                        scoreProgression.append(score)
                    }
                }
            }
        }
        else
        {
            if let stmt = try? db.prepare(progressionSQL, userId, setId)
            {
                for row in stmt
                {
                    if let score = row[0] as? Int64
                    {
                        scoreProgression.append(Int(score))
                    }
                    else if let score = row[0] as? Int
                    {
                        scoreProgression.append(score)
                    }
                }
            }
        }
        
         // get recent sessions
        let recentSQL = setId == 0 ? """
            SELECT id, score, blocks_placed, lines_cleared, hints_used, 
                   questions_correct, questions_total, started_at, ended_at
            FROM blocks_sessions 
            WHERE user_id=? AND ended_at IS NOT NULL 
            ORDER BY ended_at DESC 
            LIMIT 10;
        """ : """
            SELECT id, score, blocks_placed, lines_cleared, hints_used, 
                   questions_correct, questions_total, started_at, ended_at
            FROM blocks_sessions 
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL 
            ORDER BY ended_at DESC 
            LIMIT 10;
        """
        
        var recentSessions: [BlocksSessionSummary] = []
        if setId == 0
        {
            if let stmt = try? db.prepare(recentSQL, userId)
            {
                for row in stmt
                {
                    // read column values
                    var sessionId: Int64 = 0
                    if let id = row[0] as? Int64
                    {
                        sessionId = id
                    }
                    else if let id = row[0] as? Int
                    {
                        sessionId = Int64(id)
                    }

                    var score = 0
                    if let s = row[1] as? Int64
                    {
                        score = Int(s)
                    }
                    else if let s = row[1] as? Int
                    {
                        score = s
                    }

                    var blocksPlaced = 0
                    if let b = row[2] as? Int64
                    {
                        blocksPlaced = Int(b)
                    }
                    else if let b = row[2] as? Int
                    {
                        blocksPlaced = b
                    }

                    var linesCleared = 0
                    if let l = row[3] as? Int64
                    {
                        linesCleared = Int(l)
                    }
                    else if let l = row[3] as? Int
                    {
                        linesCleared = l
                    }

                    var hintsUsed = 0
                    if let h = row[4] as? Int64
                    {
                        hintsUsed = Int(h)
                    }
                    else if let h = row[4] as? Int
                    {
                        hintsUsed = h
                    }
                    
                    var questionsCorrect = 0
                    if let q = row[5] as? Int64
                    {
                        questionsCorrect = Int(q)
                    }
                    else if let q = row[5] as? Int
                    {
                        questionsCorrect = q
                    }

                    var questionsTotal = 0
                    if let q = row[6] as? Int64
                    {
                        questionsTotal = Int(q)
                    }
                    else if let q = row[6] as? Int
                    {
                        questionsTotal = q
                    }

                    let startedAtString = row[7] as? String ?? ""
                    let endedAtString = row[8] as? String ?? ""

                    let formatter = ISO8601DateFormatter()
                    let startedAt = formatter.date(from: startedAtString) ?? Date()
                    let endedAt = formatter.date(from: endedAtString) ?? Date()
                    let duration = endedAt.timeIntervalSince(startedAt)

                    let session = BlocksSessionSummary(
                        sessionId: sessionId,
                        score: score,
                        blocksPlaced: blocksPlaced,
                        linesCleared: linesCleared,
                        hintsUsed: hintsUsed,
                        questionsCorrect: questionsCorrect,
                        questionsTotal: questionsTotal,
                        sessionDate: endedAt,
                        duration: duration
                    )
                    recentSessions.append(session)
                }
            }
        }
        else
        {
            if let stmt = try? db.prepare(recentSQL, userId, setId)
            {
                for row in stmt
                {
                    // read column values
                    var sessionId: Int64 = 0
                    if let id = row[0] as? Int64
                    {
                        sessionId = id
                    }
                    else if let id = row[0] as? Int
                    {
                        sessionId = Int64(id)
                    }

                    var score = 0
                    if let s = row[1] as? Int64
                    {
                        score = Int(s)
                    }
                    else if let s = row[1] as? Int
                    {
                        score = s
                    }

                    var blocksPlaced = 0
                    if let b = row[2] as? Int64
                    {
                        blocksPlaced = Int(b)
                    }
                    else if let b = row[2] as? Int
                    {
                        blocksPlaced = b
                    }

                    var linesCleared = 0
                    if let l = row[3] as? Int64
                    {
                        linesCleared = Int(l)
                    }
                    else if let l = row[3] as? Int
                    {
                        linesCleared = l
                    }

                    var hintsUsed = 0
                    if let h = row[4] as? Int64
                    {
                        hintsUsed = Int(h)
                    }
                    else if let h = row[4] as? Int
                    {
                        hintsUsed = h
                    }
                    
                    var questionsCorrect = 0
                    if let q = row[5] as? Int64
                    {
                        questionsCorrect = Int(q)
                    }
                    else if let q = row[5] as? Int
                    {
                        questionsCorrect = q
                    }

                    var questionsTotal = 0
                    if let q = row[6] as? Int64
                    {
                        questionsTotal = Int(q)
                    }
                    else if let q = row[6] as? Int
                    {
                        questionsTotal = q
                    }

                    let startedAtString = row[7] as? String ?? ""
                    let endedAtString = row[8] as? String ?? ""

                    let formatter = ISO8601DateFormatter()
                    let startedAt = formatter.date(from: startedAtString) ?? Date()
                    let endedAt = formatter.date(from: endedAtString) ?? Date()
                    let duration = endedAt.timeIntervalSince(startedAt)

                    let session = BlocksSessionSummary(
                        sessionId: sessionId,
                        score: score,
                        blocksPlaced: blocksPlaced,
                        linesCleared: linesCleared,
                        hintsUsed: hintsUsed,
                        questionsCorrect: questionsCorrect,
                        questionsTotal: questionsTotal,
                        sessionDate: endedAt,
                        duration: duration
                    )
                    recentSessions.append(session)
                }
            }
        }
        
        return BlocksAnalyticsData(
            totalSessions: totalSessions,
            averageScore: averageScore,
            bestScore: bestScore,
            totalBlocksPlaced: totalBlocksPlaced,
            totalLinesCleared: totalLinesCleared,
            totalHintsUsed: totalHintsUsed,
            totalQuestionsCorrect: totalQuestionsCorrect,
            totalQuestionsAsked: totalQuestionsAsked,
            heatMapData: heatMapData,
            scoreProgression: scoreProgression.reversed(), // show oldest to newest
            recentSessions: recentSessions
        )
    }
    
    // get all sessions for a user and set
    func getAllSessions(userId: Int, setId: Int) -> [BlocksSessionSummary]
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return []
        }
        
        // create database connection
        guard let db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return []
        }
        
        // enable foreign keys
        _ = try? db.run("PRAGMA foreign_keys = ON;")
        
        // get all sessions
        var sessions: [BlocksSessionSummary] = []

        let sessionsSQL = setId == 0 ? """
            SELECT id, score, blocks_placed, lines_cleared, hints_used, questions_correct, questions_total, started_at, ended_at
            FROM blocks_sessions
            WHERE user_id=? AND ended_at IS NOT NULL
            ORDER BY started_at DESC;
        """ : """
            SELECT id, score, blocks_placed, lines_cleared, hints_used, questions_correct, questions_total, started_at, ended_at
            FROM blocks_sessions
            WHERE user_id=? AND set_id=? AND ended_at IS NOT NULL
            ORDER BY started_at DESC;
        """
        
        if setId == 0
        {
            if let stmt = try? db.prepare(sessionsSQL, userId)
            {
                for row in stmt
                {
                    // read column values
                    var sessionId: Int64 = 0
                    if let id = row[0] as? Int64
                    {
                        sessionId = id
                    }
                    else if let id = row[0] as? Int
                    {
                        sessionId = Int64(id)
                    }

                    var score = 0
                    if let s = row[1] as? Int64
                    {
                        score = Int(s)
                    }
                    else if let s = row[1] as? Int
                    {
                        score = s
                    }

                    var blocksPlaced = 0
                    if let b = row[2] as? Int64
                    {
                        blocksPlaced = Int(b)
                    }
                    else if let b = row[2] as? Int
                    {
                        blocksPlaced = b
                    }

                    var linesCleared = 0
                    if let l = row[3] as? Int64
                    {
                        linesCleared = Int(l)
                    }
                    else if let l = row[3] as? Int
                    {
                        linesCleared = l
                    }

                    var hintsUsed = 0
                    if let h = row[4] as? Int64
                    {
                        hintsUsed = Int(h)
                    }
                    else if let h = row[4] as? Int
                    {
                        hintsUsed = h
                    }
                    
                    var questionsCorrect = 0
            if let q = row[5] as? Int64
            {
                questionsCorrect = Int(q)
            }
            else if let q = row[5] as? Int
            {
                questionsCorrect = q
            }

            var questionsTotal = 0
            if let q = row[6] as? Int64
            {
                questionsTotal = Int(q)
            }
            else if let q = row[6] as? Int
            {
                questionsTotal = q
            }
                    
                    var startDate = Date()
                    if let startString = row[7] as? String
                    {
                        if let date = ISO8601DateFormatter().date(from: startString)
                        {
                            startDate = date
                        }
                    }
                    
                    var duration: TimeInterval?
                    if let endString = row[8] as? String
                    {
                        if let date = ISO8601DateFormatter().date(from: endString)
                        {
                            duration = date.timeIntervalSince(startDate)
                        }
                    }
                    
                    sessions.append(BlocksSessionSummary(
                        sessionId: sessionId,
                        score: score,
                        blocksPlaced: blocksPlaced,
                        linesCleared: linesCleared,
                        hintsUsed: hintsUsed,
                        questionsCorrect: questionsCorrect,
                        questionsTotal: questionsTotal,
                        sessionDate: startDate,
                        duration: duration
                    ))
                }
            }
        }
        else
        {
            if let stmt = try? db.prepare(sessionsSQL, userId, setId)
            {
                for row in stmt
                {
                    // read column values
                    var sessionId: Int64 = 0
                    if let id = row[0] as? Int64
                    {
                        sessionId = id
                    }
                    else if let id = row[0] as? Int
                    {
                        sessionId = Int64(id)
                    }

                    var score = 0
                    if let s = row[1] as? Int64
                    {
                        score = Int(s)
                    }
                    else if let s = row[1] as? Int
                    {
                        score = s
                    }

                    var blocksPlaced = 0
                    if let b = row[2] as? Int64
                    {
                        blocksPlaced = Int(b)
                    }
                    else if let b = row[2] as? Int
                    {
                        blocksPlaced = b
                    }

                    var linesCleared = 0
                    if let l = row[3] as? Int64
                    {
                        linesCleared = Int(l)
                    }
                    else if let l = row[3] as? Int
                    {
                        linesCleared = l
                    }

                    var hintsUsed = 0
                    if let h = row[4] as? Int64
                    {
                        hintsUsed = Int(h)
                    }
                    else if let h = row[4] as? Int
                    {
                        hintsUsed = h
                    }
                    
                    var questionsCorrect = 0
            if let q = row[5] as? Int64
            {
                questionsCorrect = Int(q)
            }
            else if let q = row[5] as? Int
            {
                questionsCorrect = q
            }

            var questionsTotal = 0
            if let q = row[6] as? Int64
            {
                questionsTotal = Int(q)
            }
            else if let q = row[6] as? Int
            {
                questionsTotal = q
            }
                    
                    var startDate = Date()
                    if let startString = row[7] as? String
                    {
                        if let date = ISO8601DateFormatter().date(from: startString)
                        {
                            startDate = date
                        }
                    }
                    
                    var duration: TimeInterval?
                    if let endString = row[8] as? String
                    {
                        if let date = ISO8601DateFormatter().date(from: endString)
                        {
                            duration = date.timeIntervalSince(startDate)
                        }
                    }
                    
                    sessions.append(BlocksSessionSummary(
                        sessionId: sessionId,
                        score: score,
                        blocksPlaced: blocksPlaced,
                        linesCleared: linesCleared,
                        hintsUsed: hintsUsed,
                        questionsCorrect: questionsCorrect,
                        questionsTotal: questionsTotal,
                        sessionDate: startDate,
                        duration: duration
                    ))
                }
            }
        }
        
        return sessions
    }
    
    // get detailed information for a specific session
    func getSessionDetail(sessionId: Int64) -> BlocksSessionDetail?
    {
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            print("[Blocks][DAO ERROR] Database ensure failed: \(error)")
            return nil
        }
        
        // create database connection
        guard let db = try? Connection(DatabaseManager.databaseURL.path) else
        {
            print("[Blocks][DAO ERROR] Failed to open database")
            return nil
        }
        
        // enable foreign keys
        _ = try? db.run("PRAGMA foreign_keys = ON;")
        
        // get session details
        let detailSQL = """
            SELECT score, blocks_placed, lines_cleared, hints_used, questions_correct, questions_total, started_at, ended_at, placement_data
            FROM blocks_sessions
            WHERE id=?
            """
        
        let stmt = try? db.prepare(detailSQL, sessionId)
        if let row = stmt?.makeIterator().next()
        {
            //reading column values using row index 
            var score = 0
            if let s = row[0] as? Int64
            {
                score = Int(s)
            }
            else if let s = row[0] as? Int
            {
                score = s
            }
            
            var blocksPlaced = 0
            if let b = row[1] as? Int64
            {
                blocksPlaced = Int(b)
            }
            else if let b = row[1] as? Int
            {
                blocksPlaced = b
            }
            
            var linesCleared = 0
            if let l = row[2] as? Int64
            {
                linesCleared = Int(l)
            }
            else if let l = row[2] as? Int
            {
                linesCleared = l
            }
            
            var hintsUsed = 0
            if let h = row[3] as? Int64
            {
                hintsUsed = Int(h)
            }
            else if let h = row[3] as? Int
            {
                hintsUsed = h
            }
            
            var questionsCorrect = 0
            if let q = row[4] as? Int64
            {
                questionsCorrect = Int(q)
            }
            else if let q = row[4] as? Int
            {
                questionsCorrect = q
            }
            
            var questionsTotal = 0
            if let q = row[5] as? Int64
            {
                questionsTotal = Int(q)
            }
            else if let q = row[5] as? Int
            {
                questionsTotal = q
            }
            
            var startDate = Date()
            if let startString = row[6] as? String
            {
                if let date = ISO8601DateFormatter().date(from: startString)
                {
                    startDate = date
                }
            }
            
            var endDate: Date?
            var duration: TimeInterval?
            if let endString = row[7] as? String
            {
                if let date = ISO8601DateFormatter().date(from: endString)
                {
                    endDate = date
                    duration = date.timeIntervalSince(startDate)
                }
            }
            
            let placementData = row[8] as? String
            
            let accuracy = questionsTotal > 0 ? Double(questionsCorrect) / Double(questionsTotal) : 0.0
            let hintsEfficiency = blocksPlaced > 0 ? Double(hintsUsed) / Double(blocksPlaced) : 0.0
            
            let result = BlocksSessionDetail(
                sessionId: sessionId,
                score: score,
                blocksPlaced: blocksPlaced,
                linesCleared: linesCleared,
                hintsUsed: hintsUsed,
                questionsCorrect: questionsCorrect,
                questionsTotal: questionsTotal,
                startDate: startDate,
                endDate: endDate,
                duration: duration,
                placementData: placementData,
                accuracy: accuracy,
                hintsEfficiency: hintsEfficiency
            )
            
            return result
        }
        
        return nil
    }
}
