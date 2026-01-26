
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
        func flush() { addFormattedText(text: _textBuffer, to: &_result, using: _currentFormatting); _textBuffer = "" }
        func toggle(_ keyPath: WritableKeyPath<TextFormatting, Bool>, _ step: Int) { flush(); _currentFormatting[keyPath: keyPath].toggle(); _currentPosition += step }
        while _currentPosition < _characters.count
        {
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "\\*") { _textBuffer.append("*"); _currentPosition += 2; continue }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "\\~") { _textBuffer.append("~"); _currentPosition += 2; continue }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "&lt;") { _textBuffer.append("<"); _currentPosition += 4; continue }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "&gt;") { _textBuffer.append(">"); _currentPosition += 4; continue }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "**") { toggle(\.isBold, 2); continue }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "~~") { toggle(\.isStrikethrough, 2); continue }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "*") { toggle(\.isItalic, 1); continue }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<u>") { flush(); _currentFormatting.isUnderlined = true; _currentPosition += 3; continue }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</u>") { flush(); _currentFormatting.isUnderlined = false; _currentPosition += 4; continue }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<mark") {
                if let _tagEnd = findTagEnd(startPosition: _currentPosition, in: _characters) {
                    let _tag = String(_characters[_currentPosition..._tagEnd])
                    flush()
                    _currentFormatting.highlightColor = extractColorFromStyle(tag: _tag, styleAttribute: "style=\"background-color:") ?? .yellow
                    _currentPosition = _tagEnd + 1
                    continue
                }
            }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</mark>") { flush(); _currentFormatting.highlightColor = nil; _currentPosition += 7; continue }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<sub>") { flush(); _currentFormatting.isSubscript = true; _currentFormatting.isSuperscript = false; _currentPosition += 5; continue }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</sub>") { flush(); _currentFormatting.isSubscript = false; _currentPosition += 6; continue }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<sup>") { flush(); _currentFormatting.isSuperscript = true; _currentFormatting.isSubscript = false; _currentPosition += 5; continue }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</sup>") { flush(); _currentFormatting.isSuperscript = false; _currentPosition += 6; continue }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "<span") {
                if let _tagEnd = findTagEnd(startPosition: _currentPosition, in: _characters) {
                    let _tag = String(_characters[_currentPosition..._tagEnd])
                    flush()
                    if let _color = extractColorFromStyle(tag: _tag, styleAttribute: "style=\"color:") { _currentFormatting.textColor = _color }
                    else if let _highlightColor = extractColorFromStyle(tag: _tag, styleAttribute: "style=\"background-color:") { _currentFormatting.highlightColor = _highlightColor }
                    _currentPosition = _tagEnd + 1
                    continue
                }
            }
            if isAtString(position: _currentPosition, in: _characters, lookingFor: "</span>") { flush(); _currentFormatting.textColor = nil; _currentFormatting.highlightColor = nil; _currentPosition += 7; continue }
            _textBuffer.append(_characters[_currentPosition])
            _currentPosition += 1
        }
        flush()
        return applyDefaults(
            to: _result,
            fontSize: defaultFontSize,
            fontWeight: defaultFontWeight,
            textColor: defaultTextColor
        )
    }
    
    static func stripMarkup(_ inputString: String) -> String
    {
        var s = inputString
        s = s.replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">")
        for marker in ["**", "*", "~~"] { s = s.replacingOccurrences(of: marker, with: "") }
        for tag in ["<u>", "</u>", "</mark>", "</sub>", "</sup>", "</span>"] { s = s.replacingOccurrences(of: tag, with: "") }
        s = removeOpeningTag(from: s, tagName: "mark")
        s = removeOpeningTag(from: s, tagName: "span")
        return s
    }
}

private func getColorFromName(_ colorName: String) -> Color?
{
    AppColors.colorFromName(colorName)
}

