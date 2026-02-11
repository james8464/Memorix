import SwiftUI

extension NewSetViewModel //OBJECTIVE FC-1.1
{
    // applies default editor formatting
    func applyEditorDefaults(_ a: AttributedString) -> AttributedString
    {
        var _out = a
        // fills in missing styles
        for _run in _out.runs
        {
            let _range = _run.range
            if _run.attributes.font == nil
            {
                _out[_range].font = .system(size: 18)
            }
            if _run.attributes.foregroundColor == nil
            {
                _out[_range].foregroundColor = .white
            }
        }
        return _out
    }

    // normalises all drafts
    func applyDefaultsToAllDrafts()
    {
        var _newDrafts: [CardDraft] = []
        _newDrafts.reserveCapacity(drafts.count)

        // rebuilds drafts with defaults
        for _draft in drafts
        {
            let _term = applyEditorDefaults(_draft.term)
            let _definition = applyEditorDefaults(_draft.definition)
            let _updated = CardDraft(term: _term, definition: _definition, termMediaPath: _draft.termMediaPath, definitionMediaPath: _draft.definitionMediaPath, stagedTermSourceURL: _draft.stagedTermSourceURL, stagedDefSourceURL: _draft.stagedDefSourceURL)
            _newDrafts.append(_updated)
        }

        drafts = _newDrafts
    }

    // converts text into markup
    func attributedStringToMarkdown(_ a: AttributedString) -> String
    {
        // tracks open tags
        var _result = ""
        var _openBold = false
        var _openItalic = false
        var _openUnderline = false
        var _openStrike = false
        var _openHighlight = false
        var _openHighlightName: String? = nil
        var _openTextColorName: String? = nil
        var _openSub = false
        var _openSup = false

        // walks every run
        for _run in a.runs
        {
            let _isBold = isBoldAttributes(_run)
            let _isItalic = isItalicAttributes(_run)
            let _isUnderline = isUnderlineAttributes(_run)
            let _isStrike = isStrikethroughAttributes(_run)
            let _isHighlight = isHighlightAttributes(_run)
            let _highlightName = backgroundColorName(_run)
            let _currentColorName = textColorName(_run)
            let _isSub = isSubscriptAttributes(_run)
            let _isSup = isSuperscriptAttributes(_run)

            if _openItalic && !_isItalic
            {
                _result += "*"
                _openItalic = false
            }
            if _openBold && !_isBold
            {
                _result += "**"
                _openBold = false
            }
            if _openSup && !_isSup
            {
                _result += "</sup>"
                _openSup = false
            }
            if _openSub && !_isSub
            {
                _result += "</sub>"
                _openSub = false
            }
            if _openUnderline && !_isUnderline
            {
                _result += "</u>"
                _openUnderline = false
            }
            if _openStrike && !_isStrike
            {
                _result += "~~"
                _openStrike = false
            }
            if _openHighlight && (!_isHighlight || _openHighlightName != _highlightName)
            {
                _result += "</mark>"
                _openHighlight = false
                _openHighlightName = nil
            }
            if let _openName = _openTextColorName, _openName != _currentColorName || _currentColorName == nil
            {
                _result += "</span>"
                _openTextColorName = nil
            }
            if _openTextColorName == nil, let _name = _currentColorName
            {
                _result += "<span style=\"color: \(_name)\">"
                _openTextColorName = _name
            }
            if _isHighlight && (!_openHighlight || _openHighlightName != _highlightName)
            {
                let _color: String
                if let _resolvedHighlightName = _highlightName
                {
                    _color = _resolvedHighlightName
                }
                else
                {
                    _color = "yellow"
                }
                _result += "<mark style=\"background-color: \(_color)\">"
                _openHighlight = true
                _openHighlightName = _color
            }
            if !_openUnderline && _isUnderline
            {
                _result += "<u>"
                _openUnderline = true
            }
            if !_openSub && _isSub
            {
                _result += "<sub>"
                _openSub = true
            }
            if !_openSup && _isSup
            {
                _result += "<sup>"
                _openSup = true
            }
            if !_openBold && _isBold
            {
                _result += "**"
                _openBold = true
            }
            if !_openItalic && _isItalic
            {
                _result += "*"
                _openItalic = true
            }
            if !_openStrike && _isStrike
            {
                _result += "~~"
                _openStrike = true
            }

            // escapes text for markup
            var _chunk = String(a[_run.range].characters)
            _chunk = _chunk.replacingOccurrences(of: "*", with: "\\*")
            _chunk = _chunk.replacingOccurrences(of: "<", with: "&lt;")
            _chunk = _chunk.replacingOccurrences(of: ">", with: "&gt;")
            _chunk = _chunk.replacingOccurrences(of: "~", with: "\\~")
            _result += _chunk
        }

        // closes any remaining tags
        if _openItalic
        {
            _result += "*"
        }
        if _openBold
        {
            _result += "**"
        }
        if _openStrike
        {
            _result += "~~"
        }
        if _openSup
        {
            _result += "</sup>"
        }
        if _openSub
        {
            _result += "</sub>"
        }
        if _openUnderline
        {
            _result += "</u>"
        }
        if _openHighlight
        {
            _result += "</mark>"
        }
        if _openTextColorName != nil
        {
            _result += "</span>"
        }
        return _result
    }

    // detects bold text
    private func isBoldAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        if let _font = run.attributes.font
        {
            let _resolved = _font.resolve(in: EnvironmentValues().fontResolutionContext)
            if _resolved.isBold
            {
                return true
            }
        }
        if let _intent = run.attributes.inlinePresentationIntent, _intent.contains(.stronglyEmphasized)
        {
            return true
        }
        return false
    }

    // detects italic text
    private func isItalicAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        if let _font = run.attributes.font
        {
            let _resolved = _font.resolve(in: EnvironmentValues().fontResolutionContext)
            if _resolved.isItalic
            {
                return true
            }
        }
        if let _intent = run.attributes.inlinePresentationIntent, _intent.contains(.emphasized)
        {
            return true
        }
        return false
    }

    // detects underline
    private func isUnderlineAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        return run.attributes.underlineStyle != nil
    }

    // detects strikethrough
    private func isStrikethroughAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        return run.attributes.strikethroughStyle != nil
    }

    // detects highlighting
    private func isHighlightAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        return run.attributes.backgroundColor != nil
    }

    // detects subscript
    private func isSubscriptAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        if let _offset = run.attributes.baselineOffset
        {
            return _offset < 0
        }
        return false
    }

    // detects superscript
    private func isSuperscriptAttributes(_ run: AttributedString.Runs.Run) -> Bool
    {
        if let _offset = run.attributes.baselineOffset
        {
            return _offset > 0
        }
        return false
    }

    // maps text colours
    private func textColorName(_ run: AttributedString.Runs.Run) -> String?
    {
        if let _color = run.attributes.foregroundColor
        {
            return cssColorName(for: _color)
        }
        return nil
    }

    // maps background colours
    private func backgroundColorName(_ run: AttributedString.Runs.Run) -> String?
    {
        if let _color = run.attributes.backgroundColor
        {
            return cssColorName(for: _color)
        }
        return nil
    }

    // maps supported colours to names
    private func cssColorName(for color: Color) -> String?
    {
        switch color
        {
        case .yellow:
            return "yellow"
        case .green:
            return "green"
        case .pink:
            return "pink"
        case .blue:
            return "blue"
        case .red:
            return "red"
        case .orange:
            return "orange"
        default:
            return nil
        }
    }

    // shows a simple alert
}
