import SwiftUI
import Foundation

// holds default values for the search bar
public enum AppSearchBarDefaults
{
    public static let placeholder: String = "Search flashcards, notes, and study materials"
}

// displays the search bar and handles selection
public struct AppSearchBar: View
{
    private let username: String?
    private let placeholder: String
    private let onSelect: (SearchHit) -> Void

    public init(
        username: String? = nil,
        placeholder: String = AppSearchBarDefaults.placeholder,
        onSelect: @escaping (SearchHit) -> Void
    )
    {
        self.username = username
        self.placeholder = placeholder
        self.onSelect = onSelect
    }

    // renders the search bar UI
    public var body: some View
    {
        let resolvedUsername = username ?? UserSession.currentUsername
        UnifiedSearchBar(
            username: resolvedUsername,
            placeholder: placeholder,
            onSelect: { hit in
                SearchNavigationCoordinator.shared.handleSelected(hit)
                onSelect(hit)
            }
        )
        .zIndex(1000)
    }
}
