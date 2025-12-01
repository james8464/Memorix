import SwiftUI
import Foundation

// Tracks active formatting state while parsing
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

class MarkupParser
{
    // main parser - converts markup like **bold** and <mark>highlight</mark> to AttributedString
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
            // handle escaped characters first so they don't get parsed as formatting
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
            
            // HTML entities need to be decoded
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

            // bold uses ** so it doesn't conflict with single * for italic
            if isAtString(position: currentPosition, in: characters, lookingFor: "**")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isBold.toggle()
                currentPosition += 2
                continue
            }

            // strikethrough with ~~
            if isAtString(position: currentPosition, in: characters, lookingFor: "~~")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isStrikethrough.toggle()
                currentPosition += 2
                continue
            }
            
            // single * for italic (check after ** to avoid conflicts)
            if isAtString(position: currentPosition, in: characters, lookingFor: "*")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isItalic.toggle()
                currentPosition += 1
                continue
            }
            
            // HTML underline tags
            if isAtString(position: currentPosition, in: characters, lookingFor: "<u>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isUnderlined = true
                currentPosition += 3
                continue
            }
            
            if isAtString(position: currentPosition, in: characters, lookingFor: "</u>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isUnderlined = false
                currentPosition += 4
                continue
            }
            
            // highlight tags can have custom colors via style attribute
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
                        // default to yellow if no color specified
                        currentFormatting.highlightColor = .yellow
                    }
                    
                    currentPosition = tagEnd + 1
                    continue
                }
            }
            
            if isAtString(position: currentPosition, in: characters, lookingFor: "</mark>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.highlightColor = nil
                currentPosition += 7
                continue
            }
            
            // subscript and superscript are mutually exclusive
            if isAtString(position: currentPosition, in: characters, lookingFor: "<sub>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isSubscript = true
                currentFormatting.isSuperscript = false
                currentPosition += 5
                continue
            }
            
            if isAtString(position: currentPosition, in: characters, lookingFor: "</sub>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isSubscript = false
                currentPosition += 6
                continue
            }
            
            if isAtString(position: currentPosition, in: characters, lookingFor: "<sup>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isSuperscript = true
                currentFormatting.isSubscript = false
                currentPosition += 5
                continue
            }
            
            if isAtString(position: currentPosition, in: characters, lookingFor: "</sup>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.isSuperscript = false
                currentPosition += 6
                continue
            }
            
            // span tags can set text color or highlight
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
            
            if isAtString(position: currentPosition, in: characters, lookingFor: "</span>")
            {
                addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
                textBuffer = ""
                currentFormatting.textColor = nil
                currentFormatting.highlightColor = nil
                currentPosition += 7
                continue
            }
            
            // regular character, just add it to the buffer
            textBuffer.append(characters[currentPosition])
            currentPosition += 1
        }
        
        // flush any remaining buffered text
        addFormattedText(text: textBuffer, to: &result, using: currentFormatting)
        
        return applyDefaults(
            to: result,
            fontSize: defaultFontSize,
            fontWeight: defaultFontWeight,
            textColor: defaultTextColor
        )
    }
    
    // remove all markup and return plain text
    static func stripMarkup(_ inputString: String) -> String
    {
        var result = inputString
        
        // decode HTML entities first
        result = result.replacingOccurrences(of: "&lt;", with: "<")
        result = result.replacingOccurrences(of: "&gt;", with: ">")
        
        // strip markdown
        result = result.replacingOccurrences(of: "**", with: "")
        result = result.replacingOccurrences(of: "*", with: "")
        result = result.replacingOccurrences(of: "~~", with: "")
        
        // remove closing tags
        let simpleTags =
            [
                "<u>",
                "</u>",
                "</mark>",
                "</sub>",
                "</sup>",
                "</span>"
            ]
        
        for tag in simpleTags
        {
            result = result.replacingOccurrences(of: tag, with: "")
        }
        
        // opening tags with attributes need special handling
        result = removeOpeningTag(from: result, tagName: "mark")
        result = removeOpeningTag(from: result, tagName: "span")
        
        return result
    }
}

// helper functions

private func getColorFromName(_ colorName: String) -> Color?
{
    return AppColors.colorFromName(colorName)
}

