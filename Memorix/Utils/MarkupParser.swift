//
//  MarkupParser.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation

// MARK: - Text Formatting Structure

/// A simple struct to keep track of text formatting during parsing
struct TextFormatting
{
    var isBold = false
    var isItalic = false
    var isUnderlined = false
    var isStrikethrough = false
    var highlightColor: Color? = nil
    var textColor: Color? = nil
    var isSubscript = false
    var isSuperscript = false
}

// MARK: - Markup Parser

/// A utility class for parsing saved markup into AttributedString formatting
class MarkupParser
{
    /// Parse saved markup and create formatted text with customizable defaults
    /// - Parameters:
    ///   - inputString: The markup string to parse
    ///   - defaultFontSize: Font size for text without explicit formatting
    ///   - defaultFontWeight: Font weight for text without explicit formatting
    ///   - defaultTextColor: Text color for text without explicit formatting
    /// - Returns: AttributedString with formatting applied
    static func parseSavedMarkup(
        _ inputString: String,
        defaultFontSize: CGFloat = 18,
        defaultFontWeight: Font.Weight = .regular,
        defaultTextColor: Color = AppColors.primaryText
    ) -> AttributedString
    {
        var result = AttributedString("")
        var currentFormatting = TextFormatting()
        let characters = Array(inputString)
        var currentPosition = 0
        var textBuffer = ""
        
        while currentPosition < characters.count
        {
            // Handle escaped characters
            if isAtString(position: currentPosition, in: characters, lookingFor: "\\*")
            {
                textBuffer.append("*")
                currentPosition += 2
                continue
            }
            
            if isAtString(position: currentPosition, in: characters, lookingFor: "\\~")
            {
                textBuffer.append("~")
                currentPosition += 2
                continue
            }
            
            // Handle HTML entities
            if isAtString(position: currentPosition, in: characters, lookingFor: "&lt;")
            {
                textBuffer.append("<")
                currentPosition += 4
                continue
            }
            
            if isAtString(position: currentPosition, in: characters, lookingFor: "&gt;")
            {
                textBuffer.append(">")
                currentPosition += 4
                continue
            }
            
            // Handle bold formatting
            if isAtString(position: currentPosition, in: characters, lookingFor: "**")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isBold.toggle()
                currentPosition += 2
                continue
            }
            
            // Handle strikethrough formatting
            if isAtString(position: currentPosition, in: characters, lookingFor: "~~")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isStrikethrough.toggle()
                currentPosition += 2
                continue
            }
            
            // Handle italic formatting
            if isAtString(position: currentPosition, in: characters, lookingFor: "*")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isItalic.toggle()
                currentPosition += 1
                continue
            }
            
            // Handle underline start
            if isAtString(position: currentPosition, in: characters, lookingFor: "<u>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isUnderlined = true
                currentPosition += 3
                continue
            }
            
            // Handle underline end
            if isAtString(position: currentPosition, in: characters, lookingFor: "</u>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isUnderlined = false
                currentPosition += 4
                continue
            }
            
            // Handle highlight start
            if isAtString(position: currentPosition, in: characters, lookingFor: "<mark")
            {
                if let tagEnd = findTagEnd(startPosition: currentPosition, in: characters)
                {
                    let tag = String(characters[currentPosition...tagEnd])
                    addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                    textBuffer = ""
                    
                    if let color = extractColorFromStyle(tag: tag, styleAttribute: "style=\"background-color:")
                    {
                        currentFormatting.highlightColor = color
                    }
                    else
                    {
                        currentFormatting.highlightColor = .yellow
                    }
                    
                    currentPosition = tagEnd + 1
                    continue
                }
            }
            
            // Handle highlight end
            if isAtString(position: currentPosition, in: characters, lookingFor: "</mark>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.highlightColor = nil
                currentPosition += 7
                continue
            }
            
            // Handle subscript start
            if isAtString(position: currentPosition, in: characters, lookingFor: "<sub>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isSubscript = true
                currentFormatting.isSuperscript = false
                currentPosition += 5
                continue
            }
            
            // Handle subscript end
            if isAtString(position: currentPosition, in: characters, lookingFor: "</sub>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isSubscript = false
                currentPosition += 6
                continue
            }
            
            // Handle superscript start
            if isAtString(position: currentPosition, in: characters, lookingFor: "<sup>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isSuperscript = true
                currentFormatting.isSubscript = false
                currentPosition += 5
                continue
            }
            
            // Handle superscript end
            if isAtString(position: currentPosition, in: characters, lookingFor: "</sup>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isSuperscript = false
                currentPosition += 6
                continue
            }
            
            // Handle span tags
            if isAtString(position: currentPosition, in: characters, lookingFor: "<span")
            {
                if let tagEnd = findTagEnd(startPosition: currentPosition, in: characters)
                {
                    let tag = String(characters[currentPosition...tagEnd])
                    addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                    textBuffer = ""
                    
                    if let color = extractColorFromStyle(tag: tag, styleAttribute: "style=\"color:")
                    {
                        currentFormatting.textColor = color
                    }
                    else if let highlightColor = extractColorFromStyle(tag: tag, styleAttribute: "style=\"background-color:")
                    {
                        currentFormatting.highlightColor = highlightColor
                    }
                    
                    currentPosition = tagEnd + 1
                    continue
                }
            }
            
            // Handle span end
            if isAtString(position: currentPosition, in: characters, lookingFor: "</span>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.textColor = nil
                currentFormatting.highlightColor = nil
                currentPosition += 7
                continue
            }
            
            // Add regular character to buffer
            textBuffer.append(characters[currentPosition])
            currentPosition += 1
        }
        
        // Add any remaining text
        addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
        
        // Apply default formatting
        return applyDefaults(
            to: result,
            fontSize: defaultFontSize,
            fontWeight: defaultFontWeight,
            textColor: defaultTextColor
        )
    }
    
    /// Strip all formatting from markup text
    /// - Parameter inputString: The markup string to strip
    /// - Returns: Plain text without any formatting tags
    static func stripMarkup(_ inputString: String) -> String
    {
        var result = inputString
        
        // Replace HTML entities
        result = result.replacingOccurrences(of: "&lt;", with: "<")
        result = result.replacingOccurrences(of: "&gt;", with: ">")
        
        // Remove markdown formatting
        result = result.replacingOccurrences(of: "**", with: "")
        result = result.replacingOccurrences(of: "*", with: "")
        result = result.replacingOccurrences(of: "~~", with: "")
        
        // Remove simple HTML tags
        let simpleTags = ["<u>", "</u>", "</mark>", "</sub>", "</sup>", "</span>"]
        for tag in simpleTags
        {
            result = result.replacingOccurrences(of: tag, with: "")
        }
        
        // Remove opening tags with attributes
        result = removeOpeningTag(from: result, tagName: "mark")
        result = removeOpeningTag(from: result, tagName: "span")
        
        return result
    }
}

