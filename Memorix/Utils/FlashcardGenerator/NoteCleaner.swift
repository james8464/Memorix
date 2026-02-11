import Foundation
import NaturalLanguage

// cleans notes for flashcard generation
struct NoteCleaner //OBJECTIVE FC-3.1
{
    // clean text by removing unwanted content
    static func clean(_ text: String) -> String
    {
        var _cleaned: String = text

        _cleaned = removePageNumbers(_cleaned)
        _cleaned = removeHeadersAndFooters(_cleaned)
        _cleaned = normaliseWhitespace(_cleaned)
        _cleaned = removeMetadata(_cleaned)

        return _cleaned
    }

    // remove page num lines from text
    private static func removePageNumbers(_ text: String) -> String
    {
        let _lines: [String] = text.components(separatedBy: .newlines)
        var _filteredLines: [String] = []

        for line: String in _lines
        {
            let _trimmed: String = line.trimmingCharacters(in: .whitespaces)

            if _trimmed.isEmpty
            {
                _filteredLines.append(line)
                continue
            }

            let _isPageNumber: Bool = _trimmed.range(of: "^\\d+$", options: .regularExpression) != nil

            if !_isPageNumber
            {
                _filteredLines.append(line)
            }
        }

        return _filteredLines.joined(separator: "\n")
    }

    // remove header and footer content
    private static func removeHeadersAndFooters(_ text: String) -> String
    {
        let _lines: [String] = text.components(separatedBy: .newlines)

        if _lines.count < 6
        {
            return text
        }

        let _firstFew: [String] = Array(_lines.prefix(3))
        let _lastFew: [String] = Array(_lines.suffix(3))

        var _result: [String] = Array(_lines.dropFirst(3).dropLast(3))

        let _firstText: String = _firstFew.joined(separator: " ").lowercased()
        let _lastText: String = _lastFew.joined(separator: " ").lowercased()

        let _commonHeaderWords: [String] = ["page", "header", "footer", "chapter", "section"]

        var _hasHeader: Bool = false
        var _wordIndex: Int = 0
        while !_hasHeader && _wordIndex < _commonHeaderWords.count
        {
            if _firstText.contains(_commonHeaderWords[_wordIndex])
            {
                _hasHeader = true
            }
            _wordIndex += 1
        }

        var _hasFooter: Bool = false
        _wordIndex = 0
        while !_hasFooter && _wordIndex < _commonHeaderWords.count
        {
            if _lastText.contains(_commonHeaderWords[_wordIndex])
            {
                _hasFooter = true
            }
            _wordIndex += 1
        }

        if !_hasHeader && !_hasFooter
        {
            return text
        }

        if _hasHeader
        {
            _result = Array(_lines.dropFirst(3))
        }

        if _hasFooter
        {
            _result = Array(_result.dropLast(3))
        }

        return _result.joined(separator: "\n")
    }

    // normalise spacing and line breaks
    private static func normaliseWhitespace(_ text: String) -> String
    {
        var _normalised: String = text

        _normalised = _normalised.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)

        _normalised = _normalised.replacingOccurrences(of: "\\n\\s*\\n\\s*\\n+", with: "\n\n", options: .regularExpression)

        return _normalised.trimmingCharacters(in: .whitespacesAndNewlines)
    }


    // remove metadata lines from text
    private static func removeMetadata(_ text: String) -> String
    {
        var _cleaned: String = text

        let _metadataPatterns: [String] = ["author:.*?\\n", "date:.*?\\n", "created:.*?\\n", "modified:.*?\\n"]

        for pattern: String in _metadataPatterns
        {
            _cleaned = _cleaned.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        }

        return _cleaned
    }
}
