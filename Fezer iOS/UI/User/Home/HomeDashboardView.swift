import SwiftUI

struct HomeDashboardView: View {
	let user: User

	@EnvironmentObject private var tabManager: HomeTabManager
	@EnvironmentObject private var scanCoordinator: ScanDeepLinkCoordinator
	@EnvironmentObject private var profileStore: ProfileContextStore
	@EnvironmentObject private var inventoryViewPresenter: InventoryViewPresenter
	@ObservedObject private var gamification = GamificationManager.shared
	@StateObject private var discoverySearchVM = SearchViewModel()
	@State private var showMap = false
	@State private var showScoreSheet = false
	@State private var isSearchMode = true
	@State private var pillText = ""
	@State private var showSearchView = false
	@State private var searchInitialQuery: String? = nil
	@State private var showProfileView = false
	@FocusState private var isPillTextFieldFocused: Bool

	/// Room for floating bar: top padding + row (~56) + bottom padding (+ shadow slack).
	private let homeBottomBarClearance: CGFloat = 88

	var body: some View {
		ZStack(alignment: .bottom) {
			Color(.systemGroupedBackground)
				.ignoresSafeArea(edges: .bottom)

			VStack(spacing: 0) {
				HomeProfileHeaderView(profileStore: profileStore, totalPoints: gamification.totalPoints, showScoreSheet: $showScoreSheet, onProfileTap: { showProfileView = true })
					.padding(.horizontal, 20)
					.padding(.top, 20)
					.padding(.bottom, 12)

				VStack(spacing: 0) {
					quickActionsRow
						.padding(.horizontal, 20)
						.padding(.top, 20)

					Spacer(minLength: 0)

					ParticleGlobeView {
						discoverySearchVM.discoverRandom()
					}
					.frame(height: 280)
					.frame(maxWidth: .infinity)

					Spacer(minLength: 0)
				}
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
			.contentShape(Rectangle())
			.simultaneousGesture(
				TapGesture().onEnded { _ in
					isPillTextFieldFocused = false
				}
			)
			.padding(.bottom, homeBottomBarClearance)

			HStack(spacing: 12) {
				dualModePill
					.frame(maxWidth: .infinity)
					.layoutPriority(1)
				tabCreateFAB
			}
			.padding(.horizontal, 20)
			.padding(.top, 8)
			.padding(.bottom, 20)
			.background(Color(.systemGroupedBackground))
		}
		.ignoresSafeArea(edges: .bottom)
		.sheet(item: $discoverySearchVM.discoveryItem) { item in
			DiscoveryRandomSheet(item: item) {
				searchInitialQuery = item.title
				showSearchView = true
				discoverySearchVM.discoveryItem = nil
			}
		}
		.sheet(isPresented: $showScoreSheet) {
			MyScoreLeaderboardsSheet()
				.presentationDetents([.medium, .large])
		}
		.fullScreenCover(isPresented: $showSearchView) {
			SearchView(user: user, initialQuery: searchInitialQuery)
		}
		.fullScreenCover(isPresented: $showMap) {
			HomeView(user: user, selectedTab: .constant(0))
		}
		.fullScreenCover(isPresented: $showProfileView) {
			NavigationStack {
				ProfileView(user: user)
					.toolbar {
						ToolbarItem(placement: .cancellationAction) {
							Button("Done") { showProfileView = false }
						}
					}
			}
		}
		.navigationDestination(item: Binding(
			get: { scanCoordinator.scannerDestination },
			set: { scanCoordinator.scannerDestination = $0 }
		)) { dest in
			ScannerView(user: user, initialScanCode: dest.code)
				.tracksTabTitle("Scanner", icon: "barcode.viewfinder")
				.onDisappear { scanCoordinator.clear() }
		}
		.tracksTabTitle("Home", icon: "house.fill")
	}

	// MARK: - Bottom Bar

	private var dualModePill: some View {
		HStack(spacing: 10) {
			TextField(isSearchMode ? "Search projects, teams, people…" : "Ask anything about your site…", text: $pillText)
				.font(.system(size: 16, weight: .medium))
				.textInputAutocapitalization(.never)
				.autocorrectionDisabled()
				.focused($isPillTextFieldFocused)
				.submitLabel(isSearchMode ? .search : .go)
				.onSubmit {
					if isSearchMode {
						searchInitialQuery = pillText.isEmpty ? nil : pillText.trimmingCharacters(in: .whitespacesAndNewlines)
						showSearchView = true
					} else {
						NotificationCenter.default.post(name: NotificationNames.switchToAITab, object: nil)
					}
				}

			Button {
				isSearchMode.toggle()
			} label: {
				Image(systemName: isSearchMode ? "sparkles" : "magnifyingglass")
					.font(.system(size: 16, weight: .semibold))
					.foregroundStyle(.secondary)
					.frame(width: 44, height: 44)
					.background(
						Circle()
							.fill(Color(.tertiarySystemFill))
					)
			}
			.buttonStyle(.plain)
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 4)
		.frame(height: 56)
		.background(
			Capsule(style: .continuous)
				.fill(Color(.secondarySystemGroupedBackground))
		)
		.overlay(
			Capsule(style: .continuous)
				.strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
		)
		.shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
	}

	private var tabCreateFAB: some View {
		Button { tabManager.addTab() } label: {
			Image(systemName: "plus")
				.font(.system(size: 20, weight: .semibold))
				.foregroundColor(.white)
				.frame(width: 56, height: 56)
				.background(Color.blue)
				.clipShape(Circle())
				.shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 4)
		}
		.buttonStyle(.plain)
	}

