import SwiftUI

struct NewCardsView: View {
    // MARK: - Draft State (UI only)
    @State private var query: String = ""
    @State private var drafts: [CardDraft] = [
        .init(term: "", definition: ""),
        .init(term: "", definition: ""),
        .init(term: "", definition: "")
    ]

    var body: some View {
        ZStack {
            AppColors.background
                .ignoresSafeArea()

            HStack(alignment: .top, spacing: 16) {
                // Formatting toolbar (UI only)
                formattingToolbar
                    .frame(width: 56)
                    .padding(.top, 12)

                // Main content
                VStack(alignment: .leading, spacing: 18) {
                    topBar
                        .padding(.top, 4)

                    headerRow

                    // Draft rows
                    VStack(spacing: 12) {
                        ForEach(drafts.indices, id: \.self) { index in
                            CardDraftRow(
                                term: $drafts[index].term,
                                definition: $drafts[index].definition
                            )
                        }
                    }
                    .padding(.top, 4)

                    Spacer(minLength: 8)
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
            .padding(.horizontal, 8)
        }
    }

    // MARK: - Components

    private var topBar: some View {
        HStack(spacing: 12) {
            // Back chevron (no action; UI only)
            Button(action: {}) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            SearchField(query: $query, placeholder: "Search flashcards, notes, and study materials")
                .frame(maxWidth: 480)

            Spacer()

            GlassPillButton(title: "Collaborate", systemImage: "person.2.fill") {}
        }
    }

    private var headerRow: some View {
        HStack(alignment: .top, spacing: 16) {
            // Deck info card (more compact height, attachment inside)
            VStack(alignment: .leading, spacing: 12) {
                Text("Flashcard Mastery")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)

                VStack(alignment: .leading, spacing: 6) {
                    infoRow(label: "Created on", value: "February 06, 2025")
                    infoRow(label: "Number of Flashcards", value: "23")
                    infoRow(label: "Difficulty Level", value: "Easy")
                }

                // Attachment area now lives inside this card
                DashedAttachmentBox()
                    .frame(height: 110)
                    .padding(.top, 6)
            }
            .padding(16)
            .frame(width: 520, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 20))
                    .shadow(color: Color.black.opacity(0.25), radius: 20, x: 0, y: 12)
            )

            // tiles at the top-right of the screen
            VStack(spacing: 16) {
                // game modes tile
                VStack(alignment: .leading, spacing: 8) {
                    Text("Game modes")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)

                    WrapHStack(spacing: 10, lineSpacing: 10) {
                        GlassPillButton(title: "Flashcard", systemImage: "square.on.square") {}
                        GlassPillButton(title: "Quiz", systemImage: "questionmark.circle") {}
                        GlassPillButton(title: "Blocks", systemImage: "cube") {}
                        GlassPillButton(title: "Memory Maze", systemImage: "brain.head.profile") {}
                        GlassPillButton(title: "Host", systemImage: "person.wave.2") {}
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.clear)
                        .glassEffect(.regular, in: .rect(cornerRadius: 20))
                        .shadow(color: Color.black.opacity(0.25), radius: 20, x: 0, y: 12)
                )

                // actions tile
                VStack(alignment: .leading, spacing: 8) {
                    Text("Actions")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)

                    WrapHStack(spacing: 10, lineSpacing: 10) {
                        GlassPillButton(title: "Save", systemImage: "square.and.arrow.down") {}
                        GlassPillButton(title: "Share", systemImage: "square.and.arrow.up") {}
                        GlassPillButton(title: "Print", systemImage: "printer") {}
                        GlassPillButton(title: "Export", systemImage: "arrow.up.doc") {}
                        GlassPillButton(title: "Combine", systemImage: "square.stack.3d.up") {}
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.clear)
                        .glassEffect(.regular, in: .rect(cornerRadius: 20))
                        .shadow(color: Color.black.opacity(0.25), radius: 20, x: 0, y: 12)
                )
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(label):")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.85))
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
        }
        .accessibilityElement(children: .combine)
    }

    private var formattingToolbar: some View {
        VStack(spacing: 12) {
            formatButton("bold")
            formatButton("italic")
            formatButton("underline")
            formatButton("strikethrough")
            Divider().overlay(Color.white.opacity(0.15))
            formatButton("paintbrush")
            formatButton("textformat.size")
            formatButton("textformat.subscript")
            formatButton("textformat.superscript")
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 18))
                .shadow(color: Color.black.opacity(0.25), radius: 20, x: 0, y: 12)
        )
    }

    private func formatButton(_ systemName: String) -> some View {
        Button(action: {}) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
                .frame(width: 36, height: 36)
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
        .accessibilityLabel(Text(systemName.replacingOccurrences(of: ".", with: " ")))
    }
}

