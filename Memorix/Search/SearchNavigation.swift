import Foundation

// notification for navigating to all decks
extension Notification.Name
{
    static let navigateToAllDecksRequested =
    Notification.Name("SearchNavigation.NavigateToAllDecksRequested")
}

// coordinates navigation for search hits
final class SearchNavigationCoordinator
{
    static let shared = SearchNavigationCoordinator()
    var pendingHit: SearchHit?

    private init() {}

    // Called when a search hit is selected
    func handleSelected(_ hit: SearchHit)
    {
        pendingHit = hit
        NotificationCenter.default.post(
            name: .navigateToAllDecksRequested,
            object: hit
        )
    }
}
