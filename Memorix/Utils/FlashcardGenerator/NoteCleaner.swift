import Foundation
import NaturalLanguage

// cleans notes for flashcard generation
struct NoteCleaner
{
    // clean text by removing unwanted content
    static func clean(_ text: String) -> String
    {
        var cleaned: String = text

        cleaned = removePageNumbers(cleaned)
        cleaned = removeHeadersAndFooters(cleaned)
        cleaned = normalizeWhitespace(cleaned)
        cleaned = removeMetadata(cleaned)

        return cleaned
    }

    // remove page number lines from text
    private static func removePageNumbers(_ text: String) -> String
    {
        let lines: [String] = text.components(separatedBy: .newlines)
        var filteredLines: [String] = []

        for line: String in lines
        {
            let trimmed: String = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty
            {
                filteredLines.append(line)
                continue
            }

            let isPageNumber: Bool = trimmed.range(
                of: "^\\d+$",
                options: .regularExpression
            ) != nil

            if !isPageNumber
            {
                filteredLines.append(line)
            }
        }

        return filteredLines.joined(separator: "\n")
    }

    // remove header and footer content
    private static func removeHeadersAndFooters(_ text: String) -> String
    {
        let lines: [String] = text.components(separatedBy: .newlines)

        if lines.count < 6
        {
            return text
        }

        let firstFew: [String] = Array(lines.prefix(3))
        let lastFew: [String] = Array(lines.suffix(3))

        var result: [String] = Array(lines.dropFirst(3).dropLast(3))

        let firstText: String = firstFew.joined(separator: " ").lowercased()
        let lastText: String = lastFew.joined(separator: " ").lowercased()

        let commonHeaderWords: [String] =
        [
            "page",
            "header",
            "footer",
            "chapter",
            "section"
        ]

        var hasHeader: Bool = false
        var wordIndex: Int = 0
        while !hasHeader && wordIndex < commonHeaderWords.count
        {
            if firstText.contains(commonHeaderWords[wordIndex])
            {
                hasHeader = true
            }
            wordIndex += 1
        }

        var hasFooter: Bool = false
        wordIndex = 0
        while !hasFooter && wordIndex < commonHeaderWords.count
        {
            if lastText.contains(commonHeaderWords[wordIndex])
            {
                hasFooter = true
            }
            wordIndex += 1
        }

        if !hasHeader && !hasFooter
        {
            return text
        }

        if hasHeader
        {
            result = Array(lines.dropFirst(3))
        }

        if hasFooter
        {
            result = Array(result.dropLast(3))
        }

        return result.joined(separator: "\n")
    }

    // normalize spacing and line breaks
    private static func normalizeWhitespace(_ text: String) -> String
    {
        var normalised: String = text

        normalised = normalised.replacingOccurrences(
            of: "\\s+",
            with: " ",
            options: .regularExpression
        )

        normalised = normalised.replacingOccurrences(
            of: "\\n\\s*\\n\\s*\\n+",
            with: "\n\n",
            options: .regularExpression
        )

        return normalised.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // remove metadata lines from text
    private static func removeMetadata(_ text: String) -> String
    {
        var cleaned: String = text

        let metadataPatterns: [String] =
        [
            "author:.*?\\n",
            "date:.*?\\n",
            "created:.*?\\n",
            "modified:.*?\\n"
        ]

        for pattern: String in metadataPatterns
        {
            cleaned = cleaned.replacingOccurrences(
                of: pattern,
                with: "",
                options: [.regularExpression, .caseInsensitive]
            )
        }

        return cleaned
    }
}
