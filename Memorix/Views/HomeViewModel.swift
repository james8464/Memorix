import SwiftUI

final class HomeViewModel: ObservableObject {
    // In a real app, this would fetch data and manage state.
    // Keeping it minimal for now.
    @Published var username: String = "Guest"
}
