import SwiftUI

struct UserTabView: View {
	let user: User
	@EnvironmentObject private var scanCoordinator: ScanDeepLinkCoordinator
	@EnvironmentObject private var pendingDeepLinks: PendingDeepLinkState
	@StateObject private var tabManager = HomeTabManager()
	@StateObject private var tasksViewPresenter = TasksViewPresenter()
	@StateObject private var inventoryViewPresenter = InventoryViewPresenter()

	private var hasMultipleTabs: Bool { tabManager.tabs.count > 1 }

	var body: some View {
		ZStack {
			VStack(spacing: 0) {
				contentLayer
					.frame(maxWidth: .infinity, maxHeight: .infinity)

				if hasMultipleTabs {
					bottomStripSection
				}
			}

			if tabManager.showingGrid {
				HomeTabGridView(tabManager: tabManager)
					.transition(.opacity.combined(with: .scale(scale: 0.95)))
					.zIndex(9999)
			}

			if let dest = scanCoordinator.scannerDestination {
				ScannerSlideOverlay(user: user, destination: dest, onDismiss: { scanCoordinator.clear() })
					.transition(
						.asymmetric(
							insertion: .move(edge: .trailing).combined(with: .opacity),
							removal: .move(edge: .trailing).combined(with: .opacity)
						)
					)
					.zIndex(10_000)
			}
		}
		.animation(.spring(response: 0.35, dampingFraction: 0.85), value: tabManager.showingGrid)
		.animation(.spring(response: 0.35, dampingFraction: 0.85), value: tabManager.stripExpanded)
		.animation(.spring(response: 0.35, dampingFraction: 0.85), value: hasMultipleTabs)
		.environmentObject(tabManager)
		.environmentObject(tasksViewPresenter)
		.environmentObject(inventoryViewPresenter)
		.environmentObject(TaskWorkSessionStore.shared)
		.animation(.easeOut(duration: 0.18), value: tasksViewPresenter.isPresented)
		.animation(.easeInOut(duration: 0.3), value: inventoryViewPresenter.isPresented)
		// Task deep links / push: `TabbedHomeContainerView` → `OrbViewModel.handleDeliveredTaskDeepLink` (Plan + action card, not `TasksView`).
		.onChange(of: pendingDeepLinks.pendingNoteId) { _, _ in
			guard let noteId = pendingDeepLinks.pendingNoteId else { return }
			openPendingNote(noteId)
		}
		.onAppear {
			if let noteId = pendingDeepLinks.pendingNoteId {
				openPendingNote(noteId)
			}
		}
	}

	private func openPendingNote(_ noteId: UUID) {
		pendingDeepLinks.clearNote()
		tasksViewPresenter.dismiss()
		inventoryViewPresenter.dismiss()
		tabManager.showingGrid = false
		NotificationCenter.default.post(
			name: NotificationNames.openSharedNote,
			object: nil,
			userInfo: ["noteId": noteId.uuidString]
		)
	}

	// MARK: - Content Layer

	@ViewBuilder
	private var contentLayer: some View {
		ZStack {
			TabbedHomeContainerView(user: user)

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
	}

	// MARK: - Bottom Strip

	@ViewBuilder
	private var bottomStripSection: some View {
		if tabManager.stripExpanded {
			VStack(spacing: 0) {
				Divider()
				HomeTabStripView(tabManager: tabManager)
					.padding(.vertical, 4)
			}
			.background(Color(.systemGroupedBackground).ignoresSafeArea(edges: .bottom))
			.transition(.move(edge: .bottom).combined(with: .opacity))
		} else {
			collapsedStripHandle
				.transition(.move(edge: .bottom).combined(with: .opacity))
		}
	}

	private var collapsedStripHandle: some View {
		Button {
			withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
				tabManager.stripExpanded = true
			}
		} label: {
			HStack(spacing: 5) {
				Image(systemName: "chevron.up")
					.font(.system(size: 9, weight: .bold))
				Text("\(tabManager.tabs.count) Tabs")
					.font(.system(size: 13, weight: .semibold))
			}
			.foregroundColor(.secondary)
			.padding(.horizontal, 14)
			.padding(.vertical, 8)
			.background(
				Capsule()
					.fill(Color(.secondarySystemGroupedBackground))
			)
			.overlay(
				Capsule()
					.strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
			)
		}
		.buttonStyle(.plain)
		.frame(maxWidth: .infinity)
		.padding(.vertical, 6)
		.background(Color(.systemGroupedBackground).ignoresSafeArea(edges: .bottom))
	}
}

// MARK: - Tasks View Overlay

private struct TasksViewOverlay: View {
	let onDismiss: () -> Void

	var body: some View {
		NavigationStack {
			TasksView(onDismiss: onDismiss)
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.background(Color(.systemGroupedBackground).ignoresSafeArea())
	}
}

// MARK: - Inventory View Overlay

private struct InventoryViewOverlay: View {
	let onDismiss: () -> Void

	var body: some View {
		NavigationStack {
			WarehouseView(onDismiss: onDismiss)
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.background(Color(.systemGroupedBackground).ignoresSafeArea())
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
		.environmentObject(PendingDeepLinkState())
	}
}
