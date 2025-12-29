// humanised

import Foundation
import NaturalLanguage

struct NoteCleaner
{
    static func clean(_ text: String) -> String
    {
        var _cleaned = text
        
        _cleaned = removePageNumbers(_cleaned)
        _cleaned = removeHeadersAndFooters(_cleaned)
        _cleaned = normalizeWhitespace(_cleaned)
        _cleaned = removeMetadata(_cleaned)
        
        return _cleaned
    }
    
    private static func removePageNumbers(_ text: String) -> String
    {
        let _lines = text.components(separatedBy: .newlines)
        var _filteredLines: [String] = []
        
        for _line in _lines
        {
            let _trimmed = _line.trimmingCharacters(in: .whitespaces)
            
            if _trimmed.isEmpty
            {
                _filteredLines.append(_line)
                continue
            }
            
            let _isPageNumber = _trimmed.range(
                of: "^\\d+$",
                options: .regularExpression
            ) != nil
            
            if !_isPageNumber
            {
                _filteredLines.append(_line)
            }
        }
        
        return _filteredLines.joined(separator: "\n")
    }
    
    private static func removeHeadersAndFooters(_ text: String) -> String
    {
        let _lines = text.components(separatedBy: .newlines)
        
        if _lines.count < 6
        {
            return text
        }
        
        let _firstFew = Array(_lines.prefix(3))
        let _lastFew = Array(_lines.suffix(3))
        
        var _result = Array(_lines.dropFirst(3).dropLast(3))
        
        let _firstText = _firstFew.joined(separator: " ").lowercased()
        let _lastText = _lastFew.joined(separator: " ").lowercased()
        
        let _commonHeaderWords =
        [
            "page",
            "header",
            "footer",
            "chapter",
            "section"
        ]
        
        var _hasHeader = false
        for _word in _commonHeaderWords
        {
            if _firstText.contains(_word)
            {
                _hasHeader = true
                break
            }
        }
        
        var _hasFooter = false
        for _word in _commonHeaderWords
        {
            if _lastText.contains(_word)
            {
                _hasFooter = true
                break
            }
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
    
    private static func normalizeWhitespace(_ text: String) -> String
    {
        var _normalised = text
        
        _normalised = _normalised.replacingOccurrences(
            of: "\\s+",
            with: " ",
            options: .regularExpression
        )
        
        _normalised = _normalised.replacingOccurrences(
            of: "\\n\\s*\\n\\s*\\n+",
            with: "\n\n",
            options: .regularExpression
        )
        
        return _normalised.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private static func removeMetadata(_ text: String) -> String
    {
        var _cleaned = text
        
        let _metadataPatterns =
        [
            "author:.*?\\n",
            "date:.*?\\n",
            "created:.*?\\n",
            "modified:.*?\\n"
        ]
        
        for _pattern in _metadataPatterns
        {
            _cleaned = _cleaned.replacingOccurrences(
                of: _pattern,
                with: "",
                options: [.regularExpression, .caseInsensitive]
            )
        }
        
        return _cleaned
    }
}

