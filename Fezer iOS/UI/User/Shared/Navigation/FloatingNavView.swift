import SwiftUI

enum MainTab: Int, CaseIterable {
	case home = 0
	case assistant = 1
	case search = 2
	case profile = 3

	var title: String {
		switch self {
		case .home: return "Home"
		case .assistant: return "Assistant"
		case .search: return "Search"
		case .profile: return "Profile"
		}
	}

	var icon: String {
		switch self {
		case .home: return "house.fill"
		case .assistant: return "sparkles"
		case .search: return "magnifyingglass"
		case .profile: return "person.fill"
		}
	}
}

struct FloatingNavView: View {
	let user: User
	@EnvironmentObject private var scanCoordinator: ScanDeepLinkCoordinator
	@State private var selectedTab: MainTab = .home
	@State private var isExpanded = false

	var body: some View {
		ZStack(alignment: .bottomTrailing) {
			tabContent
				.frame(maxWidth: .infinity, maxHeight: .infinity)

			if isExpanded {
				Color.clear
					.contentShape(Rectangle())
					.ignoresSafeArea()
					.onTapGesture { collapse() }
			}

			navPill
		}
		.onReceive(NotificationCenter.default.publisher(for: NotificationNames.switchToHomeTab)) { _ in
			selectedTab = .home
		}
		.onChange(of: scanCoordinator.scannerDestination) { _, dest in
			if dest != nil { selectedTab = .home }
		}
	}

	// MARK: - Content

	@ViewBuilder
	private var tabContent: some View {
		switch selectedTab {
		case .home: TabbedHomeContainerView(user: user)
		case .assistant: AIView(user: user)
		case .search: SearchView(user: user)
		case .profile: ProfileView(user: user)
		}
	}

	// MARK: - Floating Pill (bottom-right, FAB style)

	private var navPill: some View {
		VStack(alignment: .trailing, spacing: 12) {
			Spacer()

			if isExpanded {
				menuCard
					.transition(.opacity.combined(with: .move(edge: .bottom)))
			}

			Button {
				withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
					isExpanded.toggle()
				}
			} label: {
				Image(systemName: isExpanded ? "xmark" : "line.3.horizontal")
					.font(.system(size: 20, weight: .bold))
					.foregroundColor(.white)
					.frame(width: 56, height: 56)
					.background(Color.blue)
					.clipShape(Circle())
					.shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 6)
			}
			.buttonStyle(.plain)
		}
		.padding(.trailing, 16)
		.padding(.bottom, 24)
		.animation(.spring(response: 0.35, dampingFraction: 0.82), value: isExpanded)
	}

	private var menuCard: some View {
		VStack(spacing: 2) {
			ForEach(MainTab.allCases, id: \.rawValue) { tab in
				Button {
					select(tab)
				} label: {
					HStack(spacing: 12) {
						Image(systemName: tab.icon)
							.font(.system(size: 16, weight: .medium))
							.frame(width: 22, alignment: .center)
							.foregroundColor(selectedTab == tab ? .accentColor : .secondary)
						Text(tab.title)
							.font(.system(size: 15, weight: .medium))
							.foregroundColor(.primary)
						Spacer(minLength: 0)
						if selectedTab == tab {
							Image(systemName: "circle.fill")
								.font(.system(size: 6))
								.foregroundColor(.accentColor)
						}
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
					.contentShape(Rectangle())
				}
				.buttonStyle(.plain)
			}
		}
		.padding(.vertical, 8)
		.frame(minWidth: 200)
		.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
		.overlay(
			RoundedRectangle(cornerRadius: 20, style: .continuous)
				.strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
		)
		.shadow(color: .black.opacity(0.08), radius: 20, y: 8)
	}

	// MARK: - Actions

	private func select(_ tab: MainTab) {
		withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
			selectedTab = tab
			isExpanded = false
		}
	}

	private func collapse() {
		withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
			isExpanded = false
		}
	}
}
