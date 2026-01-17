
import SwiftUI
import Foundation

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
    // converts markup like **bold** and <mark>highlight</mark> to AttributedString
    static func parseSavedMarkup(
        _ inputString: String,
        defaultFontSize: CGFloat = 18,
        defaultFontWeight: Font.Weight = .regular,
        defaultTextColor: Color = AppColors.primaryText
    ) -> AttributedString
    {
        var _result = AttributedString("")
        var _currentFormatting = TextFormatting()
        let _characters = Array(inputString)
        var _currentPosition = 0
        var _textBuffer = ""

        while _currentPosition < _characters.count
        {
            // escaped chars need handling first to avoid being parsed as formatting
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "\\*")
            {
                _textBuffer.append("*")
                _currentPosition += 2
                continue
            }

            if isAtString(position: _currentPosition, in: _characters, lookingFor: "\\~")
            {
                _textBuffer.append("~")
                _currentPosition += 2
                continue
            }
            
            // decode HTML entities
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "&lt;")
            {
                _textBuffer.append("<")
                _currentPosition += 4
                continue
            }

            if isAtString(position: _currentPosition, in: _characters, lookingFor: "&gt;")
            {
                _textBuffer.append(">")
                _currentPosition += 4
                continue
            }

            // bold uses ** so it doesn't conflict with single * for italic
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "**")
            {
                addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
                _textBuffer = ""
                _currentFormatting.isBold.toggle()
                _currentPosition += 2
                continue
            }

            // strikethrough with ~~
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "~~")
            {
                addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
                _textBuffer = ""
                _currentFormatting.isStrikethrough.toggle()
                _currentPosition += 2
                continue
            }
            
            // single * for italic (check after ** to avoid conflicts)
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "*")
            {
                addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
                _textBuffer = ""
                _currentFormatting.isItalic.toggle()
                _currentPosition += 1
                continue
            }
            
            // HTML underline tags
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<u>")
            {
                addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
                _textBuffer = ""
                _currentFormatting.isUnderlined = true
                _currentPosition += 3
                continue
            }
            
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</u>")
            {
                addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
                _textBuffer = ""
                _currentFormatting.isUnderlined = false
                _currentPosition += 4
                continue
            }
            
            // highlight tags can have custom colors via style attribute
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<mark")
            {
                if let _tagEnd = findTagEnd(startPosition: _currentPosition, in: _characters)
                {
                    let _tag = String(_characters[_currentPosition..._tagEnd])
                    addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
                    _textBuffer = ""
                    
                    if let _color = extractColorFromStyle(tag: _tag, styleAttribute: "style=\"background-color:")
                    {
                        _currentFormatting.highlightColor = _color
                    }
                    else
                    {
                        // default to yellow if no color specified
                        _currentFormatting.highlightColor = .yellow
                    }
                    
                    _currentPosition = _tagEnd + 1
                    continue
                }
            }
            
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</mark>")
            {
                addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
                _textBuffer = ""
                _currentFormatting.highlightColor = nil
                _currentPosition += 7
                continue
            }
            
            // subscript and superscript are mutually exclusive
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<sub>")
            {
                addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
                _textBuffer = ""
                _currentFormatting.isSubscript = true
                _currentFormatting.isSuperscript = false
                _currentPosition += 5
                continue
            }
            
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</sub>")
            {
                addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
                _textBuffer = ""
                _currentFormatting.isSubscript = false
                _currentPosition += 6
                continue
            }
            
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<sup>")
            {
                addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
                _textBuffer = ""
                _currentFormatting.isSuperscript = true
                _currentFormatting.isSubscript = false
                _currentPosition += 5
                continue
            }
            
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</sup>")
            {
                addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
                _textBuffer = ""
                _currentFormatting.isSuperscript = false
                _currentPosition += 6
                continue
            }
            
            // span tags can set text color or highlight
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<span")
            {
                if let _tagEnd = findTagEnd(startPosition: _currentPosition, in: _characters)
                {
                    let _tag = String(_characters[_currentPosition..._tagEnd])
                    addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
                    _textBuffer = ""
                    
                    if let _color = extractColorFromStyle(tag: _tag, styleAttribute: "style=\"color:")
                    {
                        _currentFormatting.textColor = _color
                    }
                    else if let _highlightColor = extractColorFromStyle(tag: _tag, styleAttribute: "style=\"background-color:")
                    {
                        _currentFormatting.highlightColor = _highlightColor
                    }
                    
                    _currentPosition = _tagEnd + 1
                    continue
                }
            }
            
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</span>")
            {
                addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
                _textBuffer = ""
                _currentFormatting.textColor = nil
                _currentFormatting.highlightColor = nil
                _currentPosition += 7
                continue
            }
            
            // regular character, just add it to the buffer
            _textBuffer.append(_characters[_currentPosition])
            _currentPosition += 1
        }
        
        // flush any remaining buffered text
        addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
        
        return applyDefaults(
            to: _result,
            fontSize: defaultFontSize,
            fontWeight: defaultFontWeight,
            textColor: defaultTextColor
        )
    }
    
    // remove all markup and return plain text
    static func stripMarkup(_ inputString: String) -> String
    {
        var s = inputString
        // decode HTML entities
        s = s.replacingOccurrences(of: "&lt;", with: "<")
        s = s.replacingOccurrences(of: "&gt;", with: ">")
        // remove markdown markers
        for marker in ["**", "*", "~~"] {
            s = s.replacingOccurrences(of: marker, with: "")
        }
        // remove simple tags
        for tag in ["<u>", "</u>", "</mark>", "</sub>", "</sup>", "</span>"] {
            s = s.replacingOccurrences(of: tag, with: "")
        }
        // remove opening tags with attributes
        s = removeOpeningTag(from: s, tagName: "mark")
        s = removeOpeningTag(from: s, tagName: "span")
        return s
    }
}

