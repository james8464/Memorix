import Foundation

struct ImportCardsParser {
    /// Parses text into (term, definition) pairs using the specified separators
    /// - Parameters:
    ///   - text: The text to parse
    ///   - termSeparator: Character(s) that separate term from definition (e.g., "-", ":")
    ///   - cardSeparator: Character(s) that separate each card (e.g., "\n", "|")
    /// - Returns: Array of (term, definition) tuples
    static func parse(
        text: String,
        termSeparator: String,
        cardSeparator: String
    ) -> [(String, String)] {
        var result: [(String, String)] = []
        
        // Handle newline escape sequence
        let actualCardSeparator = cardSeparator.replacingOccurrences(of: "\\n", with: "\n")
        
        // Split text by card separator
        let cards = text.components(separatedBy: actualCardSeparator)
        
        for card in cards {
            // Split each card by term separator
            let parts = card.components(separatedBy: termSeparator)
            
            // Need at least 2 parts (term and definition)
            if parts.count >= 2 {
                let term = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
                // Join remaining parts in case separator appears in definition
                let definition = parts.dropFirst().joined(separator: termSeparator)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                
                // Only add if both term and definition are non-empty
                if !term.isEmpty && !definition.isEmpty {
                    result.append((term, definition))
                }
            }
        }
        
        return result
    }
}