// apply all the formatting attributes to a chunk of text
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
    
    // Bold and italic use presentation intent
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
    
    if formatting.isUnderlined
    {
        formattedText[textRange].underlineStyle = .single
    }
    
    if formatting.isStrikethrough
    {
        formattedText[textRange].strikethroughStyle = .single
    }
    
    if let highlightColor = formatting.highlightColor
    {
        formattedText[textRange].backgroundColor = highlightColor
    }
    
    if let textColor = formatting.textColor
    {
        formattedText[textRange].foregroundColor = textColor
    }
    
    // Subscript/superscript use baseline offset
    if formatting.isSubscript
    {
        formattedText[textRange].baselineOffset = -3
    }
    
    if formatting.isSuperscript
    {
        formattedText[textRange].baselineOffset = 3
    }
    
    result.append(formattedText)
}

// Check if we're at the start of a specific string pattern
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

// Find where an HTML tag closes (the > character)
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

// Extract color value from HTML style attribute like style="color: red"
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

// Remove opening tags that might have attributes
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
            // Malformed tag, bail out
            break
        }
    }
    
    return result
}

// Apply default font and color to runs that don't have them set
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

// JSON loading helpers for flashcard sets

extension MarkupParser
{
    // Load simple Flashcard objects - supports multiple key names for flexibility
    static func loadFlashcardsFromJSON(
        fileURL: URL,
        parseMarkup: Bool = false
    ) -> [Flashcard]
    {
        guard let data = try? Data(contentsOf: fileURL)
        else
        {
            return []
        }
        
        guard let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
        else
        {
            return []
        }
        
        guard let cardsAny = json["cards"] as? [Any]
        else
        {
            return []
        }
        
        var cards: [Flashcard] = []
        
        for item in cardsAny
        {
            if let dict = item as? [String: Any]
            {
                // Try different key names that various formats might use
                let termKeys =
                    [
                        "term",
                        "front",
                        "question",
                        "prompt"
                    ]
                
                let defKeys =
                    [
                        "definition",
                        "back",
                        "answer",
                        "response"
                    ]
                
                if let term = termKeys.compactMap({ dict[$0] as? String }).first,
                   let def = defKeys.compactMap({ dict[$0] as? String }).first
                {
                    cards.append(Flashcard(term: term, definition: def))
                }
            }
        }
        
        return cards
    }
    
    // Load with markup already parsed into AttributedStrings
    static func loadFlashcardsWithMarkup(
        fileURL: URL
    ) -> [(AttributedString, AttributedString)]
    {
        guard let data = try? Data(contentsOf: fileURL)
        else
        {
            return []
        }
        
        guard let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
        else
        {
            return []
        }
        
        guard let cardsAny = json["cards"] as? [[String: Any]]
        else
        {
            return []
        }
        
        var loaded: [(AttributedString, AttributedString)] = []
        
        for card in cardsAny
        {
            let rawTerm = (card["term"] as? String) ?? ""
            let rawDef = (card["definition"] as? String) ?? ""
            let termAttr = parseSavedMarkup(rawTerm)
            let defAttr = parseSavedMarkup(rawDef)
            
            // Skip empty cards
            let termPlain = String(termAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            let defPlain = String(defAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            
            if !termPlain.isEmpty, !defPlain.isEmpty
            {
                loaded.append((termAttr, defAttr))
            }
        }
        
        return loaded
    }
    
    // Load CardDrafts with media paths for the editor
    static func loadCardDraftsFromJSON(
        fileURL: URL
    ) -> [CardDraft]
    {
        guard let data = try? Data(contentsOf: fileURL)
        else
        {
            return []
        }
        
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else
        {
            return []
        }
        
        guard let cards = json["cards"] as? [[String: Any]]
        else
        {
            return []
        }
        
        var loaded: [CardDraft] = []
        
        for card in cards
        {
            let termStr = (card["term"] as? String) ?? ""
            let termAttr = parseSavedMarkup(termStr)
            let defStr = (card["definition"] as? String) ?? ""
            let defAttr = parseSavedMarkup(defStr)
            let termMedia = card["termMediaPath"] as? String
            let defMedia = card["definitionMediaPath"] as? String
            
            loaded.append(
                CardDraft(
                    term: termAttr,
                    definition: defAttr,
                    termMediaPath: termMedia,
                    definitionMediaPath: defMedia
                )
            )
        }
        
        return loaded
    }
    
    // Quick count without loading all the data
    static func getCardCount(from fileURL: URL) -> Int
    {
        guard let data = try? Data(contentsOf: fileURL)
        else
        {
            return 0
        }
        
        guard let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
        else
        {
            return 0
        }
        
        guard let cards = json["cards"] as? [Any]
        else
        {
            return 0
        }
        
        return cards.count
    }
}
