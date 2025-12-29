// humanised

import SwiftUI
import Foundation

public enum AppSearchBarDefaults
{
    public static let placeholder: String =
    "Search flashcards, notes, and study materials"
}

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

    public var body: some View
    {
        let _resolvedUsername = username ?? UserSession.currentUsername
        UnifiedSearchBar(
            username: _resolvedUsername,
            placeholder: placeholder,
            onSelect:
            {
                _hit in
                SearchNavigationCoordinator.shared.handleSelected(_hit)
                onSelect(_hit)
            }
        )
        .zIndex(1000)
    }
}
