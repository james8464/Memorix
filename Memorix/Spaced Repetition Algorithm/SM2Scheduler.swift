import Foundation
import SQLite3
fileprivate let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// Uses project-local spaced repetition types defined in SpacedRepetition.swift
public final class SM2Scheduler {

    public init() {}

    // Compute the next review state from the last review and an evaluation.
    // - Updates ease factor using the SM-2 formula
    // - Updates the interval days (1, 6, or last.interval * easeFactor)
    // - Resets numberOfCorrectReviewsInARow to 0 if not recalled; otherwise increments it
    public func nextReview(lastReview: Review, evaluation: Evaluation) -> Review {
        // Delegate to the SM-2 algorithm implementation provided in the project
        let sm2 = SM2()
        return sm2.nextReview(lastReview: lastReview, currentEvaluation: evaluation)
    }

    // Update DB progress for a (user, flashcard) by applying SM-2 to the last stored state.
    // Fields updated: interval_days, ease_factor, streak, last_reviewed_at, next_due_at.
    public func updateProgress(for flashcardId: Int, userId: Int, evaluation: Evaluation) {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return }
        defer { if let db { sqlite3_close(db) } }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        // Fetch last state
        var stmt: OpaquePointer?
        let selectSQL = "SELECT id, interval_days, ease_factor, streak, total_attempts, correct_attempts, avg_difficulty FROM user_flashcard_progress WHERE user_id=? AND flashcard_id=? LIMIT 1;"
        var rowId: Int64 = 0
        var lastInterval: Int = 0
        var lastEF: Double = 2.5
        var lastStreak: Int = 0
        var totalAttemptsBefore: Int64 = 0
        var correctAttemptsBefore: Int64 = 0
        var oldAvgDifficulty: Double = 0.0
        if sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(flashcardId))
            if sqlite3_step(stmt) == SQLITE_ROW {
                rowId = sqlite3_column_int64(stmt, 0)
                lastInterval = Int(sqlite3_column_int64(stmt, 1))
                lastEF = sqlite3_column_double(stmt, 2)
                lastStreak = Int(sqlite3_column_int64(stmt, 3))
                totalAttemptsBefore = sqlite3_column_int64(stmt, 4)
                correctAttemptsBefore = sqlite3_column_int64(stmt, 5)
                oldAvgDifficulty = sqlite3_column_double(stmt, 6)
            }
            sqlite3_finalize(stmt)
        }

        if rowId == 0 {
            // Create a new row if missing
            let nextProgId = DatabaseManager.nextAvailableId(db: db, table: "user_flashcard_progress") ?? 1
            let insertSQL = "INSERT INTO user_flashcard_progress (id, user_id, flashcard_id, interval_days, ease_factor, streak, last_reviewed_at) VALUES (?,?,?,?,?,?, strftime('%Y-%m-%dT%H:%M:%fZ','now'));"
            if sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, nextProgId)
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(userId))
                sqlite3_bind_int64(stmt, 3, sqlite3_int64(flashcardId))
                sqlite3_bind_int64(stmt, 4, 0)
                sqlite3_bind_double(stmt, 5, 2.5)
                sqlite3_bind_int64(stmt, 6, 0)
                _ = sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
            // Re-fetch id and defaults
            if sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(stmt, 2, sqlite3_int64(flashcardId))
                if sqlite3_step(stmt) == SQLITE_ROW {
                    rowId = sqlite3_column_int64(stmt, 0)
                    lastInterval = Int(sqlite3_column_int64(stmt, 1))
                    lastEF = sqlite3_column_double(stmt, 2)
                    lastStreak = Int(sqlite3_column_int64(stmt, 3))
                    totalAttemptsBefore = sqlite3_column_int64(stmt, 4)
                    correctAttemptsBefore = sqlite3_column_int64(stmt, 5)
                    oldAvgDifficulty = sqlite3_column_double(stmt, 6)
                }
                sqlite3_finalize(stmt)
            }
        }
        guard rowId != 0 else { return }

        // Build last Review and compute next
        let last = Review(intervalDays: Double(lastInterval), numberOfCorrectReviewsInARow: lastStreak, easeFactor: lastEF)
        let next = nextReview(lastReview: last, evaluation: evaluation)
        let nextIntervalDaysInt = max(1, Int(ceil(next.intervalDays)))
        let nextDue = isoString(for: Calendar.current.date(byAdding: .day, value: nextIntervalDaysInt, to: Date()) ?? Date())
        
        let totalBefore = Int(totalAttemptsBefore)
        let newTotalAttempts = totalBefore + 1
        let recalled = evaluation.score.wasRecalled()
        let newCorrectAttempts = Int(correctAttemptsBefore) + (recalled ? 1 : 0)
        let newAvgDifficulty: Double = {
            let oldWeighted = oldAvgDifficulty * Double(totalBefore)
            let added = Double(evaluation.score.rawValue)
            return (oldWeighted + added) / Double(newTotalAttempts)
        }()

        // Update row
        let updateSQL = "UPDATE user_flashcard_progress SET interval_days=?, ease_factor=?, streak=?, last_reviewed_at=?, next_due_at=?, total_attempts=?, correct_attempts=?, avg_difficulty=? WHERE id=?;"
        if sqlite3_prepare_v2(db, updateSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(nextIntervalDaysInt))
            sqlite3_bind_double(stmt, 2, next.easeFactor)
            sqlite3_bind_int64(stmt, 3, sqlite3_int64(next.numberOfCorrectReviewsInARow))
            sqlite3_bind_text(stmt, 4, (isoNow() as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 5, (nextDue as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int64(stmt, 6, sqlite3_int64(newTotalAttempts))
            sqlite3_bind_int64(stmt, 7, sqlite3_int64(newCorrectAttempts))
            sqlite3_bind_double(stmt, 8, newAvgDifficulty)
            sqlite3_bind_int64(stmt, 9, rowId)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }

        // Update aggregated per-set progress (user_set_progress)
        // Resolve set_id for this flashcard
        var setIdForFlashcard: Int64 = 0
        let setIdSQL = "SELECT set_id FROM flashcards WHERE id=? LIMIT 1;"
        if sqlite3_prepare_v2(db, setIdSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(flashcardId))
            if sqlite3_step(stmt) == SQLITE_ROW {
                setIdForFlashcard = sqlite3_column_int64(stmt, 0)
            }
            sqlite3_finalize(stmt)
        }
        if setIdForFlashcard != 0 {
            // Aggregate totals across all cards in this set for the user
            var setTotalAttempts: Int64 = 0
            var setCorrectAttempts: Int64 = 0
            var setAvgDifficulty: Double = 0.0
            var cardCountWithAvg: Int64 = 0
            let aggSQL = """
            SELECT 
                IFNULL(SUM(total_attempts),0),
                IFNULL(SUM(correct_attempts),0),
                IFNULL(AVG(NULLIF(avg_difficulty,0.0)),0.0),
                COUNT(CASE WHEN avg_difficulty IS NOT NULL THEN 1 END)
            FROM user_flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id=? AND f.set_id=?;
            """
            if sqlite3_prepare_v2(db, aggSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(stmt, 2, setIdForFlashcard)
                if sqlite3_step(stmt) == SQLITE_ROW {
                    setTotalAttempts = sqlite3_column_int64(stmt, 0)
                    setCorrectAttempts = sqlite3_column_int64(stmt, 1)
                    setAvgDifficulty = sqlite3_column_double(stmt, 2)
                    cardCountWithAvg = sqlite3_column_int64(stmt, 3)
                }
                sqlite3_finalize(stmt)
            }

            // Compute due counts (today and total)
            var dueToday: Int64 = 0
            var dueTotal: Int64 = 0
            let dueSQL = """
            SELECT 
                SUM(CASE WHEN p.next_due_at IS NULL OR date(p.next_due_at) <= date('now') THEN 1 ELSE 0 END) AS total_due,
                SUM(CASE WHEN p.next_due_at IS NULL OR date(p.next_due_at) = date('now') THEN 1 ELSE 0 END) AS due_today
            FROM user_flashcard_progress p
            JOIN flashcards f ON f.id = p.flashcard_id
            WHERE p.user_id=? AND f.set_id=?;
            """
            if sqlite3_prepare_v2(db, dueSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(stmt, 2, setIdForFlashcard)
                if sqlite3_step(stmt) == SQLITE_ROW {
                    dueTotal = sqlite3_column_int64(stmt, 0)
                    dueToday = sqlite3_column_int64(stmt, 1)
                }
                sqlite3_finalize(stmt)
            }

            // Upsert into user_set_progress
            let upsertSQL = """
            INSERT INTO user_set_progress (user_id, set_id, last_reviewed_at, total_attempts, correct_attempts, avg_difficulty, cards_due_today, cards_due_total)
            VALUES (?,?,?,?,?,?,?,?)
            ON CONFLICT(user_id, set_id) DO UPDATE SET
                last_reviewed_at=excluded.last_reviewed_at,
                total_attempts=excluded.total_attempts,
                correct_attempts=excluded.correct_attempts,
                avg_difficulty=excluded.avg_difficulty,
                cards_due_today=excluded.cards_due_today,
                cards_due_total=excluded.cards_due_total;
            """
            if sqlite3_prepare_v2(db, upsertSQL, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
                sqlite3_bind_int64(stmt, 2, setIdForFlashcard)
                sqlite3_bind_text(stmt, 3, (isoNow() as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_int64(stmt, 4, setTotalAttempts)
                sqlite3_bind_int64(stmt, 5, setCorrectAttempts)
                sqlite3_bind_double(stmt, 6, setAvgDifficulty)
                sqlite3_bind_int64(stmt, 7, dueToday)
                sqlite3_bind_int64(stmt, 8, dueTotal)
                _ = sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
            #if DEBUG
            let setAvgStr = String(format: "%.2f", setAvgDifficulty)
            print("[SM2Scheduler] Updated set progress — set_id=\(setIdForFlashcard), user_id=\(userId), total_attempts=\(setTotalAttempts), correct_attempts=\(setCorrectAttempts), avg_difficulty=\(setAvgStr), cards_due_today=\(dueToday), cards_due_total=\(dueTotal)")
            #endif
        }

        #if DEBUG
        let efStr = String(format: "%.3f", next.easeFactor)
        let avgStr = String(format: "%.2f", newAvgDifficulty)
        print("[SM2Scheduler] Updated progress — flashcard_id=\(flashcardId), user_id=\(userId), interval_days=\(nextIntervalDaysInt), ease_factor=\(efStr), next_due_at=\(nextDue), total_attempts=\(newTotalAttempts), correct_attempts=\(newCorrectAttempts), avg_difficulty=\(avgStr)")
        #endif
    }

    // Aggregate flashcard urgency into set-level recommendations for a user.
    // Returns a list of (setId, score) sorted by highest urgency first.
    public func rankSetsForUser(userId: Int) -> [(setId: Int, score: Double)] {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return [] }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return [] }
        defer { if let db { sqlite3_close(db) } }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        let sql = """
        SELECT f.set_id, p.next_due_at
        FROM user_flashcard_progress p
        JOIN flashcards f ON f.id = p.flashcard_id
        JOIN flashcard_sets s ON s.id = f.set_id
        WHERE p.user_id=?;
        """
        var stmt: OpaquePointer?
        var scoresBySet: [Int64: Double] = [:]
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            while sqlite3_step(stmt) == SQLITE_ROW {
                let setId = sqlite3_column_int64(stmt, 0)
                let dueStr = sqlite3_column_text(stmt, 1).flatMap { String(cString: $0) }
                let score = computeDueScore(nextDueAt: dueStr)
                scoresBySet[setId, default: 0.0] += score
            }
            sqlite3_finalize(stmt)
        }
        var ranked: [(setId: Int, score: Double)] = scoresBySet.map { (Int($0.key), $0.value) }
        ranked.sort { (a, b) in
            if a.score == b.score { return a.setId < b.setId }
            return a.score > b.score
        }
        #if DEBUG
        if ranked.isEmpty {
            print("[SM2Scheduler] No progress found for user_id=\(userId)")
        } else {
            print("[SM2Scheduler] Ranked sets for user_id=\(userId):")
            for (sid, sc) in ranked {
                print("  • set_id=\(sid) score=\(String(format: "%.3f", sc))")
            }
            if let top = ranked.first {
                print("[SM2Scheduler] Most urgent set_id=\(top.setId) score=\(String(format: "%.3f", top.score))")
            }
        }
        #endif
        return ranked
    }

    // Return flashcard IDs in a set that are due now or overdue for a user.
    // - next_due_at <= now (or NULL treated as due)
    public func dueFlashcards(for userId: Int, setId: Int) -> [Int] {
        do { _ = try DatabaseManager.ensureDatabaseExists() } catch { return [] }
        var db: OpaquePointer?
        guard sqlite3_open(DatabaseManager.databaseURL.path, &db) == SQLITE_OK else { return [] }
        defer { if let db { sqlite3_close(db) } }
        _ = sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)

        let sql = """
        SELECT p.flashcard_id
        FROM user_flashcard_progress p
        JOIN flashcards f ON f.id = p.flashcard_id
        WHERE p.user_id=? AND f.set_id=?
          AND (p.next_due_at IS NULL OR p.next_due_at <= strftime('%Y-%m-%dT%H:%M:%fZ','now'));
        """
        var stmt: OpaquePointer?
        var result: [Int] = []
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, sqlite3_int64(userId))
            sqlite3_bind_int64(stmt, 2, sqlite3_int64(setId))
            while sqlite3_step(stmt) == SQLITE_ROW {
                let fid = Int(sqlite3_column_int64(stmt, 0))
                result.append(fid)
            }
            sqlite3_finalize(stmt)
        }
        #if DEBUG
        print("[SM2Scheduler] Found \(result.count) due flashcards for user_id=\(userId), set_id=\(setId)")
        #endif
        return result
    }
}

// MARK: - Private helpers
private extension SM2Scheduler {

    // Compute a due score based on when the card is due relative to now.
    // - If due now or overdue: 1.0
    // - Otherwise: 1.0 / (days until due + 1)
    func computeDueScore(nextDueAt: String?) -> Double {
        guard let s = nextDueAt, let due = parseISO(s) else {
            // If we don't have a due date, treat as urgent to surface unknowns
            return 1.0
        }
        let now = Date()
        if due <= now { return 1.0 }
        let seconds = due.timeIntervalSince(now)
        let days = max(0.0, ceil(seconds / 86_400.0))
        return 1.0 / (days + 1.0)
    }

    // Parse an ISO-8601 UTC string used by the DB into a Date.
    func parseISO(_ s: String) -> Date? {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(secondsFromGMT: 0)
        fmt.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        return fmt.date(from: s)
    }

    func isoNow() -> String { isoString(for: Date()) }

    func isoString(for date: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(secondsFromGMT: 0)
        fmt.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        return fmt.string(from: date)
    }
}
