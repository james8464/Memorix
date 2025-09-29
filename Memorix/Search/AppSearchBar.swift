import SwiftUI
import Foundation

public enum AppSearchBarDefaults {
    public static let placeholder: String = "Search flashcards, notes, and study materials"
}

public struct AppSearchBar: View {
    private let username: String?
    private let placeholder: String
    private let onSelect: (SearchHit) -> Void

    public init(
        username: String? = nil,
        placeholder: String = AppSearchBarDefaults.placeholder,
        onSelect: @escaping (SearchHit) -> Void
    ) {
        self.username = username
        self.placeholder = placeholder
        self.onSelect = onSelect
    }

    public var body: some View {
        let resolvedUsername = username ?? UserSession.currentUsername
        return UnifiedSearchBar(
            username: resolvedUsername,
            placeholder: placeholder,
            onSelect: { hit in
                SearchNavigationCoordinator.shared.handleSelected(hit)
                onSelect(hit)
            }
        )
        .zIndex(1000) //ensures that the search results menu is ontop of all the other elements in the page
    }
}