// MARK: - Draft Models

private struct CardDraft: Identifiable, Hashable {
    let id = UUID()
    var term: String
    var definition: String
}

// MARK: - Subviews

private struct CardDraftRow: View {
    @Binding var term: String
    @Binding var definition: String

    @FocusState private var focused: Field?
    private enum Field { case term, def }

    var body: some View {
        HStack(spacing: 0) {
            // Term field
            VStack(alignment: .leading, spacing: 6) {
                Text("enter term here")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
                TextField("Term", text: $term)
                    .textFieldStyle(.plain)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .focused($focused, equals: .term)
            }
            .padding(16)

            // Small attachment drop zone
            DashedAttachmentBox()
                .frame(width: 92, height: 64)
                .padding(.horizontal, 12)

            Divider()
                .overlay(Color.white.opacity(0.12))
                .frame(height: 72)

            // Definition field
            VStack(alignment: .leading, spacing: 6) {
                Text("enter definition here")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
                TextField("Definition", text: $definition, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .focused($focused, equals: .def)
            }
            .padding(16)

            Spacer(minLength: 8)

            // Right side actions + attachment
            HStack(spacing: 10) {
                DashedAttachmentBox()
                    .frame(width: 96, height: 64)

                VStack(spacing: 10) {
                    Button(action: {}) {
                        Image(systemName: "trash")
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)

                    Button(action: {}) {
                        Image(systemName: "line.3.horizontal")
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.trailing, 12)
        }
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}

private struct DashedAttachmentBox: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
                .foregroundStyle(Color.white.opacity(0.32))
            Image(systemName: "paperclip")
                .foregroundStyle(Color.white.opacity(0.6))
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.04))
        )
    }
}

private struct SearchField: View {
    @Binding var query: String
    var placeholder: String

    var body: some View {
        HStack(spacing: 8) {
            TextField(placeholder, text: $query)
                .textFieldStyle(.plain)
                .foregroundStyle(.white)
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.white.opacity(0.85))
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.04))
                .background(.ultraThinMaterial.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
    }
}

private struct GlassPillButton: View {
    var title: String
    var systemImage: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                Text(title)
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Color.white)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .glassEffect(.regular.tint(Color.accentColor), in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

// Simple wrapping HStack for chips/buttons
private struct WrapHStack<Content: View>: View {
    let spacing: CGFloat
    let lineSpacing: CGFloat
    @ViewBuilder let content: Content

    init(spacing: CGFloat = 8, lineSpacing: CGFloat = 8, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
        self.content = content()
    }

    var body: some View {
        FlowLayout(spacing: spacing, lineSpacing: lineSpacing) {
            content
        }
    }
}

// A robust flow layout that wraps items to the next line and reports the correct height
private struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    init(spacing: CGFloat = 8, lineSpacing: CGFloat = 8) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                // wrap
                x = 0
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            x += size.width + (x > 0 ? spacing : 0)
            lineHeight = max(lineHeight, size.height)
        }

        y += lineHeight
        return CGSize(width: maxWidth.isFinite ? maxWidth : x, height: y)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                // wrap
                x = bounds.minX
                y += lineHeight + lineSpacing
                lineHeight = 0
            }

            let proposed = ProposedViewSize(width: size.width, height: size.height)
            subview.place(at: CGPoint(x: x, y: y), proposal: proposed)

            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

#Preview {
    NewCardsView()
}

