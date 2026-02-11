
import Foundation
import SwiftUI

extension AllSetsActions
{
    // opens this section
    static func open(_ node: Node, selection: Binding<Node?>)
    {
        switch node
        {
        case .folder(_):
            selection.wrappedValue = node
        case .set(let _set):
            guard let _username = UserSession.currentUsername else
            {
                return
            }
            requireUnlockIfLocked(itemType: "set", itemName: _set.name, username: _username) //OBJECTIVE FS-3.3
            {
                NotificationCenter.default.post(name: .navigateToNewSetRequested, object: _set)
            }
        }
    }
}

