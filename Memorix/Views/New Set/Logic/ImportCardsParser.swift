import Foundation

struct ImportCardsParser
{
    enum Format: String, CaseIterable
    {
        case automatic = "Auto"
        case tab = "Tab"
        case pipe = "Pipe"
        case hyphen = "Hyphen"
        case csv = "CSV"
        case custom = "Custom"
    }

    struct Card: Hashable
    {
        let term: String
        let definition: String

        init(_ term: String, _ definition: String)
        {
            self.term = term.trimmingCharacters(in: .whitespacesAndNewlines)
            self.definition = definition.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    struct Row: Identifiable
    {
        let id: Int
        let card: Card?
        let message: String?

        var isDuplicate: Bool { card != nil && message != nil }
    }

    struct Preview
    {
        let format: Format
        var rows: [Row] = []
        var error: String?

        var incomplete: Int { rows.filter { $0.card == nil }.count }
        var duplicates: Int { rows.filter(\.isDuplicate).count }

        func pairs(skipDuplicates: Bool) -> [(String, String)]
        {
            rows.compactMap { row in
                guard let card = row.card, !(skipDuplicates && row.isDuplicate) else { return nil }
                return (card.term, card.definition)
            }
        }
    }

    // Keep the original entry point for callers that supply their own separators.
    static func parse(text: String, termSeparator: String, cardSeparator: String) -> [(String, String)] //OBJECTIVE FC-2.1, FC-2.2, FC-2.3, FC-2.4, FC-2.5
    {
        preview(text: text, format: .custom, termSeparator: termSeparator, cardSeparator: cardSeparator)
            .pairs(skipDuplicates: false)
    }

    static func preview(text: String, format: Format, termSeparator: String = "-", cardSeparator: String = "\\n",
                        existing: Set<Card> = [], skipHeader: Bool = false) -> Preview
    {
        var source = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        if source.first == "\u{feff}" { source.removeFirst() }
        let selected = format == .automatic ? suggestFormat(source) : format
        var result = Preview(format: selected)
        var seen = existing
        var headerPending = skipHeader

        func add(_ number: Int, _ fields: [String], error: String? = nil)
        {
            if fields.count == 1 && fields[0].allSatisfy(\.isWhitespace) && error == nil { return }
            if headerPending
            {
                headerPending = false
                return
            }
            if let error
            {
                result.rows.append(Row(id: number, card: nil, message: error))
                return
            }
            guard fields.count == 2 else
            {
                let reason = selected == .csv ? "Expected two CSV columns" : "Missing separator"
                result.rows.append(Row(id: number, card: nil, message: reason))
                return
            }

            let card = Card(fields[0], fields[1])
            guard !card.term.isEmpty, !card.definition.isEmpty else
            {
                let reason = card.term.isEmpty ? "Missing term" : "Missing definition"
                result.rows.append(Row(id: number, card: nil, message: reason))
                return
            }

            let duplicate = !seen.insert(card).inserted
            let reason = existing.contains(card) ? "Already in this set" : "Repeated in this list"
            result.rows.append(Row(id: number, card: card, message: duplicate ? reason : nil))
        }

        if selected == .csv
        {
            readCSV(source, add: add)
            return result
        }

        let term: String
        let boundary: String
        switch selected
        {
        case .tab: term = "\t"
        case .pipe: term = "|"
        case .custom: term = unescape(termSeparator)
        default: term = "-"
        }
        boundary = selected == .custom ? unescape(cardSeparator) : "\n"
        guard !term.isEmpty, !boundary.isEmpty, !term.contains(boundary) else
        {
            result.error = "Use two different separators. A card break can't appear inside the term separator."
            return result
        }

        for (index, row) in source.components(separatedBy: boundary).enumerated()
        {
            // In "Long-term debt - due after one year", keep the hyphen inside the term.
            let separator = selected == .hyphen && row.contains(" - ") ? " - " : term
            if let split = row.range(of: separator)
            {
                add(index + 1, [String(row[..<split.lowerBound]), String(row[split.upperBound...])])
            }
            else
            {
                add(index + 1, [row])
            }
        }
        return result
    }

    private static func unescape(_ text: String) -> String
    {
        text.replacingOccurrences(of: "\\n", with: "\n").replacingOccurrences(of: "\\t", with: "\t")
    }

    // A comma in a definition is common. Leave CSV to the explicit option.
    private static func suggestFormat(_ source: String) -> Format
    {
        let sample = source.split(separator: "\n", maxSplits: 25).prefix(25)
        var format = Format.hyphen
        var best = 0
        for (separator, candidate) in [("\t", Format.tab), ("|", .pipe), ("-", .hyphen)]
        {
            let matches = sample.filter { $0.contains(separator) }.count
            if matches > best
            {
                format = candidate
                best = matches
            }
        }
        return format
    }

    // A quoted CSV field may contain commas, doubled quotes and line breaks.
    // Number each record by its first physical line so an error is easy to find.
    private static func readCSV(_ source: String, add: (Int, [String], String?) -> Void)
    {
        enum State { case plain, quoted, closingQuote, invalid }
        var state = State.plain
        var line = 1
        var start = line
        var fields: [String] = []
        var field = ""

        func finish()
        {
            let error: String?
            switch state
            {
            case .quoted: error = "Unclosed quotation mark"
            case .invalid: error = "Unexpected quotation mark or text after closing quote"
            default: error = nil
            }
            add(start, fields + [field], error)
            fields.removeAll(keepingCapacity: true)
            field = ""
            start = line + 1
            state = .plain
        }

        for character in source
        {
            if state == .quoted
            {
                if character == "\"" { state = .closingQuote }
                else { field.append(character) }
            }
            else if character == "\n" { finish() }
            else if state == .invalid { continue }
            else if character == ","
            {
                fields.append(field)
                field = ""
                state = .plain
            }
            else if character == "\"" && state == .closingQuote
            {
                field.append(character)
                state = .quoted
            }
            else if character == "\"" && field.isEmpty { state = .quoted }
            else if character == "\"" || state == .closingQuote { state = .invalid }
            else { field.append(character) }

            if character == "\n" { line += 1 }
        }
        finish()
    }
}
