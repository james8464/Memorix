// humanised

import Foundation
import SQLite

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
            // SQLite.swift: open connection
            let db = try Connection(DatabaseManager.databaseURL.path)
            try db.run("PRAGMA foreign_keys = ON;")
            
            // SQLite.swift: simple query to get flashcard IDs
            let sqlFlashcardIds = "SELECT id FROM flashcards WHERE set_id=?;"
            var flashcardIds: [Int64] = []
            for row in try db.prepare(sqlFlashcardIds, setId) {
                if let id64 = row[0] as? Int64 {
                    flashcardIds.append(id64)
                }
            }
            
            let dateFormatter = ISO8601DateFormatter()
            
            // SQLite.swift: simple query to get progress for each flashcard
            let sqlProgress = "SELECT next_due_at, interval_days, ease_factor, streak, avg_difficulty FROM flashcard_progress WHERE flashcard_id=? AND user_id=? LIMIT 1;"
            
            for flashcardId64 in flashcardIds {
                let stmt = try db.prepare(sqlProgress, flashcardId64, userId)
                if let row = stmt.makeIterator().next() {
                    let flashcardId = Int(flashcardId64)
                    
                    let dueStr = row[0] as? String
                    let nextDueAt = dueStr.flatMap { dateFormatter.date(from: $0) }
                    
                    let intervalDays = (row[1] as? Double) ?? 0.0
                    let easeFactor = (row[2] as? Double) ?? 0.0
                    let streak = Int((row[3] as? Int64) ?? 0)
                    let avgDifficulty = (row[4] as? Double) ?? 0.0
                    
                    _snapshots[flashcardId] = SM2Snapshot(
                        flashcardId: flashcardId,
                        nextDueAt: nextDueAt,
                        intervalDays: intervalDays,
                        easeFactor: easeFactor,
                        streak: streak,
                        avgDifficulty: avgDifficulty
                    )
                }
            }
        }
        catch
        {
            // Return what we have on error
            return _snapshots
        }
        
        return _snapshots
    }
    
    static func createFlashcardIdMapping(userId: Int, setId: Int, flashcards: [Flashcard]) -> [String: Int]
    {
        var _mapping: [String: Int] = [:]
        
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists()
            // SQLite.swift: open connection
            let db = try Connection(DatabaseManager.databaseURL.path)
            try db.run("PRAGMA foreign_keys = ON;")
            
            // SQLite.swift: reusable prepared statement SQL
            let sql = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
            
            for flashcard in flashcards
            {
                let term = flashcard.plainTerm
                let definition = flashcard.plainDefinition
                let key = "\(term)|\(definition)"
                
                // SQLite.swift: simple query to get flashcard id
                do {
                    let stmt = try db.prepare(sql, setId, term, definition)
                    if let row = stmt.makeIterator().next(), let id64 = row[0] as? Int64 {
                        _mapping[key] = Int(id64)
                    }
                }
                catch {
                    // skip on error and continue
                    continue
                }
            }
        }
        catch
        {
            return _mapping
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
