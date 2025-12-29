// humanised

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
        var _result = inputString
        
        // decode HTML entities first
        _result = _result.replacingOccurrences(of: "&lt;", with: "<")
        _result = _result.replacingOccurrences(of: "&gt;", with: ">")
        
        // strip markdown
        _result = _result.replacingOccurrences(of: "**", with: "")
        _result = _result.replacingOccurrences(of: "*", with: "")
        _result = _result.replacingOccurrences(of: "~~", with: "")
        
        // remove closing tags
        let _simpleTags =
            [
                "<u>",
                "</u>",
                "</mark>",
                "</sub>",
                "</sup>",
                "</span>"
            ]
        
        for _tag in _simpleTags
        {
            _result = _result.replacingOccurrences(of: _tag, with: "")
        }
        
        // opening tags with attributes need special handling
        _result = removeOpeningTag(from: _result, tagName: "mark")
        _result = removeOpeningTag(from: _result, tagName: "span")
        
        return _result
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
    // load simple Flashcard objects - support multiple key names for flexibility
    static func loadFlashcardsFromJSON(
        fileURL: URL,
        parseMarkup: Bool = false
    ) -> [Flashcard]
    {
        var _data: Data? = nil
        do
        {
            _data = try Data(contentsOf: fileURL)
        }
        catch
        {
        }
        guard let _data = _data
        else
        {
            return []
        }
        
        var _json: [String: Any]? = nil
        do
        {
            _json = try JSONSerialization.jsonObject(with: _data, options: []) as? [String: Any]
        }
        catch
        {
        }
        guard let _json = _json
        else
        {
            return []
        }
        
        guard let _cardsAny = _json["cards"] as? [Any]
        else
        {
            return []
        }
        
        var _cards: [Flashcard] = []
        
        for _item in _cardsAny
        {
            if let _dict = _item as? [String: Any]
            {
                // try different key names that various formats might use
                let _termKeys =
                    [
                        "term",
                        "front",
                        "question",
                        "prompt"
                    ]
                
                let _defKeys =
                    [
                        "definition",
                        "back",
                        "answer",
                        "response"
                    ]
                
                if let _term = _termKeys.compactMap({ _dict[$0] as? String }).first,
                   let _def = _defKeys.compactMap({ _dict[$0] as? String }).first
                {
                    let _termMedia = _dict["termMediaPath"] as? String
                    let _defMedia = _dict["definitionMediaPath"] as? String
                    _cards.append(Flashcard(term: _term, definition: _def, termMediaPath: _termMedia, definitionMediaPath: _defMedia))
                }
            }
        }
        
        return _cards
    }
    
    // load with markup already parsed into AttributedStrings
    static func loadFlashcardsWithMarkup(
        fileURL: URL
    ) -> [(AttributedString, AttributedString)]
    {
        var _data: Data? = nil
        do
        {
            _data = try Data(contentsOf: fileURL)
        }
        catch
        {
        }
        guard let _data = _data
        else
        {
            return []
        }
        
        var _json: [String: Any]? = nil
        do
        {
            _json = try JSONSerialization.jsonObject(with: _data, options: []) as? [String: Any]
        }
        catch
        {
        }
        guard let _json = _json
        else
        {
            return []
        }
        
        guard let _cardsAny = _json["cards"] as? [[String: Any]]
        else
        {
            return []
        }
        
        var _loaded: [(AttributedString, AttributedString)] = []
        
        for _card in _cardsAny
        {
            let _rawTerm = (_card["term"] as? String) ?? ""
            let _rawDef = (_card["definition"] as? String) ?? ""
            let _termAttr = parseSavedMarkup(_rawTerm)
            let _defAttr = parseSavedMarkup(_rawDef)
            
            // skip empty cards
            let _termPlain = String(_termAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            let _defPlain = String(_defAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            
            if !_termPlain.isEmpty, !_defPlain.isEmpty
            {
                _loaded.append((_termAttr, _defAttr))
            }
        }
        
        return _loaded
    }
    
    // load with markup and media paths
    static func loadFlashcardsWithMarkupAndMedia(
        fileURL: URL
    ) -> [(term: AttributedString, definition: AttributedString, termMediaPath: String?, definitionMediaPath: String?)]
    {
        var _data: Data? = nil
        do
        {
            _data = try Data(contentsOf: fileURL)
        }
        catch
        {
        }
        guard let _data = _data
        else
        {
            return []
        }
        
        var _json: [String: Any]? = nil
        do
        {
            _json = try JSONSerialization.jsonObject(with: _data, options: []) as? [String: Any]
        }
        catch
        {
        }
        guard let _json = _json
        else
        {
            return []
        }
        
        guard let _cardsAny = _json["cards"] as? [[String: Any]]
        else
        {
            return []
        }
        
        var _loaded: [(term: AttributedString, definition: AttributedString, termMediaPath: String?, definitionMediaPath: String?)] = []
        
        for _card in _cardsAny
        {
            let _rawTerm = (_card["term"] as? String) ?? ""
            let _rawDef = (_card["definition"] as? String) ?? ""
            let _termAttr = parseSavedMarkup(_rawTerm)
            let _defAttr = parseSavedMarkup(_rawDef)
            let _termMedia = _card["termMediaPath"] as? String
            let _defMedia = _card["definitionMediaPath"] as? String
            
            // skip empty cards
            let _termPlain = String(_termAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            let _defPlain = String(_defAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            
            if !_termPlain.isEmpty, !_defPlain.isEmpty
            {
                _loaded.append((_termAttr, _defAttr, _termMedia, _defMedia))
            }
        }
        
        return _loaded
    }
    
    // load CardDrafts with media paths for the editor
    static func loadCardDraftsFromJSON(
        fileURL: URL
    ) -> [CardDraft]
    {
        var _data: Data? = nil
        do
        {
            _data = try Data(contentsOf: fileURL)
        }
        catch
        {
        }
        guard let _data = _data
        else
        {
            return []
        }
        
        var _json: [String: Any]? = nil
        do
        {
            _json = try JSONSerialization.jsonObject(with: _data) as? [String: Any]
        }
        catch
        {
        }
        guard let _json = _json
        else
        {
            return []
        }
        
        guard let _cards = _json["cards"] as? [[String: Any]]
        else
        {
            return []
        }
        
        var _loaded: [CardDraft] = []
        
        for _card in _cards
        {
            let _termStr = (_card["term"] as? String) ?? ""
            let _termAttr = parseSavedMarkup(_termStr)
            let _defStr = (_card["definition"] as? String) ?? ""
            let _defAttr = parseSavedMarkup(_defStr)
            let _termMedia = _card["termMediaPath"] as? String
            let _defMedia = _card["definitionMediaPath"] as? String
            
            _loaded.append(
                CardDraft(
                    term: _termAttr,
                    definition: _defAttr,
                    termMediaPath: _termMedia,
                    definitionMediaPath: _defMedia
                )
            )
        }
        
        return _loaded
    }
    
    // quick count without loading all the data
    static func getCardCount(from fileURL: URL) -> Int
    {
        var _data: Data? = nil
        do
        {
            _data = try Data(contentsOf: fileURL)
        }
        catch
        {
        }
        guard let _data = _data
        else
        {
            return 0
        }
        
        var _json: [String: Any]? = nil
        do
        {
            _json = try JSONSerialization.jsonObject(with: _data, options: []) as? [String: Any]
        }
        catch
        {
        }
        guard let _json = _json
        else
        {
            return 0
        }
        
        guard let _cards = _json["cards"] as? [Any]
        else
        {
            return 0
        }
        
        return _cards.count
    }
}
