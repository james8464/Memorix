// humanised

import Foundation
import SQLite3

fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct AdaptiveCardSelector
{
    struct SM2Snapshot
    {
        let flashcardId: Int
        let nextDueAt: Date?
        let intervalDays: Double
        let easeFactor: Double
        let streak: Int
        let avgDifficulty: Double
    }
    
    struct ScoredCard
    {
        let flashcard: Flashcard
        let flashcardId: Int?
        let score: Double
        let urgency: Double
        let gap: Double
        let stability: Double
    }
    
    static func prefetchSM2Data(userId: Int, setId: Int) -> [Int: SM2Snapshot]
    {
        var _snapshots: [Int: SM2Snapshot] = [:]
        
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return _snapshots
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            return _snapshots
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }
        
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        let _sql = """
            SELECT f.id, p.next_due_at, p.interval_days, p.ease_factor, p.streak, p.avg_difficulty
            FROM flashcards f
            LEFT JOIN flashcard_progress p ON f.id = p.flashcard_id AND p.user_id = ?
            WHERE f.set_id = ?;
            """
        
        var _stmt: OpaquePointer?
        guard sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
        else
        {
            return _snapshots
        }
        
        sqlite3_bind_int64(_stmt, 1, sqlite3_int64(userId))
        sqlite3_bind_int64(_stmt, 2, sqlite3_int64(setId))
        
        let _dateFormatter = ISO8601DateFormatter()
        
        while sqlite3_step(_stmt) == SQLITE_ROW
        {
            let _flashcardId = Int(sqlite3_column_int64(_stmt, 0))
            let _dueStr = sqlite3_column_text(_stmt, 1).flatMap { String(cString: $0) }
            let _nextDueAt = _dueStr.flatMap { _dateFormatter.date(from: $0) }
            let _intervalDays = sqlite3_column_double(_stmt, 2)
            let _easeFactor = sqlite3_column_double(_stmt, 3)
            let _streak = Int(sqlite3_column_int64(_stmt, 4))
            let _avgDifficulty = sqlite3_column_double(_stmt, 5)
            
            _snapshots[_flashcardId] = SM2Snapshot(
                flashcardId: _flashcardId,
                nextDueAt: _nextDueAt,
                intervalDays: _intervalDays,
                easeFactor: _easeFactor,
                streak: _streak,
                avgDifficulty: _avgDifficulty
            )
        }
        
        sqlite3_finalize(_stmt)
        return _snapshots
    }
    
    static func createFlashcardIdMapping(userId: Int, setId: Int, flashcards: [Flashcard]) -> [String: Int]
    {
        var _mapping: [String: Int] = [:]
        
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
        }
        catch
        {
            return _mapping
        }
        
        var _db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &_db) == SQLITE_OK
        else
        {
            return _mapping
        }
        defer
        {
            if let _db
            {
                sqlite3_close(_db)
            }
        }
        
        _ = sqlite3_exec(_db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
        
        for _flashcard in flashcards
        {
            let _term = _flashcard.plainTerm
            let _definition = _flashcard.plainDefinition
            let _key = "\(_term)|\(_definition)"
            
            let _sql = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
            var _stmt: OpaquePointer?
            
            if sqlite3_prepare_v2(_db, _sql, -1, &_stmt, nil) == SQLITE_OK
            {
                sqlite3_bind_int64(_stmt, 1, sqlite3_int64(setId))
                sqlite3_bind_text(_stmt, 2, (_term as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(_stmt, 3, (_definition as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                if sqlite3_step(_stmt) == SQLITE_ROW
                {
                    let _flashcardId = Int(sqlite3_column_int64(_stmt, 0))
                    _mapping[_key] = _flashcardId
                }
                sqlite3_finalize(_stmt)
            }
        }
        
        return _mapping
    }
    
    static func getFlashcardId(flashcard: Flashcard, mapping: [String: Int]) -> Int?
    {
        let _key = "\(flashcard.plainTerm)|\(flashcard.plainDefinition)"
        return mapping[_key]
    }
    
    static func selectCards(
        flashcards: [Flashcard],
        flashcardIdMapping: [String: Int],
        sm2Snapshots: [Int: SM2Snapshot],
        count: Int,
        targetDifficulty: Double = 0.7
    ) -> [Flashcard]
    {
        var _scoredCards: [ScoredCard] = []
        
        for _flashcard in flashcards
        {
            let _flashcardId = getFlashcardId(flashcard: _flashcard, mapping: flashcardIdMapping)
            let _score = calculateScore(
                flashcard: _flashcard,
                flashcardId: _flashcardId,
                sm2Snapshots: sm2Snapshots,
                targetDifficulty: targetDifficulty
            )
            _scoredCards.append(_score)
        }
        
        _scoredCards.sort
        {
            $0.score > $1.score
        }
        
        return Array(_scoredCards.prefix(count)).map { $0.flashcard }
    }
    
    private static func calculateUrgency(snapshot: SM2Snapshot?) -> Double
    {
        guard let _snapshot = snapshot
        else
        {
            return 0.5
        }
        
        let _now = Date()
        guard let _due = _snapshot.nextDueAt
        else
        {
            return 1.0
        }
        
        if _due <= _now
        {
            let _overdue = _now.timeIntervalSince(_due)
            let _daysOverdue = _overdue / (24.0 * 3600.0)
            return min(1.0, 0.5 + (_daysOverdue / 7.0))
        }
        else
        {
            let _daysUntil = _due.timeIntervalSince(_now) / (24.0 * 3600.0)
            let _interval = _snapshot.intervalDays
            return max(0.0, 0.5 - (_daysUntil / max(_interval, 1.0)))
        }
    }
    
    private static func calculateGap(snapshot: SM2Snapshot?, targetDifficulty: Double) -> Double
    {
        guard let _snapshot = snapshot
        else
        {
            return abs(0.5 - targetDifficulty)
        }
        
        let _current = _snapshot.avgDifficulty / 5.0
        return abs(_current - targetDifficulty)
    }
    
    private static func calculateStability(snapshot: SM2Snapshot?) -> Double
    {
        guard let _snapshot = snapshot
        else
        {
            return 0.0
        }
        
        let _easeNormalized = (_snapshot.easeFactor - 1.3) / (2.5 - 1.3)
        let _streakNormalized = min(1.0, Double(_snapshot.streak) / 10.0)
        return (_easeNormalized + _streakNormalized) / 2.0
    }
    
    private static func calculateScore(
        flashcard: Flashcard,
        flashcardId: Int?,
        sm2Snapshots: [Int: SM2Snapshot],
        targetDifficulty: Double
    ) -> ScoredCard
    {
        let _snapshot = flashcardId.flatMap { sm2Snapshots[$0] }
        let _urgency = calculateUrgency(snapshot: _snapshot)
        let _gap = calculateGap(snapshot: _snapshot, targetDifficulty: targetDifficulty)
        let _stability = calculateStability(snapshot: _snapshot)
        
        let _score = (_urgency * 0.5) - (_gap * 0.3) - (_stability * 0.2)
        
        return ScoredCard(
            flashcard: flashcard,
            flashcardId: flashcardId,
            score: _score,
            urgency: _urgency,
            gap: _gap,
            stability: _stability
        )
    }
}

