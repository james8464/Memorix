// humanised

import Foundation

struct FlashcardWithQuality
{
    let term: String
    let definition: String
    let quality: QualityScore
}

struct UploadedDocument: Identifiable
{
    let id = UUID()
    let url: URL
    let fileName: String
    var extractedText: String?
    var extractionError: Error?
    var extractionStatus: ExtractionStatus
    var errorMessage: String?
    
    enum ExtractionStatus
    {
        case pending
        case success
        case failed
    }
}

enum FlashcardGenerationError: Error
{
    case emptyInput
    case invalidJSON
    case noTextInDocuments
    case noFlashcardsFound
    
    var localizedDescription: String
    {
        switch self
        {
        case .emptyInput:
            return "Input notes are empty."
        case .invalidJSON:
            return "Failed to parse flashcard data. Please try again - the model response format may vary."
        case .noFlashcardsFound:
            return "No flashcards could be extracted from the notes."
        case .noTextInDocuments:
            return "The uploaded document(s) contain no extractable text. Please upload a document with text content, or add notes manually."
        }
    }
}

enum DocumentExtractionError: Error
{
    case unsupportedFormat
    case extractionFailed
    case documentTooLarge(maxSize: Int)
    
    var localizedDescription: String
    {
        switch self
        {
        case .unsupportedFormat:
            return "Unsupported document format. Please use .docx or .pdf files."
        case .extractionFailed:
            return "Failed to extract text from document."
        case .documentTooLarge(let maxSize):
            let formattedSize = maxSize.formatted(.number.grouping(.automatic))
            return "Document is too large. Maximum size: \(formattedSize) characters. Please split the document or use a smaller file."
        }
    }
}