private func addFormattedText(
    text: String,
    to result: inout AttributedString,
    using formatting: TextFormatting
) {
    guard !text.isEmpty else { return }
    var _formattedText = AttributedString(text)
    let _textRange = _formattedText.startIndex..<_formattedText.endIndex
    var _presentationIntent: InlinePresentationIntent = []
    if formatting.isBold { _presentationIntent.insert(.stronglyEmphasized) }
    if formatting.isItalic { _presentationIntent.insert(.emphasized) }
    if !_presentationIntent.isEmpty { _formattedText[_textRange].inlinePresentationIntent = _presentationIntent }
    if formatting.isUnderlined { _formattedText[_textRange].underlineStyle = .single }
    if formatting.isStrikethrough { _formattedText[_textRange].strikethroughStyle = .single }
    if let _highlightColor = formatting.highlightColor { _formattedText[_textRange].backgroundColor = _highlightColor }
    if let _textColor = formatting.textColor { _formattedText[_textRange].foregroundColor = _textColor }
    if formatting.isSubscript { _formattedText[_textRange].baselineOffset = -3 }
    else if formatting.isSuperscript { _formattedText[_textRange].baselineOffset = 3 }
    result.append(_formattedText)
}

private func isAtString(
    position: Int,
    in characters: [Character],
    lookingFor: String
) -> Bool {
    let _lookingForCount = lookingFor.count
    guard position + _lookingForCount <= characters.count else { return false }
    return String(characters[position..<(position + _lookingForCount)]) == lookingFor
}

private func findTagEnd(
    startPosition: Int,
    in characters: [Character]
) -> Int? {
    var _position = startPosition
    while _position < characters.count {
        if characters[_position] == ">" { return _position }
        _position += 1
    }
    return nil
}

private func extractColorFromStyle(
    tag: String,
    styleAttribute: String
) -> Color? {
    guard let _styleRange = tag.range(of: styleAttribute) else { return nil }
    let _afterStyle = tag[_styleRange.upperBound...]
    guard let _endQuote = _afterStyle.firstIndex(of: "\"") else { return nil }
    let _colorName = String(_afterStyle[..<_endQuote]).trimmingCharacters(in: .whitespaces)
    return getColorFromName(_colorName)
}

private func removeOpeningTag(from text: String, tagName: String) -> String
{
    var _result = text
    let _openingTag = "<\(tagName)"
    while let _tagStart = _result.range(of: _openingTag) {
        if let _tagEnd = _result[_tagStart.lowerBound...].firstIndex(of: ">") {
            _result.removeSubrange(_tagStart.lowerBound..._tagEnd)
        } else { break }
    }
    return _result
}

private func applyDefaults(
    to attributedString: AttributedString,
    fontSize: CGFloat,
    fontWeight: Font.Weight,
    textColor: Color
) -> AttributedString
{
    var _result = attributedString
    for _run in _result.runs {
        let _range = _run.range
        if _run.attributes.font == nil { _result[_range].font = .system(size: fontSize, weight: fontWeight) }
        if _run.attributes.foregroundColor == nil { _result[_range].foregroundColor = textColor }
    }
    return _result
}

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
            guard let dict = item as? [String: Any] else { continue }
            if let term = termKeys.compactMap({ dict[$0] as? String }).first,
               let def = defKeys.compactMap({ dict[$0] as? String }).first {
                let termMedia = dict["termMediaPath"] as? String
                let defMedia = dict["definitionMediaPath"] as? String
                cards.append(Flashcard(term: term, definition: def, termMediaPath: termMedia, definitionMediaPath: defMedia))
            }
        }
        return cards
    }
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
            if !termPlain.isEmpty, !defPlain.isEmpty { loaded.append((termAttr, defAttr)) }
        }
        return loaded
    }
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
            if !termPlain.isEmpty, !defPlain.isEmpty { loaded.append((termAttr, defAttr, termMedia, defMedia)) }
        }
        return loaded
    }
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
    static func getCardCount(from fileURL: URL) -> Int
    {
        guard let json = loadJSONDict(from: fileURL) else { return 0 }
        return ((json["cards"] as? [Any]) ?? []).count
    }
}
