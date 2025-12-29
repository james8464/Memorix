// humanised

import Foundation

extension Notification.Name
{
    static let navigateToAllSetsRequested =
    Notification.Name("SearchNavigation.NavigateToAllSetsRequested")
    
    static let navigateToAchievementsRequested =
    Notification.Name("SearchNavigation.NavigateToAchievementsRequested")
    
    static let navigateToSettingsRequested =
    Notification.Name("SearchNavigation.NavigateToSettingsRequested")
    
    static let navigateToHomeRequested =
    Notification.Name("SearchNavigation.NavigateToHomeRequested")
    
    static let navigateToStatsRequested =
    Notification.Name("SearchNavigation.NavigateToStatsRequested")
    
    static let saveSetRequested =
    Notification.Name("SearchNavigation.SaveSetRequested")
    
    static let importSetRequested =
    Notification.Name("SearchNavigation.ImportSetRequested")
}

final class SearchNavigationCoordinator
{
    static let shared = SearchNavigationCoordinator()
    var pendingHit: SearchHit?

    private init() {}

    func handleSelected(_ hit: SearchHit)
    {
        pendingHit = hit
        if hit.type == "achievement"
        {
            let _notification = Notification(
                name: .navigateToAchievementsRequested,
                object: hit
            )
            NotificationCenter.default.post(_notification)
        }
        else
        {
            let _notification = Notification(
                name: .navigateToAllSetsRequested,
                object: hit
            )
            NotificationCenter.default.post(_notification)
        }
    }
}