	// MARK: - Quick Actions Row

	private var quickActionsRow: some View {
		HStack(spacing: 12) {
			Button { inventoryViewPresenter.present() } label: {
				HomeCompactCell(title: "Resources", icon: "shippingbox.fill", color: .orange)
			}
			Button { showMap = true } label: {
				HomeCompactCell(title: "Locations", icon: "map.fill", color: .green)
			}
			NavigationLink(destination: TimeManagerView(user: user).tracksTabTitle("Planner", icon: "calendar")) {
				HomeCompactCell(title: "Planner", icon: "calendar", color: .blue)
			}
			NavigationLink(destination: ScannerView(user: user).tracksTabTitle("Scanner", icon: "barcode.viewfinder")) {
				HomeCompactCell(title: "Scanner", icon: "barcode.viewfinder", color: .purple)
			}
		}
		.buttonStyle(.plain)
	}

}

// MARK: - Compact Cell (single row)

private struct HomeCompactCell: View {
	let title: String
	let icon: String
	let color: Color

	var body: some View {
		VStack(spacing: 8) {
			Image(systemName: icon)
				.font(.system(size: 20, weight: .medium))
				.foregroundColor(.white)
				.frame(width: 44, height: 44)
				.background(
					RoundedRectangle(cornerRadius: 12, style: .continuous)
						.fill(color.gradient)
				)

			Text(title)
				.font(.system(size: 12, weight: .semibold))
				.foregroundColor(.primary)
				.lineLimit(1)
		}
		.frame(maxWidth: .infinity)
	}
}

// MARK: - Grid Cell (legacy, kept for reuse if needed)

struct HomeGridCell: View {
	let title: String
	let icon: String
	let color: Color

	var body: some View {
		VStack(spacing: 14) {
			Image(systemName: icon)
				.font(.system(size: 28, weight: .medium))
				.foregroundColor(.white)
				.frame(width: 56, height: 56)
				.background(
					RoundedRectangle(cornerRadius: 16, style: .continuous)
						.fill(color.gradient)
				)

			Text(title)
				.font(.system(size: 15, weight: .semibold))
				.foregroundColor(.primary)
		}
		.frame(maxWidth: .infinity)
		.frame(height: 130)
		.background(
			RoundedRectangle(cornerRadius: 22, style: .continuous)
				.fill(Color(.secondarySystemGroupedBackground))
		)
		.overlay(
			RoundedRectangle(cornerRadius: 22, style: .continuous)
				.strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
		)
		.shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 4)
	}
}

#Preview {
	NavigationStack {
		HomeDashboardView(user: User(
			id: UUID(),
			email: "user@example.com",
			firstName: "John",
			lastName: "Doe",
			role: .user
		))
	}
	.environmentObject(HomeTabManager())
	.environmentObject(ScanDeepLinkCoordinator())
	.environmentObject(ProfileContextStore.shared)
	.environmentObject(InventoryViewPresenter())
}
