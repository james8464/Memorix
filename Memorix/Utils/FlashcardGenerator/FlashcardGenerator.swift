import Foundation

// generates flashcards from notes or documents
class FlashcardGenerator
{
    // callback for reporting progress
    typealias ProgressCallback = (String) throws -> Void

    // generate flashcards from text notes
    static func generate(from notes: String, onProgress: @escaping ProgressCallback) async throws -> [FlashcardWithQuality] //OBJECTIVE FC-3.1
    {
        try Task.checkCancellation()

        try onProgress("Cleaning notes...")

        let _cleanedNotes: String = cleanNotes(notes)

        // check for empty input

        try Task.checkCancellation()

        try onProgress("Generating flashcards...")

        // create flashcards using ai
        let _rawFlashcards: [(String, String)] = try await Task { @MainActor in
            try Task.checkCancellation()
            return try await FlashcardLLMGenerator.shared.generateFlashcards(from: _cleanedNotes)
        }.value

        try Task.checkCancellation()

        try onProgress("Assessing quality...")

        // evaluate quality of each flashcard
        let _assessor: FlashcardQualityAssessor = FlashcardQualityAssessor.shared
        var _flashcardsWithQuality: [FlashcardWithQuality] = []

        for (_, flashcard) in _rawFlashcards.enumerated()
        {
            try Task.checkCancellation()

            let _quality: QualityScore = _assessor.assessQuality(flashcard)
            _flashcardsWithQuality.append(FlashcardWithQuality(term: flashcard.0, definition: flashcard.1, quality: _quality)
            )
        }

        try onProgress("Complete")

        return _flashcardsWithQuality
    }


    // generate flashcards from document file
    static func generate(from documentURL: URL, onProgress: @escaping ProgressCallback) async throws -> [FlashcardWithQuality] //OBJECTIVE FC-3.2
    {
        try onProgress("Extracting text from document...")

        let _extractedText: String = try await DocumentExtractor.extractText(from: documentURL)
        return try await generate(from: _extractedText, onProgress: onProgress)
    }

    // cleans notes before generation
    private static func cleanNotes(_ text: String) -> String
    {
        var _cleaned: String = text

        _cleaned = removePageNumbers(_cleaned)
        _cleaned = removeHeadersAndFooters(_cleaned)
        _cleaned = normaliseWhitespace(_cleaned)
        _cleaned = removeMetadata(_cleaned)

        return _cleaned
    }

    // removes page number lines
    private static func removePageNumbers(_ text: String) -> String
    {
        let _lines: [String] = text.components(separatedBy: .newlines)
        var _filteredLines: [String] = []

        for _line in _lines
        {
            let _trimmed: String = _line.trimmingCharacters(in: .whitespaces)

            if _trimmed.isEmpty
            {
                _filteredLines.append(_line)
                continue
            }

            let _isPageNumber: Bool = _trimmed.range(of: "^\\d+$", options: .regularExpression) != nil

            if !_isPageNumber
            {
                _filteredLines.append(_line)
            }
        }

        return _filteredLines.joined(separator: "\n")
    }

    // removes obvious headers and footers
    private static func removeHeadersAndFooters(_ text: String) -> String
    {
        let _lines: [String] = text.components(separatedBy: .newlines)

        if _lines.count < 6
        {
            return text
        }

        let _firstFew: [String] = Array(_lines.prefix(3))
        let _lastFew: [String] = Array(_lines.suffix(3))

        let _firstText: String = _firstFew.joined(separator: " ").lowercased()
        let _lastText: String = _lastFew.joined(separator: " ").lowercased()
        let _commonWords: [String] = ["page", "header", "footer", "chapter", "section"]

        var _hasHeader = false

        for _word in _commonWords
        {
            if _firstText.contains(_word)
            {
                _hasHeader = true
            }
        }

        var _hasFooter = false

        for _word in _commonWords
        {
            if _lastText.contains(_word)
            {
                _hasFooter = true
            }
        }

        if !_hasHeader && !_hasFooter
        {
            return text
        }

        var _result: [String] = _lines

        if _hasHeader
        {
            _result = Array(_result.dropFirst(3))
        }

        if _hasFooter
        {
            _result = Array(_result.dropLast(3))
        }

        return _result.joined(separator: "\n")
    }

    // tidies spacing
    private static func normaliseWhitespace(_ text: String) -> String
    {
        var _normalised: String = text

        _normalised = _normalised.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        _normalised = _normalised.replacingOccurrences(of: "\\n\\s*\\n\\s*\\n+", with: "\n\n", options: .regularExpression)

        return _normalised.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // removes common metadata lines
    private static func removeMetadata(_ text: String) -> String
    {
        var _cleaned: String = text
        let _patterns: [String] = ["author:.*?\\n", "date:.*?\\n", "created:.*?\\n", "modified:.*?\\n"]

        for _pattern in _patterns
        {
            _cleaned = _cleaned.replacingOccurrences(of: _pattern, with: "", options: [.regularExpression, .caseInsensitive])
        }

        return _cleaned
    }
}
