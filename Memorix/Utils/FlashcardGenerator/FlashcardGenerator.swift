// humanised

import Foundation

class FlashcardGenerator
{
    typealias ProgressCallback = (String) throws -> Void
    
    static func generate(
        from notes: String,
        onProgress: @escaping ProgressCallback
    ) async throws -> [FlashcardWithQuality]
    {
        try Task.checkCancellation()
        
        try onProgress("Cleaning notes...")
        
        let _cleanedNotes = NoteCleaner.clean(notes)
        
        guard !_cleanedNotes.isEmpty else
        {
            throw FlashcardGenerationError.emptyInput
        }
        
        try Task.checkCancellation()
        
        try onProgress("Generating flashcards...")
        
        let _rawFlashcards = try await Task { @MainActor in
            try Task.checkCancellation()
            return try await FlashcardLLMGenerator.shared.generateFlashcards(from: _cleanedNotes)
        }.value
        
        try Task.checkCancellation()
        
        try onProgress("Assessing quality...")
        
        let _assessor = FlashcardQualityAssessor.shared
        var _flashcardsWithQuality: [FlashcardWithQuality] = []
        
        for (_, _flashcard) in _rawFlashcards.enumerated()
        {
            try Task.checkCancellation()
            
            let _quality = _assessor.assessQuality(_flashcard)
            _flashcardsWithQuality.append(
                FlashcardWithQuality(
                    term: _flashcard.0,
                    definition: _flashcard.1,
                    quality: _quality
                )
            )
        }
        
        try onProgress("Complete")
        
        return _flashcardsWithQuality
    }
    
    static func generate(
        from documentURL: URL,
        onProgress: @escaping ProgressCallback
    ) async throws -> [FlashcardWithQuality]
    {
        try onProgress("Extracting text from document...")
        
        let _text = try await DocumentExtractor.extractText(from: documentURL)
        return try await generate(from: _text, onProgress: onProgress)
    }
}
