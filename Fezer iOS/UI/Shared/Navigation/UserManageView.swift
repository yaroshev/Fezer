import SwiftUI

struct UserManageView: View {
	let user: User
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(spacing: 16) {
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

					VStack(spacing: 16) {
						NavigationLink(destination: MyProjectsView().environmentObject(MapUmbrellaListBridge())) {
							NavigateRowButton(
								title: "Projects",
								description: "Create and manage work projects",
								systemImage: "building.2",
								color: .blue
							)
						}
						.buttonStyle(PlainButtonStyle())
						
						NavigationLink(destination: WarehouseView()) {
							NavigateRowButton(
								title: "Inventory",
								description: "Manage tools and materials",
								systemImage: "building.2.crop.circle",
								color: .orange
							)
						}
						.buttonStyle(PlainButtonStyle())


						
						NavigationLink(destination: OrganizationView()) {
							NavigateRowButton(
								title: "Organization",
								description: "Companies, teams, and people",
								systemImage: "person.3.sequence",
								color: .blue
							)
						}
						.buttonStyle(PlainButtonStyle())
					}
					.padding(.horizontal, 20)
					
					Spacer(minLength: 8)
				}
			}
			.toolbar(.hidden, for: .navigationBar)
		}
	}
}

