import Foundation
import SwiftUI

final class SessionManager: ObservableObject {
    @Published var currentUsername: String? {
        didSet {
            let key = "currentUsername"
            if let name = currentUsername {
                UserDefaults.standard.set(name, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
    }

    var isLoggedIn: Bool { currentUsername != nil }

    init() {
        self.currentUsername = UserDefaults.standard.string(forKey: "currentUsername")
    }

    func logIn(username: String) {
        currentUsername = username
    }

    func logOut() {
        currentUsername = nil
    }
}
