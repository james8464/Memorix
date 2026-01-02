// humanised

import SwiftUI

struct FormattingToolbar: View
{
    @Binding var boldActionTick: Int
    @Binding var italicActionTick: Int
    @Binding var underlineActionTick: Int
    @Binding var strikeActionTick: Int
    @Binding var highlightActionTick: Int
    @Binding var selectedHighlightColor: Color
    @Binding var textColorActionTick: Int
    @Binding var selectedTextColor: Color
    @Binding var subscriptActionTick: Int
    @Binding var superscriptActionTick: Int

    @State private var showHighlightMenu: Bool = false
    @State private var showTextColorMenu: Bool = false

    var body: some View
    {
        VStack(spacing: 12)
        {
            formatButton("bold")
            {
                boldActionTick += 1
            }
            formatButton("italic")
            {
                italicActionTick += 1
            }
            formatButton("underline")
            {
                underlineActionTick += 1
            }
            formatButton("strikethrough")
            {
                strikeActionTick += 1
            }
            Divider().overlay(AppColors.dividerColor)
            formatButton("paintbrush")
            {
                showHighlightMenu.toggle()
            }
            .popover(isPresented: $showHighlightMenu)
            {
                highlightMenu
            }
            formatButton("paintpalette")
            {
                showTextColorMenu.toggle()
            }
            .popover(isPresented: $showTextColorMenu)
            {
                textColorMenu
            }
            formatButton("textformat.subscript")
            {
                subscriptActionTick += 1
            }
            formatButton("textformat.superscript")
            {
                superscriptActionTick += 1
            }
        }
        .padding(10)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                .shadow(color: AppColors.textShadowColor, radius: 16, x: 0, y: 8)
        )
        .clipShape(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true))
    }

    private var highlightMenu: some View
    {
        VStack(alignment: .leading, spacing: 8)
        {
            Text("Highlight")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 10)
            {
                let _options: [(Color, String)] =
                    [
                        (.yellow, "yellow"),
                        (.green, "green"),
                        (.pink, "pink"),
                        (.blue, "blue")
                    ]
                ForEach(_options.indices, id: \.self)
                { _i in
                    let _color = _options[_i].0
                    let _name = _options[_i].1
                    Button
                    {
                        selectedHighlightColor = _color
                        showHighlightMenu = false
                        DispatchQueue.main.async
                        {
                            highlightActionTick += 1
                        }
                    }
                    label:
                    {
                        Circle()
                            .fill(_color)
                            .frame(width: 24, height: 24)
                            .overlay(
                                Circle().stroke(Color.white.opacity(0.2), lineWidth: 1)
                            )
                            .shadow(color: .black.opacity(0.25), radius: 4, x: 0, y: 2)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Highlight \(_name)"))
                }
            }
        }
        .padding(12)
    }

    // menu for selecting text colour
    private var textColorMenu: some View
    {
        VStack(alignment: .leading, spacing: 8)
        {
            Text("Text color")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 10)
            {
                let _options: [(Color, String)] = [(.red, "red"), (.green, "green"), (.blue, "blue"), (.orange, "orange")]
                ForEach(_options.indices, id: \.self)
                { _i in
                    let _color = _options[_i].0
                    let _name = _options[_i].1
                    Button
                    {
                        selectedTextColor = _color
                        showTextColorMenu = false
                        DispatchQueue.main.async { textColorActionTick += 1 }
                    }
                    label:
                    {
                        Circle()
                            .fill(_color)
                            .frame(width: 24, height: 24)
                            .overlay(
                                Circle().stroke(Color.white.opacity(0.2), lineWidth: 1)
                            )
                            .shadow(color: .black.opacity(0.25), radius: 4, x: 0, y: 2)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Text color \(_name)"))
                }
            }
        }
        .padding(12)
    }

    // builds a small button used for formatting actions
    private func formatButton(_ systemName: String, action: @escaping () -> Void) -> some View
    {
        Button(action: action)
        {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppColors.textOpacity90)
                .frame(width: 36, height: 36)
                .contentShape(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true))
        }
        .buttonStyle(.plain)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .fill(AppColors.cardBackground)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
        .accessibilityLabel(Text(systemName.replacingOccurrences(of: ".", with: " ")))
    }
}

extension FormattingToolbar
{
    // toggles bold formatting
    static func toggleBold(text: inout AttributedString, selection: inout AttributedTextSelection)
    {
        text.transformAttributes(in: &selection)
        { attrs in
            var intent = attrs.inlinePresentationIntent ?? []
            if intent.contains(.stronglyEmphasized)
            {
                intent.remove(.stronglyEmphasized)
            }
            else
            {
                intent.insert(.stronglyEmphasized)
            }
            attrs.inlinePresentationIntent = intent
        }
    }

    // toggles italic formatting
    static func toggleItalic(text: inout AttributedString, selection: inout AttributedTextSelection)
    {
        text.transformAttributes(in: &selection)
        { attrs in
            var intent = attrs.inlinePresentationIntent ?? []
            if intent.contains(.emphasized)
            {
                intent.remove(.emphasized)
            }
            else
            {
                intent.insert(.emphasized)
            }
            attrs.inlinePresentationIntent = intent
        }
    }

    // toggles underline formatting
    static func toggleUnderline(text: inout AttributedString, selection: inout AttributedTextSelection)
    {
        text.transformAttributes(in: &selection)
        { attrs in
            if attrs.underlineStyle == nil
            {
                attrs.underlineStyle = Text.LineStyle.single
            }
            else
            {
                attrs.underlineStyle = nil
            }
        }
    }

    // toggles strikethrough formatting
    static func toggleStrikethrough(text: inout AttributedString, selection: inout AttributedTextSelection)
    {
        text.transformAttributes(in: &selection)
        { attrs in
            if attrs.strikethroughStyle == nil
            {
                attrs.strikethroughStyle = Text.LineStyle.single
            }
            else
            {
                attrs.strikethroughStyle = nil
            }
        }
    }

    // applies highlight colour to selected text
    static func applyHighlight(text: inout AttributedString, selection: inout AttributedTextSelection, color: Color)
    {
        text.transformAttributes(in: &selection)
        { attrs in
            attrs.backgroundColor = color
        }
    }

    // applies text colour to selected text
    static func applyTextColor(text: inout AttributedString, selection: inout AttributedTextSelection, color: Color)
    {
        text.transformAttributes(in: &selection)
        { attrs in
            attrs.foregroundColor = color
        }
    }

    // toggles subscript formatting
    static func toggleSubscript(text: inout AttributedString, selection: inout AttributedTextSelection)
    {
        text.transformAttributes(in: &selection)
        { attrs in
            if let offset = attrs.baselineOffset, offset < 0
            {
                attrs.baselineOffset = nil
            }
            else
            {
                attrs.baselineOffset = -3
            }
        }
    }

    // toggles superscript formatting
    static func toggleSuperscript(text: inout AttributedString, selection: inout AttributedTextSelection)
    {
        text.transformAttributes(in: &selection)
        { attrs in
            if let offset = attrs.baselineOffset, offset > 0
            {
                attrs.baselineOffset = nil
            }
            else
            {
                attrs.baselineOffset = 3
            }
        }
    }
}

