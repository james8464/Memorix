import Foundation
import PDFKit

// extract text from documents
struct DocumentExtractor
{
    // extract text from file
    static func extractText(from url: URL) async throws -> String
    {
        let _fileExtension: String = url.pathExtension.lowercased()
        
        if _fileExtension == "pdf"
        {
            return try await extractTextFromPDF(from: url)
        }
        else if _fileExtension == "docx"
        {
            return try await extractTextFromDOCX(from: url)
        }
        else
        {
            throw DocumentExtractionError.unsupportedFormat
        }
    }
    
    // extract text from pdf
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
                    
                    var _text: String = ""
                    let _pageCount: Int = pdfDocument.pageCount
                    
                    // process each page
                    for pageIndex in 0..<(_pageCount)
                    {
                        autoreleasepool
                        {
                            if let page = pdfDocument.page(at: pageIndex),
                               let pageText = page.string,
                               !pageText.isEmpty
                            {
                                _text += pageText
                                if pageIndex < _pageCount - 1
                                {
                                    _text += "\n"
                                }
                            }
                        }
                    }

                    guard !_text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    else
                    {
                        continuation.resume(throwing: DocumentExtractionError.extractionFailed)
                        return
                    }

                    continuation.resume(returning: _text)
                }
            }
        }
    }
    
    // extract text from docx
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
                        let _data: Data = try Data(contentsOf: url)
                        
                        // parse docx file
                        let _options: [NSAttributedString.DocumentReadingOptionKey: Any] =
                        [
                            .documentType: NSAttributedString.DocumentType.officeOpenXML,
                            .characterEncoding: String.Encoding.utf8.rawValue
                        ]
                        
                        let _attributedString: NSAttributedString = try NSAttributedString(
                            data: _data,
                            options: _options,
                            documentAttributes: nil
                        )
                        
                        let _text: String = _attributedString.string
                        
                        guard !_text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        else
                        {
                            continuation.resume(throwing: DocumentExtractionError.extractionFailed)
                            return
                        }

                        continuation.resume(returning: _text)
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
