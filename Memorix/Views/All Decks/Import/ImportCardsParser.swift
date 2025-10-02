import Foundation

struct ImportCardsParser {
    static func parse(text: String, termSeparator: String, cardSeparator: String, useNewlines: Bool) -> [(String, String)] {
        var result: [(String, String)] = []
        let cards: [String]
        if useNewlines {
            cards = text.components(separatedBy: .newlines)
        } else {
            cards = text.components(separatedBy: cardSeparator)
        }
        for card in cards {
            let parts = card.components(separatedBy: termSeparator)
            if parts.count >= 2 {
                let term = parts.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let def = parts.dropFirst().joined(separator: termSeparator).trimmingCharacters(in: .whitespacesAndNewlines)
                if !term.isEmpty && !def.isEmpty {
                    result.append((term, def))
                }
            }
        }
        return result
    }
}
