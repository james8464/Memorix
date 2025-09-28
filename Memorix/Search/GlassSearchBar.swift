// GlassSearchBar.swift
// Reusable, HIG-inspired search bar with a liquid-glass dropdown of results.

import SwiftUI
import Foundation

private struct SearchFieldFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        value = nextValue()
    }
}

private struct ContainerFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        value = nextValue()
    }
}

private struct BarSizeKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) { value = nextValue() }
}

public enum GlassSearchPresentation {
    case inline   // dropdown participates in layout (pushes content)
    case overlay  // dropdown is overlaid, does not affect layout
}

public struct SearchHit: Identifiable, Hashable {
    public let id: Int64
    public let type: String // "folder" or "set"
    public let name: String
    public let score: Double

    public init(id: Int64, type: String, name: String, score: Double) {
        self.id = id
        self.type = type
        self.name = name
        self.score = score
    }
}

public struct GlassSearchBar: View {
    public let username: String?
    public var placeholder: String
    public var presentation: GlassSearchPresentation = .overlay
    public var onSelect: (SearchHit) -> Void

    @State private var query: String = ""
    @State private var results: [SearchHit] = []
    @State private var isSearching: Bool = false
    @State private var errorMessage: String? = nil
    @State private var indexBuilt: Bool = false
    @State private var debounceWorkItem: DispatchWorkItem? = nil
    @FocusState private var focused: Bool
    @State private var fieldFrame: CGRect = .zero
    @State private var containerFrame: CGRect = .zero
    @State private var barSize: CGSize = .zero

    public init(username: String?, placeholder: String = "Search", presentation: GlassSearchPresentation = .overlay, onSelect: @escaping (SearchHit) -> Void) {
        self.username = username
        self.placeholder = placeholder
        self.presentation = presentation
        self.onSelect = onSelect
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            // Search field
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Color.white.opacity(0.85))
                TextField(placeholder, text: $query)
                    .textFieldStyle(.plain)
                    .foregroundStyle(.white)
                    .focused($focused)
                    .onChange(of: query) { newValue in
                        debounceSearch(with: newValue)
                    }
                if !query.isEmpty {
                    Button(action: { withAnimation(.easeInOut(duration: 0.15)) { query = ""; results = []; errorMessage = nil } }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Color.white.opacity(0.7))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 18))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(key: SearchFieldFrameKey.self, value: proxy.frame(in: .global))
                }
            )

            // Dropdown presentation
            switch presentation {
            case .inline:
                if shouldShowDropdown {
                    dropdown
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .padding(.top, 44) // below the field so it feels attached
                }
            case .overlay:
                EmptyView() // overlay is attached to the search field via .overlay above
            }
        }
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: ContainerFrameKey.self, value: proxy.frame(in: .global))
            }
        )
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: BarSizeKey.self, value: proxy.size)
            }
        )
        .onPreferenceChange(SearchFieldFrameKey.self) { frame in
            self.fieldFrame = frame
        }
        .onPreferenceChange(ContainerFrameKey.self) { frame in
            self.containerFrame = frame
        }
        .onPreferenceChange(BarSizeKey.self) { size in
            self.barSize = size
        }
        // Animate only open/close of dropdown, not result updates
        .animation(.easeInOut(duration: 0.18), value: shouldShowDropdown)
        .animation(nil, value: results)
        .overlay(alignment: .bottomLeading) {
            if presentation == .overlay && shouldShowDropdown {
                dropdown
                    .frame(width: min(max(fieldFrame.width, 360), 600))
                    .offset(y: 80) // small gap below the bar
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(2000)
            }
        }
        .ignoresSafeArea(.keyboard) // so the keyboard doesn't clip the overlay
        .zIndex(shouldShowDropdown ? 1000 : 0)
    }

    private var shouldShowDropdown: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @ViewBuilder
    private var dropdown: some View {
        VStack(spacing: 0) {
            if let errorMessage, !errorMessage.isEmpty {
                Text(errorMessage)
                    .foregroundStyle(Color.red.opacity(0.95))
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if results.isEmpty {
                Text("No results found")
                    .foregroundStyle(Color.white.opacity(0.9))
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(results) { hit in
                            Button(action: { select(hit) }) {
                                HStack(spacing: 10) {
                                    Image(systemName: hit.type == "folder" ? "folder" : "rectangle.stack")
                                        .foregroundStyle(.white)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(hit.name)
                                            .lineLimit(1)
                                            .truncationMode(.tail)
                                            .foregroundStyle(.white)
                                        Text(String(format: "score: %.2f", hit.score))
                                            .monospacedDigit()
                                            .font(.caption)
                                            .foregroundStyle(Color.white.opacity(0.7))
                                    }
                                    Spacer()
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                            }
                            .buttonStyle(.plain)
                            Divider().overlay(Color.white.opacity(0.08))
                        }
                    }
                }
                .frame(maxHeight: 260)
            }
        }
        .frame(minWidth: 360)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.25), radius: 12, x: 0, y: 8)
    }
}

// MARK: - Behavior
private extension GlassSearchBar {
    func debounceSearch(with raw: String) {
        debounceWorkItem?.cancel()
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            results = []
            errorMessage = nil
            isSearching = false
        } else {
            // Immediately clear stale results and show 'No results found' while searching
            results = []
            errorMessage = nil
            isSearching = true
        }
        let item = DispatchWorkItem { [raw] in
            performSearch(for: raw)
        }
        debounceWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30, execute: item)
    }

    func performSearch(for raw: String) {
        let q = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty {
            results = []
            errorMessage = nil
            isSearching = false
            return
        }
        guard let username else {
            errorMessage = "You must be signed in to search."
            results = []
            isSearching = false
            return
        }
        isSearching = true
        errorMessage = nil
        results = []
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let idx = try SearchIndex(username: username)
                if !indexBuilt {
                    try idx.build()
                    indexBuilt = true
                }
                let rawHits = try idx.search(query: q)
                let hits = rawHits.map { SearchHit(id: $0.0, type: $0.1, name: $0.2, score: $0.3) }
                #if DEBUG
                print("[GlassSearchBar] Search returned \(hits.count) results for query: \(q)")
                #endif
                DispatchQueue.main.async {
                    self.results = hits
                    self.isSearching = false
                }
            } catch {
                DispatchQueue.main.async {
                    self.errorMessage = error.localizedDescription
                    self.results = []
                    self.isSearching = false
                }
            }
        }
    }

    func select(_ hit: SearchHit) {
        onSelect(hit)
        // Clear and dismiss
        withAnimation(.easeInOut(duration: 0.15)) {
            query = ""
            results = []
            errorMessage = nil
            focused = false
        }
    }
}
