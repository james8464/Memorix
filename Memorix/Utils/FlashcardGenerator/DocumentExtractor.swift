// humanised

import Foundation
import PDFKit

struct DocumentExtractor
{
    static func extractText(from url: URL) async throws -> String
    {
        let fileExtension = url.pathExtension.lowercased()
        
        if fileExtension == "pdf"
        {
            return try await extractTextFromPDF(from: url)
        }
        else if fileExtension == "docx"
        {
            return try await extractTextFromDOCX(from: url)
        }
        else
        {
            throw DocumentExtractionError.unsupportedFormat
        }
    }
    
    private static func extractTextFromPDF(from url: URL) async throws -> String
    {
        return try await withCheckedThrowingContinuation
        { continuation in
            Task.detached
            {
                autoreleasepool
                {
                    guard let pdfDocument = PDFDocument(url: url)
                    else
                    {
                        continuation.resume(throwing: DocumentExtractionError.extractionFailed)
                        return
                    }
                    
                    var text = ""
                    let pageCount = pdfDocument.pageCount
                    
                    // processes pages one at a time to keep memory usage low
                    for pageIndex in 0..<pageCount
                    {
                        autoreleasepool
                        {
                            if let page = pdfDocument.page(at: pageIndex),
                               let pageText = page.string,
                               !pageText.isEmpty
                            {
                                text += pageText
                                if pageIndex < pageCount - 1
                                {
                                    text += "\n"
                                }
                            }
                        }
                    }
                    
                    guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    else
                    {
                        continuation.resume(throwing: DocumentExtractionError.extractionFailed)
                        return
                    }
                    
                    continuation.resume(returning: text)
                }
            }
        }
    }
    
    private static func extractTextFromDOCX(from url: URL) async throws -> String
    {
        return try await withCheckedThrowingContinuation
        { continuation in
            Task.detached
            {
                autoreleasepool
                {
                    do
                    {
                        let data = try Data(contentsOf: url)
                        
                        // uses NSAttributedString to parse Office Open XML - Apple's recommended approach
                        let options: [NSAttributedString.DocumentReadingOptionKey: Any] =
                        [
                            .documentType: NSAttributedString.DocumentType.officeOpenXML,
                            .characterEncoding: String.Encoding.utf8.rawValue
                        ]
                        
                        let attributedString = try NSAttributedString(
                            data: data,
                            options: options,
                            documentAttributes: nil
                        )
                        
                        let text = attributedString.string
                        
                        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        else
                        {
                            continuation.resume(throwing: DocumentExtractionError.extractionFailed)
                            return
                        }
                        
                        continuation.resume(returning: text)
                    }
                    catch
                    {
                        continuation.resume(throwing: DocumentExtractionError.extractionFailed)
                    }
                }
            }
        }
    }
}
