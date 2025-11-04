import Foundation

// notification for navigating to all sets
extension Notification.Name
{
    static let navigateToAllSetsRequested =
    Notification.Name("SearchNavigation.NavigateToAllSetsRequested")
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
            name: .navigateToAllSetsRequested,
            object: hit
        )
    }
}