// MARK: - Helper Functions

/// Helper function to convert color names to SwiftUI colors
private func getColorFromName(_ colorName: String) -> Color?
{
    return AppColors.colorFromName(colorName)
}

/// Helper function to apply formatting to text and add it to the result
private func addFormattedText(
    text: String,
    to result: inout AttributedString,
    using formatting: TextFormatting
)
{
    if text.isEmpty
    {
        return
    }
    
    var formattedText = AttributedString(text)
    let textRange = formattedText.startIndex..<formattedText.endIndex
    
    // Apply bold and italic
    var presentationIntent: InlinePresentationIntent = []
    if formatting.isBold
    {
        presentationIntent.insert(.stronglyEmphasized)
    }
    if formatting.isItalic
    {
        presentationIntent.insert(.emphasized)
    }
    if !presentationIntent.isEmpty
    {
        formattedText[textRange].inlinePresentationIntent = presentationIntent
    }
    
    // Apply underline
    if formatting.isUnderlined
    {
        formattedText[textRange].underlineStyle = .single
    }
    
    // Apply strikethrough
    if formatting.isStrikethrough
    {
        formattedText[textRange].strikethroughStyle = .single
    }
    
    // Apply highlight color
    if let highlightColor = formatting.highlightColor
    {
        formattedText[textRange].backgroundColor = highlightColor
    }
    
    // Apply text color
    if let textColor = formatting.textColor
    {
        formattedText[textRange].foregroundColor = textColor
    }
    
    // Apply subscript
    if formatting.isSubscript
    {
        formattedText[textRange].baselineOffset = -3
    }
    
    // Apply superscript
    if formatting.isSuperscript
    {
        formattedText[textRange].baselineOffset = 3
    }
    
    result.append(formattedText)
}

/// Helper function to check if we're at the start of a specific string
private func isAtString(
    position: Int,
    in characters: [Character],
    lookingFor: String
) -> Bool
{
    let lookingForCount = lookingFor.count
    if position + lookingForCount > characters.count
    {
        return false
    }
    
    let substring = String(characters[position..<(position + lookingForCount)])
    return substring == lookingFor
}

/// Helper function to find the end of an HTML tag
private func findTagEnd(
    startPosition: Int,
    in characters: [Character]
) -> Int?
{
    var position = startPosition
    while position < characters.count
    {
        if characters[position] == ">"
        {
            return position
        }
        position += 1
    }
    return nil
}

/// Helper function to extract color from HTML style attribute
private func extractColorFromStyle(
    tag: String,
    styleAttribute: String
) -> Color?
{
    if let styleRange = tag.range(of: styleAttribute)
    {
        let afterStyle = tag[styleRange.upperBound...]
        if let endQuote = afterStyle.firstIndex(of: "\"")
        {
            let colorName = String(afterStyle[..<endQuote]).trimmingCharacters(in: .whitespaces)
            return getColorFromName(colorName)
        }
    }
    return nil
}

