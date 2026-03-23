import SwiftUI

struct UserTabView: View {
	let user: User
	@EnvironmentObject private var scanCoordinator: ScanDeepLinkCoordinator
	@StateObject private var tasksViewPresenter = TasksViewPresenter()
	@StateObject private var inventoryViewPresenter = InventoryViewPresenter()
	@State private var showAIChat = false

	var body: some View {
		ZStack {
			TabbedHomeContainerView(user: user)
				.onReceive(NotificationCenter.default.publisher(for: NotificationNames.switchToAITab)) { _ in
					showAIChat = true
				}
				.onReceive(NotificationCenter.default.publisher(for: NotificationNames.switchToHomeTab)) { _ in
					showAIChat = false
				}

			if tasksViewPresenter.isPresented {
				TasksViewOverlay(onDismiss: { tasksViewPresenter.dismiss() })
					.transition(.asymmetric(
						insertion: .move(edge: .trailing).combined(with: .opacity),
						removal: .move(edge: .trailing).combined(with: .opacity)
					))
					.zIndex(1000)
			}

			if inventoryViewPresenter.isPresented {
				InventoryViewOverlay(onDismiss: { inventoryViewPresenter.dismiss() })
					.transition(.asymmetric(
						insertion: .move(edge: .trailing).combined(with: .opacity),
						removal: .move(edge: .trailing).combined(with: .opacity)
					))
					.zIndex(1000)
			}
		}
		.fullScreenCover(isPresented: $showAIChat) {
			AIView(user: user)
		}
		.environmentObject(tasksViewPresenter)
		.environmentObject(inventoryViewPresenter)
		.animation(.easeInOut(duration: 0.3), value: tasksViewPresenter.isPresented)
		.animation(.easeInOut(duration: 0.3), value: inventoryViewPresenter.isPresented)
	}
}

// MARK: - Tasks View Overlay (slide-from-right, covers tab bar)

private struct TasksViewOverlay: View {
	let onDismiss: () -> Void

	var body: some View {
		NavigationStack {
			TasksView(onDismiss: onDismiss)
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.background(Color(.systemGroupedBackground))
		.ignoresSafeArea()
	}
}

// MARK: - Inventory View Overlay (slide-from-right, covers tab bar)

private struct InventoryViewOverlay: View {
	let onDismiss: () -> Void

	var body: some View {
		NavigationStack {
			WarehouseView(onDismiss: onDismiss)
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.background(Color(.systemGroupedBackground))
		.ignoresSafeArea()
	}
}

struct UserTabView_Previews: PreviewProvider {
	static var previews: some View {
		UserTabView(user: User(
			id: UUID(),
			email: "client@example.com",
			firstName: "Jane",
			lastName: "Smith",
			role: .user
		))
		.environmentObject(ScanDeepLinkCoordinator())
	}
} 