// helper functions

private func getColorFromName(_ colorName: String) -> Color?
{
    AppColors.colorFromName(colorName)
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
    
    var _formattedText = AttributedString(text)
    let _textRange = _formattedText.startIndex..<_formattedText.endIndex
    
    // bold and italic use presentation intent
    var _presentationIntent: InlinePresentationIntent = []
    
    if formatting.isBold
    {
        _presentationIntent.insert(.stronglyEmphasized)
    }
    
    if formatting.isItalic
    {
        _presentationIntent.insert(.emphasized)
    }
    
    if !_presentationIntent.isEmpty
    {
        _formattedText[_textRange].inlinePresentationIntent = _presentationIntent
    }
    
    if formatting.isUnderlined
    {
        _formattedText[_textRange].underlineStyle = .single
    }
    
    if formatting.isStrikethrough
    {
        _formattedText[_textRange].strikethroughStyle = .single
    }
    
    if let _highlightColor = formatting.highlightColor
    {
        _formattedText[_textRange].backgroundColor = _highlightColor
    }
    
    if let _textColor = formatting.textColor
    {
        _formattedText[_textRange].foregroundColor = _textColor
    }
    
    // subscript/superscript use baseline offset
    if formatting.isSubscript
    {
        _formattedText[_textRange].baselineOffset = -3
    }
    
    if formatting.isSuperscript
    {
        _formattedText[_textRange].baselineOffset = 3
    }
    
    result.append(_formattedText)
}

// check if we're at the start of a specific string pattern
private func isAtString(
    position: Int,
    in characters: [Character],
    lookingFor: String
) -> Bool
{
    let _lookingForCount = lookingFor.count
    
    if position + _lookingForCount > characters.count
    {
        return false
    }
    
    let _substring = String(characters[position..<(position + _lookingForCount)])
    return _substring == lookingFor
}

// find where an HTML tag closes (the > character)
private func findTagEnd(
    startPosition: Int,
    in characters: [Character]
) -> Int?
{
    var _position = startPosition
    
    while _position < characters.count
    {
        if characters[_position] == ">"
        {
            return _position
        }
        _position += 1
    }
    
    return nil
}

// extract color value from HTML style attribute like style="color: red"
private func extractColorFromStyle(
    tag: String,
    styleAttribute: String
) -> Color?
{
    if let _styleRange = tag.range(of: styleAttribute)
    {
        let _afterStyle = tag[_styleRange.upperBound...]
        
        if let _endQuote = _afterStyle.firstIndex(of: "\"")
        {
            let _colorName = String(_afterStyle[..<_endQuote]).trimmingCharacters(in: .whitespaces)
            return getColorFromName(_colorName)
        }
    }
    
    return nil
}

