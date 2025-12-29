// humanised

import Foundation

struct ImportCardsParser {
    static func parse(
        text: String,
        termSeparator: String,
        cardSeparator: String
    ) -> [(String, String)] {
        var result: [(String, String)] = []
        
        let actualCardSeparator = cardSeparator.replacingOccurrences(of: "\\n", with: "\n")
        
        let cards = text.components(separatedBy: actualCardSeparator)
        
        for card in cards {
            let parts = card.components(separatedBy: termSeparator)
            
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

