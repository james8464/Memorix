import SwiftUI
import Foundation

struct FlashcardReview: View {
    let set: FlashcardSet
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    @State private var cards: [(term: String, definition: String)] = []
    @State private var currentIndex: Int = 0
    @State private var showingFront: Bool = true
    @State private var isLoading: Bool = true

    private var hasCards: Bool { !cards.isEmpty }
    private var currentCard: (String, String)? {
        guard hasCards, cards.indices.contains(currentIndex) else { return nil }
        return cards[currentIndex]
    }

    var body: some View {
        ZStack {
            (AppColors.background as Color? ?? Color.black.opacity(0.95)).ignoresSafeArea()
            VStack(spacing: 18) {
                topBar
                Spacer(minLength: 0)
                cardArea
                controls
            }
            .padding(20)
        }
        .onAppear { loadCards() }
        .onChange(of: set.id) { _, _ in loadCards() }
    }

    // MARK: - Top Bar
    private var topBar: some View {
        HStack(spacing: 12) {
            Button(action: { if let onBack { onBack() } else { dismiss() } }) {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            Text(set.name)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)
            Spacer()
            if hasCards {
                Text("\(currentIndex + 1) / \(cards.count)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.vertical, 6)
                    .padding(.horizontal, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.clear)
                            .glassEffect(.regular, in: .rect(cornerRadius: 10))
                    )
            }
        }
    }

    // MARK: - Card Area
    private var cardArea: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 22))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.white.opacity(0.10), lineWidth: 1)
                )
            Group {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(.white)
                } else if let card = currentCard {
                    ZStack {
                        // Front side
                        Text(stripped(card.0))
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .opacity(showingFront ? 1 : 0)
                            .rotation3DEffect(
                                .degrees(showingFront ? 0 : 180),
                                axis: (x: 0, y: 1, z: 0)
                            )
                        // Back side
                        Text(stripped(card.1))
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .opacity(showingFront ? 0 : 1)
                            .rotation3DEffect(
                                .degrees(showingFront ? -180 : 0),
                                axis: (x: 0, y: 1, z: 0)
                            )
                    }
                    .padding(.vertical, 30)
                    .scaleEffect(showingFront ? 1.0 : 0.985)
                    .animation(.spring(response: 0.35, dampingFraction: 0.85), value: showingFront)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "rectangle.stack")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(Color.white.opacity(0.85))
                        Text("No cards in this set")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.9))
                    }
                }
            }
        }
        .frame(maxWidth: 720)
        .frame(height: 360)
        .contentShape(Rectangle())
        .onTapGesture { flip() }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Flashcard. Tap to flip.")
    }

    // MARK: - Controls
    private var controls: some View {
        HStack(spacing: 18) {
            Button(action: prevCard) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards || currentIndex == 0)
            .opacity(!hasCards || currentIndex == 0 ? 0.5 : 1.0)
            .keyboardShortcut(.leftArrow, modifiers: [])

            Button(action: flip) {
                Image(systemName: "arrow.2.circlepath")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards)
            .opacity(!hasCards ? 0.5 : 1.0)
            .keyboardShortcut(.space, modifiers: [])

            Button(action: nextCard) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(!hasCards || currentIndex >= cards.count - 1)
            .opacity(!hasCards || currentIndex >= cards.count - 1 ? 0.5 : 1.0)
            .keyboardShortcut(.rightArrow, modifiers: [])
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 14))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
        .padding(.top, 8)
    }

    // MARK: - Actions
    private func flip() {
        guard hasCards else { return }
        showingFront.toggle()
    }

    private func prevCard() {
        guard hasCards else { return }
        if currentIndex > 0 {
            currentIndex -= 1
            showingFront = true
        }
    }

    private func nextCard() {
        guard hasCards else { return }
        if currentIndex < cards.count - 1 {
            currentIndex += 1
            showingFront = true
        }
    }

    // MARK: - Data Loading
    private func loadCards() {
        isLoading = true
        cards = []
        currentIndex = 0
        showingFront = true
        guard let username = UserSession.currentUsername else {
            isLoading = false
            return
        }
        let root = DatabaseManager.userFolderURL(username: username)
        guard let setURL = AllDecksActions.findSetFileURL(named: set.name, under: root) else {
            isLoading = false
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            var loaded: [(String, String)] = []
            if let data = try? Data(contentsOf: setURL),
               let obj = try? JSONSerialization.jsonObject(with: data, options: []),
               let dict = obj as? [String: Any],
               let arr = dict["cards"] as? [[String: Any]] {
                for c in arr {
                    let t = (c["term"] as? String) ?? ""
                    let d = (c["definition"] as? String) ?? ""
                    if !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                       !d.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        loaded.append((t, d))
                    }
                }
            }
            DispatchQueue.main.async {
                self.cards = loaded
                self.isLoading = false
            }
        }
    }

    // MARK: - Markup stripping
    private func stripped(_ s: String) -> String {
        var out = s
        out = out.replacingOccurrences(of: "&lt;", with: "<")
        out = out.replacingOccurrences(of: "&gt;", with: ">")
        out = out.replacingOccurrences(of: "**", with: "")
        out = out.replacingOccurrences(of: "*", with: "")
        out = out.replacingOccurrences(of: "~~", with: "")
        let simpleTags = ["<u>", "</u>", "</mark>", "</sub>", "</sup>", "</span>"]
        for tag in simpleTags { out = out.replacingOccurrences(of: tag, with: "") }
        out = removeOpeningTag(out, tag: "mark")
        out = removeOpeningTag(out, tag: "span")
        return out
    }

    private func removeOpeningTag(_ s: String, tag: String) -> String {
        var result = s
        while let range = result.range(of: "<\(tag)") {
            if let end = result[range.lowerBound...].firstIndex(of: ">") {
                result.removeSubrange(range.lowerBound...end)
            } else {
                break
            }
        }
        return result
    }
}

#Preview {
    FlashcardReview(set: FlashcardSet(name: "Sample Set"))
}
