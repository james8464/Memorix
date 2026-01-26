import Foundation

// generates flashcards from notes or documents
class FlashcardGenerator
{
    // callback for reporting progress
    typealias ProgressCallback = (String) throws -> Void

    // generate flashcards from text notes
    static func generate(
        from notes: String,
        onProgress: @escaping ProgressCallback
    ) async throws -> [FlashcardWithQuality]
    {
        try Task.checkCancellation()

        try onProgress("Cleaning notes...")

        let cleanedNotes: String = NoteCleaner.clean(notes)

        // check for empty input
        guard !cleanedNotes.isEmpty else
        {
            throw FlashcardGenerationError.emptyInput
        }
        
        try Task.checkCancellation()

        try onProgress("Generating flashcards...")

        // create flashcards using ai
        let rawFlashcards: [(String, String)] = try await Task { @MainActor in
            try Task.checkCancellation()
            return try await FlashcardLLMGenerator.shared.generateFlashcards(from: cleanedNotes)
        }.value
        
        try Task.checkCancellation()

        try onProgress("Assessing quality...")

        // evaluate quality of each flashcard
        let assessor: FlashcardQualityAssessor = FlashcardQualityAssessor.shared
        var flashcardsWithQuality: [FlashcardWithQuality] = []

        for (_, flashcard) in rawFlashcards.enumerated()
        {
            try Task.checkCancellation()

            let quality: QualityScore = assessor.assessQuality(flashcard)
            flashcardsWithQuality.append(
                FlashcardWithQuality(
                    term: flashcard.0,
                    definition: flashcard.1,
                    quality: quality
                )
            )
        }
        
        try onProgress("Complete")

        return flashcardsWithQuality
    }

    // generate flashcards from document file
    static func generate(
        from documentURL: URL,
        onProgress: @escaping ProgressCallback
    ) async throws -> [FlashcardWithQuality]
    {
        try onProgress("Extracting text from document...")

        let extractedText: String = try await DocumentExtractor.extractText(from: documentURL)
        return try await generate(from: extractedText, onProgress: onProgress)
    }
}
