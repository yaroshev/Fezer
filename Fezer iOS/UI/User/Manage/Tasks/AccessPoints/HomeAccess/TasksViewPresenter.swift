import SwiftUI

/// Coordinates presentation of TasksView as a full-screen overlay that slides in from the right
/// and covers the tab bar. Use this instead of NavigationLink for consistent UX.
@MainActor
final class TasksViewPresenter: ObservableObject {
    @Published private(set) var isPresented: Bool = false

    func present() {
        isPresented = true
    }

    func dismiss() {
        isPresented = false
    }
}
