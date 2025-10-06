import Foundation

struct ImportCardsParser
{
    // parses pasted text into (term, definition) pairs using provided separators
    static func parse(
        text: String,
        termSeparator: String,
        cardSeparator: String,
        useNewlines: Bool
    ) -> [(String, String)]
    {
        var _result: [(String, String)] = []
        let _cards = useNewlines
            ? text.components(separatedBy: .newlines)
            : text.components(separatedBy: cardSeparator)
        for _card in _cards
        {
            let _parts = _card.components(separatedBy: termSeparator)
            if _parts.count >= 2
            {
                let _term = _parts.first?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let _def = _parts
                    .dropFirst()
                    .joined(separator: termSeparator)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !_term.isEmpty && !_def.isEmpty
                {
                    _result.append((_term, _def))
                }
            }
        }
        return _result
    }
}
