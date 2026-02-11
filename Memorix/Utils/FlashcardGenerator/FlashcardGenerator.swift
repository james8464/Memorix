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

        let _cleanedNotes: String = NoteCleaner.clean(notes)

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
}
