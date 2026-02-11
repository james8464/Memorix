import SwiftUI

struct FormattingToolbar: View //OBJECTIVE FC-1.1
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
            formatButton("bold") { boldActionTick += 1 }
            formatButton("italic") { italicActionTick += 1 }
            formatButton("underline") { underlineActionTick += 1 }
            formatButton("strikethrough") { strikeActionTick += 1 }
            Divider().overlay(AppColours.dividerColor)
            formatButton("paintbrush") { showHighlightMenu.toggle() }
                .popover(isPresented: $showHighlightMenu) { highlightMenu }
            formatButton("paintpalette") { showTextColorMenu.toggle() }
                .popover(isPresented: $showTextColorMenu) { textColorMenu }
            formatButton("textformat.subscript") { subscriptActionTick += 1 }
            formatButton("textformat.superscript") { superscriptActionTick += 1 }
        }
        .padding(10)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(.ultraThinMaterial)
                .shadow(color: AppColours.textShadowColor, radius: 16, x: 0, y: 8)
        )
        .clipShape(ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true))
    }

    private let highlightOptions: [(Color, String)] = [(.yellow, "yellow"), (.green, "green"), (.pink, "pink"), (.blue, "blue")]
    private let textColorOptions: [(Color, String)] = [(.red, "red"), (.green, "green"), (.blue, "blue"), (.orange, "orange")]

    private func colorSwatch(_ color: Color) -> some View
    {
        Circle()
            .fill(color)
            .frame(width: 24, height: 24)
            .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
            .shadow(color: .black.opacity(0.25), radius: 4, x: 0, y: 2)
    }

    private var highlightMenu: some View
    {
        VStack(alignment: .leading, spacing: 8)
        {
            Text("Highlight").font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 10)
            {
                ForEach(highlightOptions, id: \.1)
                { option in
                    Button
                    {
                        selectedHighlightColor = option.0
                        showHighlightMenu = false
                        DispatchQueue.main.async { highlightActionTick += 1 }
                    }
                    label:
                    {
                        colorSwatch(option.0)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Highlight \(option.1)"))
                }
            }
        }
        .padding(12)
    }

    private var textColorMenu: some View
    {
        VStack(alignment: .leading, spacing: 8)
        {
            Text("Text colour").font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 10)
            {
                ForEach(textColorOptions, id: \.1)
                { option in
                    Button
                    {
                        selectedTextColor = option.0
                        showTextColorMenu = false
                        DispatchQueue.main.async { textColorActionTick += 1 }
                    }
                    label:
                    {
                        colorSwatch(option.0)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Text colour \(option.1)"))
                }
            }
        }
        .padding(12)
    }

    private func formatButton(_ systemName: String, action: @escaping () -> Void) -> some View
    {
        Button(action: action)
        {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppColours.textOpacity90)
                .frame(width: 36, height: 36)
                .contentShape(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true))
        }
        .buttonStyle(.plain)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .fill(AppColours.cardBackground)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                .stroke(AppColours.borderColor, lineWidth: 1)
        )
        .accessibilityLabel(Text(systemName.replacingOccurrences(of: ".", with: " ")))
    }
}

extension FormattingToolbar
{
    private static func toggleInlineIntent(_ flag: InlinePresentationIntent, attrs: inout AttributeContainer)
    {
        var _intent = attrs.inlinePresentationIntent ?? []
        if _intent.contains(flag) { _intent.remove(flag) } else { _intent.insert(flag) }
        attrs.inlinePresentationIntent = _intent
    }

    private static func toggleLineStyle(_ current: Text.LineStyle?, attrsSetter: (Text.LineStyle?) -> Void)
    {
        attrsSetter(current == nil ? Text.LineStyle.single : nil)
    }

    static func toggleBold(text: inout AttributedString, selection: inout AttributedTextSelection)
    {
        text.transformAttributes(in: &selection) { attrs in toggleInlineIntent(.stronglyEmphasized, attrs: &attrs) }
    }

    static func toggleItalic(text: inout AttributedString, selection: inout AttributedTextSelection)
    {
        text.transformAttributes(in: &selection) { attrs in toggleInlineIntent(.emphasized, attrs: &attrs) }
    }

    static func toggleUnderline(text: inout AttributedString, selection: inout AttributedTextSelection)
    {
        text.transformAttributes(in: &selection) { attrs in toggleLineStyle(attrs.underlineStyle) { attrs.underlineStyle = $0 } }
    }

    static func toggleStrikethrough(text: inout AttributedString, selection: inout AttributedTextSelection)
    {
        text.transformAttributes(in: &selection) { attrs in toggleLineStyle(attrs.strikethroughStyle) { attrs.strikethroughStyle = $0 } }
    }

    static func applyHighlight(text: inout AttributedString, selection: inout AttributedTextSelection, color: Color)
    {
        text.transformAttributes(in: &selection) { $0.backgroundColor = color }
    }

    static func applyTextColor(text: inout AttributedString, selection: inout AttributedTextSelection, color: Color)
    {
        text.transformAttributes(in: &selection) { $0.foregroundColor = color }
    }

    static func toggleSubscript(text: inout AttributedString, selection: inout AttributedTextSelection)
    {
        text.transformAttributes(in: &selection)
        { attrs in
            if let _offset = attrs.baselineOffset, _offset < 0 { attrs.baselineOffset = nil }
            else { attrs.baselineOffset = -3 }
        }
    }

    static func toggleSuperscript(text: inout AttributedString, selection: inout AttributedTextSelection)
    {
        text.transformAttributes(in: &selection)
        { attrs in
            if let _offset = attrs.baselineOffset, _offset > 0 { attrs.baselineOffset = nil }
            else { attrs.baselineOffset = 3 }
        }
    }
}
