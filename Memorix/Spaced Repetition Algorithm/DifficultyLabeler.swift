import Foundation

/// formats an average difficulty (1–5) into a user-friendly label
public enum DifficultyLabeler
{
    /// returns a string like "3 (Medium)" for a given average difficulty
    public static func label(forAverage avg: Double) -> String
    {
        let _rounded = Int(round(avg))
        let _word = word(forAverage: avg)
        return "\(_rounded) (\(_word))"
    }

    /// maps the numeric average to a word label
    public static func word(forAverage avg: Double) -> String
    {
        if avg >= 4.5 { return "Easy" }
        if avg >= 3.5 { return "Medium" }
        return "Hard"
    }
}
