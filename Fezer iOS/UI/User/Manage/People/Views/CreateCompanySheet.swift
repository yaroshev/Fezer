import SwiftUI

struct CreateCompanySheet: View {
	@Binding var newName: String
	var onCreate: (_ name: String) -> Void
	@Environment(\.dismiss) private var dismiss

	var body: some View {
		NavigationView {
			Form { Section(header: Text("Company Name")) { TextField("Company", text: $newName) } }
			.navigationTitle("New Company")
			.toolbar {
				ToolbarItem(placement: .navigationBarLeading) { Button("Cancel") { dismiss() } }
				ToolbarItem(placement: .navigationBarTrailing) { Button("Create") { let n = newName.trimmingCharacters(in: .whitespacesAndNewlines); guard !n.isEmpty else { return }; onCreate(n); dismiss() }.disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
			}
		}
	}
}


