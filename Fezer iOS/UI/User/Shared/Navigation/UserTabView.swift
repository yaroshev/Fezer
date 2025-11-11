import SwiftUI

struct UserTabView: View {
	let user: User
	@State private var selectedTab = 0
	
	var body: some View {
		TabView(selection: $selectedTab) {
			// Home Tab
			HomeView(user: user, selectedTab: $selectedTab)
				.tabItem {
					Label("Home", systemImage: "house.fill")
				}
				.tag(0)
			
			// Manage Tab
			UserManageView(user: user)
				.tabItem {
					Label("Manage", systemImage: "gearshape.2")
				}
				.tag(1)
			
			// AI Tab
			AIView(user: user)
				.tabItem {
					Label("AI", systemImage: "sparkles")
				}
				.tag(2)

			// Profile Tab
            ProfileView(user: user)
				.tabItem {
					Label("Profile", systemImage: "person.fill")
				}
				.tag(3)
		}
		.onAppear {
			UITabBar.appearance().backgroundColor = UIColor.systemBackground
		}
		.onReceive(NotificationCenter.default.publisher(for: NotificationNames.switchToHomeTab)) { _ in
			selectedTab = 0
		}
        // Removed forcing tab bar visibility so child views (e.g., TaskDetailSheet) can hide it
	}
}

struct UserManageView_Placeholder: View { // Temporary placeholder if needed
	let user: User
	
	var body: some View {
        NavigationStack {
            ScrollView {
				VStack(spacing: 16) {
					// Header
					VStack(spacing: 12) {
						Text("Manage")
							.font(.system(size: 32, weight: .bold, design: .rounded))
							.foregroundColor(.primary)
						Text("Organize your workspace")
							.font(.system(size: 16, weight: .medium))
							.foregroundColor(.secondary)
					}
					.padding(.top, 30)
					.padding(.bottom, 20)

					// Navigation buttons - centered
					VStack(spacing: 16) {
						NavigationLink(destination: MyAvailabilityView(user: user)) {
							NavigateRowButton(
								title: "Time",
								description: "View and manage availability",
								systemImage: "calendar",
								color: .green
							)
						}
						.buttonStyle(PlainButtonStyle())
						
						NavigationLink(destination: MyProjectsView()) {
							NavigateRowButton(
								title: "Projects",
								description: "Create and manage work projects",
								systemImage: "building.2",
								color: .blue
							)
						}
						.buttonStyle(PlainButtonStyle())
						
						NavigationLink(destination: MyInventoryView()) {
							NavigateRowButton(
								title: "Warehouse",
								description: "Manage tools and materials",
								systemImage: "building.2.crop.circle",
								color: .orange
							)
						}
						.buttonStyle(PlainButtonStyle())


						
						NavigationLink(destination: EmptyView()) {
							NavigateRowButton(
								title: "People",
								description: "Manage teams and employees",
								systemImage: "person.3.sequence",
								color: .pink
							)
						}
						.buttonStyle(PlainButtonStyle())
					}
					.padding(.horizontal, 20)
					
					Spacer(minLength: 8)
                }
            }
            .scrollDismissesKeyboard(.interactively)
			.toolbar(.hidden, for: .navigationBar)
		}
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
	}
} 