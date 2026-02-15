import SwiftUI
import SQLite

// loads blocks summary
func loadBlocksSummary(userId: Int, setId: Int, blocksPlaced: Int, linesCleared: Int, finalScore: Int, onComplete: @escaping (BlocksSummary) -> Void) //OBJECTIVE GM-3.1
{
    let _fallbackSummary = BlocksSummary(totalBlocksPlaced: blocksPlaced, totalLinesCleared: linesCleared, finalScore: finalScore, sessionsCountBlocks: 0, avgTimeTakenBlocks: 0.0)

    do
    {
        _ = try DatabaseManager.checkIfDatabaseExists()
    }
    catch
    {
        onComplete(_fallbackSummary)
        return
    }


    // opens the database for the summary read
    guard let _database = try? Connection(DatabaseManager.databaseURL.path)
    else
    {
        onComplete(_fallbackSummary)
        return
    }

    do
    {
        _ = try _database.run("PRAGMA foreign_keys = ON;")
    }
    catch
    {
    }

    var _sessionsCountBlocks: Int = 0
    var _averageTimeTakenBlocks: Double = 0.0

    // fetches stored summary values for the set
    let _sql =
        """
        SELECT sessions_count_blocks, avg_time_taken_blocks
        FROM set_progress
        WHERE user_id=? AND set_id=?
        LIMIT 1;
        """

    let _statement: Statement
    do
    {
        _statement = try _database.prepare(_sql, userId, setId)
    }
    catch
    {
        onComplete(_fallbackSummary)
        return
    }

    if let _row = _statement.makeIterator().next()
    {
        // sessions count
        if let _count = _row[0] as? Int64
        {
            _sessionsCountBlocks = Int(_count)
        }
        else if let _count = _row[0] as? Int
        {
            _sessionsCountBlocks = _count
        }

        // average time value
        if let _average = _row[1] as? Double
        {
            _averageTimeTakenBlocks = _average
        }
        else if let _average = _row[1] as? Int64
        {
            _averageTimeTakenBlocks = Double(_average)
        }
        else if let _average = _row[1] as? Int
        {
            _averageTimeTakenBlocks = Double(_average)
        }
    }

    onComplete(BlocksSummary(totalBlocksPlaced: blocksPlaced, totalLinesCleared: linesCleared, finalScore: finalScore, sessionsCountBlocks: _sessionsCountBlocks, avgTimeTakenBlocks: _averageTimeTakenBlocks))
}
