// humanised

import Foundation
import AppKit
import UniformTypeIdentifiers

struct DocumentExtractor
{
    static func extractText(from url: URL) throws -> String
    {
        print("🔵 [DocumentExtractor] Extracting text from: \(url.lastPathComponent)")
        let _fileExtension = url.pathExtension.lowercased()
        print("🔵 [DocumentExtractor] File extension: \(_fileExtension)")
        
        if _fileExtension == "docx" || _fileExtension == "doc"
        {
            let _text = try extractFromWordDocument(url: url)
            print("🟢 [DocumentExtractor] Successfully extracted \(_text.count) characters")
            return _text
        }
        else
        {
            print("🔴 [DocumentExtractor] Unsupported format: \(_fileExtension)")
            throw DocumentExtractionError.unsupportedFormat
        }
    }
    
    private static func extractFromWordDocument(url: URL) throws -> String
    {
        if #available(macOS 12.0, *)
        {
            return try extractFromWordDocumentModern(url: url)
        }
        else
        {
            return try extractFromWordDocumentLegacy(url: url)
        }
    }
    
    @available(macOS 12.0, *)
    private static func extractFromWordDocumentModern(url: URL) throws -> String
    {
        guard let _attributedString = try? NSAttributedString(
            url: url,
            options:
            [
                .documentType: NSAttributedString.DocumentType.rtf
            ],
            documentAttributes: nil
        )
        else
        {
            if let _plainText = try? String(contentsOf: url, encoding: .utf8)
            {
                return _plainText
            }
            throw DocumentExtractionError.extractionFailed
        }
        
        return _attributedString.string
    }
    
    private static func extractFromWordDocumentLegacy(url: URL) throws -> String
    {
        if let _plainText = try? String(contentsOf: url, encoding: .utf8)
        {
            return _plainText
        }
        
        if let _data = try? Data(contentsOf: url),
           let _attributedString = NSAttributedString(
            html: _data,
            options:
            [
                .documentType: NSAttributedString.DocumentType.html
            ],
            documentAttributes: nil
           )
        {
            return _attributedString.string
        }
        
        throw DocumentExtractionError.extractionFailed
    }
}

enum DocumentExtractionError: Error
{
    case unsupportedFormat
    case extractionFailed
    
    var localizedDescription: String
    {
        switch self
        {
        case .unsupportedFormat:
            return "Unsupported document format. Please use .docx or .doc files."
        case .extractionFailed:
            return "Failed to extract text from document."
        }
    }
}

