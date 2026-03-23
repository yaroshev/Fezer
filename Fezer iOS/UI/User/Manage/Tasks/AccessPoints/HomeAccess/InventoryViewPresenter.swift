import SwiftUI

/// Coordinates presentation of WarehouseView (Inventory) as a full-screen overlay that slides in from the right
/// and covers the tab bar. Use this instead of NavigationLink for consistent UX with TasksView.
@MainActor
final class InventoryViewPresenter: ObservableObject {
    @Published private(set) var isPresented: Bool = false

    func present() {
        isPresented = true
    }

    func dismiss() {
        isPresented = false
    }
}
