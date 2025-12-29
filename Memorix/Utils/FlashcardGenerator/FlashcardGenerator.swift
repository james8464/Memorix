// humanised

import Foundation

struct FlashcardWithQuality
{
    let term: String
    let definition: String
    let quality: QualityScore
}

class FlashcardGenerator
{
    static func generate(
        from notes: String,
        onProgress: @escaping (String) -> Void
    ) async throws -> [FlashcardWithQuality]
    {
        onProgress("Cleaning notes...")
        
        let _cleanedNotes = NoteCleaner.clean(notes)
        
        guard !_cleanedNotes.isEmpty else
        {
            throw FlashcardGenerationError.emptyInput
        }
        
        onProgress("Generating flashcards...")
        
        // access MainActor-isolated shared property on MainActor
        let _rawFlashcards = try await Task
        { @MainActor in
            let _generator = FlashcardLLMGenerator.shared
            return try await _generator.generateFlashcards(from: _cleanedNotes)
        }.value
        
        onProgress("Assessing quality...")
        
        let _assessor = FlashcardQualityAssessor.shared
        var _flashcardsWithQuality: [FlashcardWithQuality] = []
        
        for _flashcard in _rawFlashcards
        {
            let _quality = _assessor.assessQuality(_flashcard)
            _flashcardsWithQuality.append(
                FlashcardWithQuality(
                    term: _flashcard.0,
                    definition: _flashcard.1,
                    quality: _quality
                )
            )
        }
        
        onProgress("Complete")
        
        return _flashcardsWithQuality
    }
    
    static func generate(
        from documentURL: URL,
        onProgress: @escaping (String) -> Void
    ) async throws -> [FlashcardWithQuality]
    {
        print("🔵 [FlashcardGenerator] Starting generation from document: \(documentURL.lastPathComponent)")
        onProgress("Extracting text from document...")
        
        do
        {
            let _text = try DocumentExtractor.extractText(from: documentURL)
            print("🟢 [FlashcardGenerator] Document extraction successful, text length: \(_text.count)")
            return try await generate(from: _text, onProgress: onProgress)
        }
        catch
        {
            print("🔴 [FlashcardGenerator] Document extraction failed: \(error.localizedDescription)")
            throw error
        }
    }
}