// remove opening tags that might have attributes
private func removeOpeningTag(from text: String, tagName: String) -> String
{
    var _result = text
    let _openingTag = "<\(tagName)"
    
    while let _tagStart = _result.range(of: _openingTag)
    {
        if let _tagEnd = _result[_tagStart.lowerBound...].firstIndex(of: ">")
        {
            _result.removeSubrange(_tagStart.lowerBound..._tagEnd)
        }
        else
        {
            // malformed tag, bail out
            break
        }
    }
    
    return _result
}

// apply default font and color to runs that don't have them set
private func applyDefaults(
    to attributedString: AttributedString,
    fontSize: CGFloat,
    fontWeight: Font.Weight,
    textColor: Color
) -> AttributedString
{
    var _result = attributedString
    
    for _run in _result.runs
    {
        let _range = _run.range
        
        if _run.attributes.font == nil
        {
            _result[_range].font = .system(size: fontSize, weight: fontWeight)
        }
        
        if _run.attributes.foregroundColor == nil
        {
            _result[_range].foregroundColor = textColor
        }
    }
    
    return _result
}

// JSON loading helpers for flashcard sets

extension MarkupParser
{
    private static func loadJSONDict(from fileURL: URL) -> [String: Any]?
    {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data, options: [])) as? [String: Any]
    }

    private static func loadCardsArray(from json: [String: Any]) -> [[String: Any]]
    {
        (json["cards"] as? [[String: Any]]) ?? []
    }
    // load simple Flashcard objects - support multiple key names for flexibility
    static func loadFlashcardsFromJSON(
        fileURL: URL,
        parseMarkup: Bool = false
    ) -> [Flashcard]
    {
        guard let json = loadJSONDict(from: fileURL) else { return [] }
        let cardsAny = (json["cards"] as? [Any]) ?? []
        let termKeys = ["term", "front", "question", "prompt"]
        let defKeys = ["definition", "back", "answer", "response"]
        var cards: [Flashcard] = []
        for item in cardsAny {
            if let dict = item as? [String: Any] {
                if let term = termKeys.compactMap({ dict[$0] as? String }).first,
                   let def = defKeys.compactMap({ dict[$0] as? String }).first {
                    let termMedia = dict["termMediaPath"] as? String
                    let defMedia = dict["definitionMediaPath"] as? String
                    cards.append(Flashcard(term: term, definition: def, termMediaPath: termMedia, definitionMediaPath: defMedia))
                }
            }
        }
        return cards
    }
    
    // load with markup already parsed into AttributedStrings
    static func loadFlashcardsWithMarkup(
        fileURL: URL
    ) -> [(AttributedString, AttributedString)]
    {
        guard let json = loadJSONDict(from: fileURL) else { return [] }
        let cards = loadCardsArray(from: json)
        var loaded: [(AttributedString, AttributedString)] = []
        for card in cards {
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
    
    // load with markup and media paths
    static func loadFlashcardsWithMarkupAndMedia(
        fileURL: URL
    ) -> [(term: AttributedString, definition: AttributedString, termMediaPath: String?, definitionMediaPath: String?)]
    {
        guard let json = loadJSONDict(from: fileURL) else { return [] }
        let cards = loadCardsArray(from: json)
        var loaded: [(term: AttributedString, definition: AttributedString, termMediaPath: String?, definitionMediaPath: String?)] = []
        for card in cards {
            let rawTerm = (card["term"] as? String) ?? ""
            let rawDef = (card["definition"] as? String) ?? ""
            let termAttr = parseSavedMarkup(rawTerm)
            let defAttr = parseSavedMarkup(rawDef)
            let termMedia = card["termMediaPath"] as? String
            let defMedia = card["definitionMediaPath"] as? String
            let termPlain = String(termAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            let defPlain = String(defAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            if !termPlain.isEmpty, !defPlain.isEmpty {
                loaded.append((termAttr, defAttr, termMedia, defMedia))
            }
        }
        return loaded
    }
    
    // load CardDrafts with media paths for the editor
    static func loadCardDraftsFromJSON(
        fileURL: URL
    ) -> [CardDraft]
    {
        guard let json = loadJSONDict(from: fileURL) else { return [] }
        let cards = loadCardsArray(from: json)
        var loaded: [CardDraft] = []
        for card in cards {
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
    
    // quick count without loading all the data
    static func getCardCount(from fileURL: URL) -> Int
    {
        guard let json = loadJSONDict(from: fileURL) else { return 0 }
        return ((json["cards"] as? [Any]) ?? []).count
    }
}
