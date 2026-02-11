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
    // parses saved markup
    static func parseSavedMarkup(_ inputString: String, defaultFontSize: CGFloat = 18, defaultFontWeight: Font.Weight = .regular,
        defaultTextColor: Color = AppColours.primaryText) -> AttributedString //OBJECTIVE FC-5.2
    {
        // prepare output and formatting state
        var _result = AttributedString("")
        var _currentFormatting = TextFormatting()
        let _characters = Array(inputString)
        var _currentPosition = 0
        var _textBuffer = ""

        // writes any buffered text using current formatting
        func flush()
        {
            addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting)
            _textBuffer = ""
        }

        while _currentPosition < _characters.count
        {
            // handles escaped punctuation and html entities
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

            // toggles bold text
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "**")
            {
                flush()
                _currentFormatting.isBold.toggle()
                _currentPosition += 2
                continue
            }
            // toggles strikethrough text
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "~~")
            {
                flush()
                _currentFormatting.isStrikethrough.toggle()
                _currentPosition += 2
                continue
            }
            // toggles italic text
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "*")
            {
                flush()
                _currentFormatting.isItalic.toggle()
                _currentPosition += 1
                continue
            }

            // handles underline tags
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<u>")
            {
                flush()
                _currentFormatting.isUnderlined = true
                _currentPosition += 3
                continue
            }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</u>")
            {
                flush()
                _currentFormatting.isUnderlined = false
                _currentPosition += 4
                continue
            }

            // handles highlight tags
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<mark")
            {
                if let _tagEnd = findTagEnd(startPosition: _currentPosition, in: _characters)
                {
                    let _tag = String(_characters[_currentPosition..._tagEnd])
                    flush()
                    var _highlight = Color.yellow
                    if let _color = extractColorFromStyle(tag: _tag, styleAttribute: "style=\"background-color:")
                    {
                        _highlight = _color
                    }
                    _currentFormatting.highlightColor = _highlight
                    _currentPosition = _tagEnd + 1
                    continue
                }
            }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</mark>")
            {
                flush()
                _currentFormatting.highlightColor = nil
                _currentPosition += 7
                continue
            }

            // handles subscript tags
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<sub>")
            {
                flush()
                _currentFormatting.isSubscript = true
                _currentFormatting.isSuperscript = false
                _currentPosition += 5
                continue
            }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</sub>")
            {
                flush()
                _currentFormatting.isSubscript = false
                _currentPosition += 6
                continue
            }


            // handles superscript tags
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<sup>")
            {
                flush()
                _currentFormatting.isSuperscript = true
                _currentFormatting.isSubscript = false
                _currentPosition += 5
                continue
            }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</sup>")
            {
                flush()
                _currentFormatting.isSuperscript = false
                _currentPosition += 6
                continue
            }

            // handles span tags with colour or highlight
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<span")
            {
                if let _tagEnd = findTagEnd(startPosition: _currentPosition, in: _characters)
                {
                    let _tag = String(_characters[_currentPosition..._tagEnd])
                    flush()
                    if let _color = extractColorFromStyle(tag: _tag, styleAttribute: "style=\"color:")
                    {
                        _currentFormatting.textColor = _color
                    }
                    else
                    {
                        if let _highlightColor = extractColorFromStyle(tag: _tag, styleAttribute: "style=\"background-color:")
                        {
                            _currentFormatting.highlightColor = _highlightColor
                        }
                    }
                    _currentPosition = _tagEnd + 1
                    continue
                }
            }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</span>")
            {
                flush()
                _currentFormatting.textColor = nil
                _currentFormatting.highlightColor = nil
                _currentPosition += 7
                continue
            }
            _textBuffer.append(_characters[_currentPosition])
            _currentPosition += 1
        }
        // flush any trailing text
        flush()
        return applyDefaults(to: _result, fontSize: defaultFontSize, fontWeight: defaultFontWeight, textColor: defaultTextColor)
    }


    // processes strip markup
    static func stripMarkup(_ inputString: String) -> String
    {
        // starts with the raw text and restores escaped symbols
        var _cleaned = inputString
        _cleaned = _cleaned.replacingOccurrences(of: "&lt;", with: "<")
        _cleaned = _cleaned.replacingOccurrences(of: "&gt;", with: ">")

        // removes simple markers
        let _markers = ["**", "*", "~~"]
        for _marker in _markers
        {
            _cleaned = _cleaned.replacingOccurrences(of: _marker, with: "")
        }

        // removes closing and short tags
        let _tags = ["<u>", "</u>", "</mark>", "</sub>", "</sup>", "</span>"]
        for _tag in _tags
        {
            _cleaned = _cleaned.replacingOccurrences(of: _tag, with: "")
        }

        // removes opening tags with attributes
        _cleaned = removeOpeningTag(from: _cleaned, tagName: "mark")
        _cleaned = removeOpeningTag(from: _cleaned, tagName: "span")
        return _cleaned
    }

    // loads a json file and returns it as a dictionary
    private static func loadJSONDict(from fileURL: URL) -> [String: Any]?
    {
        // loads the raw data from disk
        let _data: Data
        do {
            _data = try Data(contentsOf: fileURL)
        }
        catch {
            return nil
        }
        // parses the json object
        do
        {
            let _jsonObject = try JSONSerialization.jsonObject(with: _data, options: [])
            if let _json = _jsonObject as? [String: Any]
            {
                return _json
            }
        }
        catch
        {
            return nil
        }
        return nil
    }

    // reads the cards array from the json dictionary
    private static func loadCardsArray(from json: [String: Any]) -> [[String: Any]]
    {
        if let _cards = json["cards"] as? [[String: Any]]
        {
            return _cards
        }
        return []
    }

    // loads flashcards without parsing markup
    static func loadFlashcardsFromJSON(fileURL: URL, parseMarkup: Bool = false) -> [Flashcard] //OBJECTIVE FS-4.4
    {
        // loads the json dictionary
        guard let _json = loadJSONDict(from: fileURL)
        else
        {
            return []
        }

        // reads the raw card list
        var _cardsAny: [Any] = []
        if let _storedCards = _json["cards"] as? [Any]
        {
            _cardsAny = _storedCards
        }

        // defines alternative keys for term and definition
        let _termKeys = ["term", "front", "question", "prompt"]
        let _defKeys = ["definition", "back", "answer", "response"]
        var _cards: [Flashcard] = []

        for _item in _cardsAny
        {
            guard let _dict = _item as? [String: Any]
            else
            {
                continue
            }

            // finds the term value
            var _termValue: String?
            for _key in _termKeys
            {
                if let _value = _dict[_key] as? String
                {
                    _termValue = _value
                    break
                }
            }

            // finds the definition value
            var _definitionValue: String?
            for _key in _defKeys
            {
                if let _value = _dict[_key] as? String
                {
                    _definitionValue = _value
                    break
                }
            }

            if let _termValue = _termValue, let _definitionValue = _definitionValue
            {
                let _termMedia = _dict["termMediaPath"] as? String
                let _definitionMedia = _dict["definitionMediaPath"] as? String
                let _card = Flashcard(term: _termValue, definition: _definitionValue, termMediaPath: _termMedia,
                    definitionMediaPath: _definitionMedia)
                _cards.append(_card)
            }
        }
        return _cards
    }


    // loads flashcards and parses stored markup into attributed strings
    static func loadFlashcardsWithMarkup(fileURL: URL) -> [(AttributedString, AttributedString)] //OBJECTIVE FC-5.3
    {
        // loads the json dictionary
        guard let _json = loadJSONDict(from: fileURL)
        else
        {
            return []
        }

        // reads the card array
        let _cards = loadCardsArray(from: _json)
        var _loaded: [(AttributedString, AttributedString)] = []

        for _card in _cards
        {
            // reads the raw term string
            var _rawTerm: String = ""
            if let _term = _card["term"] as? String
            {
                _rawTerm = _term
            }

            // reads the raw definition string
            var _rawDefinition: String = ""
            if let _definition = _card["definition"] as? String
            {
                _rawDefinition = _definition
            }

            // parses the markup into attributed strings
            let _termAttr = parseSavedMarkup(_rawTerm)
            let _defAttr = parseSavedMarkup(_rawDefinition)

            // discards empty cards after markup is removed
            let _termPlain = String(_termAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            let _defPlain = String(_defAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)

            if !_termPlain.isEmpty && !_defPlain.isEmpty
            {
                _loaded.append((_termAttr, _defAttr))
            }
        }
        return _loaded
    }

    // loads flashcards with markup and any stored media paths
    static func loadFlashcardsWithMarkupAndMedia(fileURL: URL) -> [(term: AttributedString, definition: AttributedString, termMediaPath: String?, definitionMediaPath: String?)]
    {
        // loads the json dictionary
        guard let _json = loadJSONDict(from: fileURL)
        else
        {
            return []
        }

        // reads the card array
        let _cards = loadCardsArray(from: _json)
        var _loaded: [(term: AttributedString, definition: AttributedString, termMediaPath: String?, definitionMediaPath: String?)] = []

        for _card in _cards
        {
            // reads the raw term string
            var _rawTerm: String = ""
            if let _term = _card["term"] as? String
            {
                _rawTerm = _term
            }

            // reads the raw definition string
            var _rawDefinition: String = ""
            if let _definition = _card["definition"] as? String
            {
                _rawDefinition = _definition
            }

            // parses the markup into attributed strings
            let _termAttr = parseSavedMarkup(_rawTerm)
            let _defAttr = parseSavedMarkup(_rawDefinition)

            // reads the optional media paths
            let _termMedia = _card["termMediaPath"] as? String
            let _definitionMedia = _card["definitionMediaPath"] as? String

            // discards empty cards after markup is removed
            let _termPlain = String(_termAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            let _defPlain = String(_defAttr.characters).trimmingCharacters(in: .whitespacesAndNewlines)

            if !_termPlain.isEmpty && !_defPlain.isEmpty
            {
                _loaded.append((_termAttr, _defAttr, _termMedia, _definitionMedia))
            }
        }
        return _loaded
    }

    // loads card drafts for the new set view
    static func loadCardDraftsFromJSON(fileURL: URL) -> [CardDraft]
    {
        guard let _json = loadJSONDict(from: fileURL)
        else
        {
            return []
        }

        let _cards = loadCardsArray(from: _json)
        var _loaded: [CardDraft] = []

        for _card in _cards
        {
            // reads the term string and parses markup
            var _termString: String = ""
            if let _value = _card["term"] as? String
            {
                _termString = _value
            }
            let _termAttr = parseSavedMarkup(_termString)

            // reads the definition string and parses markup
            var _definitionString: String = ""
            if let _value = _card["definition"] as? String
            {
                _definitionString = _value
            }
            let _definitionAttr = parseSavedMarkup(_definitionString)

            // reads the optional media paths
            let _termMedia = _card["termMediaPath"] as? String
            let _definitionMedia = _card["definitionMediaPath"] as? String

            // creates the draft object for the editor
            let _draft = CardDraft(term: _termAttr, definition: _definitionAttr, termMediaPath: _termMedia, definitionMediaPath: _definitionMedia)
            _loaded.append(_draft)
        }
        return _loaded
    }

    // gets the num of cards stored in a set file
    static func getCardCount(from fileURL: URL) -> Int
    {
        guard let _json = loadJSONDict(from: fileURL)
        else
        {
            return 0
        }

        if let _cards = _json["cards"] as? [Any]
        {
            return _cards.count
        }
        return 0
    }
}

// finds an app colour from a stored name
private func getColorFromName(_ colorName: String) -> Color?
{
    return AppColours.colorFromName(colorName)
}

// adds formatted text
private func addFormattedText(text: String, to result: inout AttributedString, using formatting: TextFormatting)
{
    if text.isEmpty
    {
        return
    }
    // create the attributed string for this chunk
    var _formattedText = AttributedString(text)
    let _textRange = _formattedText.startIndex..<_formattedText.endIndex
    var _presentationIntent: InlinePresentationIntent = []

    // build inline style flags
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

    // apply line styles
    if formatting.isUnderlined
    {
        _formattedText[_textRange].underlineStyle = .single
    }
    if formatting.isStrikethrough
    {
        _formattedText[_textRange].strikethroughStyle = .single
    }


    // apply colour styles
    if let _highlightColor = formatting.highlightColor
    {
        _formattedText[_textRange].backgroundColor = _highlightColor
    }
    if let _textColor = formatting.textColor
    {
        _formattedText[_textRange].foregroundColor = _textColor
    }


    // apply baseline adjustments
    if formatting.isSubscript
    {
        _formattedText[_textRange].baselineOffset = -3
    }
    else if formatting.isSuperscript
    {
        _formattedText[_textRange].baselineOffset = 3
    }
    result.append(_formattedText)
}


// checks whether is at string
private func isAtString(position: Int, in characters: [Character], lookingFor: String) -> Bool
{
    // ensures the range is valid
    let _lookingForCount = lookingFor.count
    if position + _lookingForCount > characters.count
    {
        return false
    }
    // compares the substring directly
    let _slice = String(characters[position..<(position + _lookingForCount)])
    return _slice == lookingFor
}

// finds tag end
private func findTagEnd(startPosition: Int, in characters: [Character]) -> Int?
{
    // walks until the tag end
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

// extracts colour from style
private func extractColorFromStyle(tag: String, styleAttribute: String) -> Color?
{
    // locate the style attribute
    guard let _styleRange = tag.range(of: styleAttribute)
    else
    {
        return nil
    }
    let _afterStyle = tag[_styleRange.upperBound...]
    guard let _endQuote = _afterStyle.firstIndex(of: "\"")
    else
    {
        return nil
    }
    let _colorName = String(_afterStyle[..<_endQuote]).trimmingCharacters(in: .whitespaces)
    return getColorFromName(_colorName)
}

// removes opening tag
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
            break
        }
    }
    return _result
}


// applies defaults
private func applyDefaults(to attributedString: AttributedString, fontSize: CGFloat, fontWeight: Font.Weight, textColor: Color) -> AttributedString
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
