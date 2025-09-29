import Foundation

extension Notification.Name {
    static let navigateToAllDecksRequested = Notification.Name("SearchNavigation.NavigateToAllDecksRequested")
}

final class SearchNavigationCoordinator {
    static let shared = SearchNavigationCoordinator()

    // Holds a pending hit to be consumed by AllDecksView when it appears.
    var pendingHit: SearchHit? = nil

    private init() {}

    func handleSelected(_ hit: SearchHit) {
        // Store the pending hit and notify listeners to switch to AllDecks.
        pendingHit = hit
        NotificationCenter.default.post(name: .navigateToAllDecksRequested, object: hit)
    }
}