/// Helper function to remove opening HTML tags with attributes
private func removeOpeningTag(from text: String, tagName: String) -> String
{
    var result = text
    let openingTag = "<\(tagName)"
    
    while let tagStart = result.range(of: openingTag)
    {
        if let tagEnd = result[tagStart.lowerBound...].firstIndex(of: ">")
        {
            result.removeSubrange(tagStart.lowerBound...tagEnd)
        }
        else
        {
            break
        }
    }
    
    return result
}

/// Apply default formatting to an AttributedString
private func applyDefaults(
    to attributedString: AttributedString,
    fontSize: CGFloat,
    fontWeight: Font.Weight,
    textColor: Color
) -> AttributedString
{
    var result = attributedString
    for run in result.runs
    {
        let range = run.range
        if run.attributes.font == nil
        {
            result[range].font = .system(size: fontSize, weight: fontWeight)
        }
        if run.attributes.foregroundColor == nil
        {
            result[range].foregroundColor = textColor
        }
    }
    return result
}

// MARK: - Flashcard Set Loading

/// Loads flashcard sets from JSON files with centralized logic
extension MarkupParser {
    
    /// Loads flashcards from a JSON file with consistent parsing logic
    /// - Parameters:
    ///   - fileURL: The URL of the JSON file to load
    ///   - parseMarkup: Whether to parse markup formatting (default: false for simple Flashcard objects)
    /// - Returns: Array of Flashcard objects loaded from the file
    static func loadFlashcardsFromJSON(
        fileURL: URL,
        parseMarkup: Bool = false
    ) -> [Flashcard] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        guard let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] else { return [] }
        guard let cardsAny = json["cards"] as? [Any] else { return [] }
        
        var cards: [Flashcard] = []
        for item in cardsAny {
            if let dict = item as? [String: Any] {
                let termKeys = ["term", "front", "question", "prompt"]
                let defKeys = ["definition", "back", "answer", "response"]
                if let term = termKeys.compactMap({ dict[$0] as? String }).first,
                   let def = defKeys.compactMap({ dict[$0] as? String }).first {
                    cards.append(Flashcard(term: term, definition: def))
                }
            }
        }
        return cards
    }
    
    /// Loads flashcards with markup parsing for display purposes
    /// - Parameter fileURL: The URL of the JSON file to load
    /// - Returns: Array of tuples containing (AttributedString term, AttributedString definition)
    static func loadFlashcardsWithMarkup(
        fileURL: URL
    ) -> [(AttributedString, AttributedString)] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        guard let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] else { return [] }
        guard let cardsAny = json["cards"] as? [[String: Any]] else { return [] }
        
        var loaded: [(AttributedString, AttributedString)] = []
        for card in cardsAny {
            let rawTerm = (card["term"] as? String) ?? ""
            let rawDef = (card["definition"] as? String) ?? ""
            let termAttr = parseSavedMarkup(rawTerm)
            let defAttr = parseSavedMarkup(rawDef)
            let termPlain = String(termAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            let defPlain = String(defAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            if !termPlain.isEmpty, !defPlain.isEmpty {
                loaded.append((termAttr, defAttr))
            }
        }
        return loaded
    }
    
    /// Loads flashcards with media paths for NewCardsView
    /// - Parameter fileURL: The URL of the JSON file to load
    /// - Returns: Array of CardDraft objects with markup parsing and media paths
    static func loadCardDraftsFromJSON(
        fileURL: URL
    ) -> [CardDraft] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        guard let cards = json["cards"] as? [[String: Any]] else { return [] }
        
        var loaded: [CardDraft] = []
        for card in cards {
            let termStr = (card["term"] as? String) ?? ""
            let termAttr = parseSavedMarkup(termStr)
            let defStr = (card["definition"] as? String) ?? ""
            let defAttr = parseSavedMarkup(defStr)
            let termMedia = card["termMediaPath"] as? String
            let defMedia = card["definitionMediaPath"] as? String
            loaded.append(CardDraft(term: termAttr, definition: defAttr, termMediaPath: termMedia, definitionMediaPath: defMedia))
        }
        return loaded
    }
    
    /// Gets the count of cards in a JSON file without loading all the data
    /// - Parameter fileURL: The URL of the JSON file to check
    /// - Returns: Number of cards in the file, or 0 if unable to read
    static func getCardCount(from fileURL: URL) -> Int {
        guard let data = try? Data(contentsOf: fileURL) else { return 0 }
        guard let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] else { return 0 }
        guard let cards = json["cards"] as? [Any] else { return 0 }
        return cards.count
    }
}
