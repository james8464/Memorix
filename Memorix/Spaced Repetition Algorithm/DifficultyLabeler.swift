import Foundation


public enum DifficultyLabeler //OBJECTIVE ST-3.1
{
    // labels this section
    public static func label(forAverage avg: Double) -> String
    {
        let _rounded = Int(round(avg))
        let _word = word(forAverage: avg)
        return "\(_rounded) (\(_word))"
    }

    // processes word
    public static func word(forAverage avg: Double) -> String
    {
        if avg >= 4.5
        {
            return "Easy"
        }
        if avg >= 3.5
        {
            return "Medium"
        }
        return "Hard"
    }
}
