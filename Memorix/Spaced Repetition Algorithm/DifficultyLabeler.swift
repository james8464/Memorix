import Foundation

/// Formats an average difficulty (1–5) into a user-friendly label.
///
/// This project stores `avg_difficulty` as the mean of `Score.rawValue`, where:
/// - 5 = perfect (easiest)
/// - 4 = good
/// - 3 = hard (recalled but difficult)
/// - 2 = near miss
/// - 1 = blackout (hardest)
///
/// Therefore, a higher `avg_difficulty` means the set is easier overall.
public enum DifficultyLabeler {
    /// Returns a string like "3 (Medium)" for a given average difficulty.
    /// - Parameter avg: The average difficulty value from the database.
    /// - Returns: A formatted string including a rounded integer and a label.
    public static func label(forAverage avg: Double) -> String {
        let rounded = Int(round(avg))
        let word = word(forAverage: avg)
        return "\(rounded) (\(word))"
    }

    /// Maps the numeric average to a word label.
    /// Thresholds chosen to roughly split the 1–5 scale into three bands.
    /// - Note: Higher average (closer to 5) => easier.
    public static func word(forAverage avg: Double) -> String {
        if avg >= 4.5 { return "Easy" }
        if avg >= 3.5 { return "Medium" }
        return "Hard"
    }
}
