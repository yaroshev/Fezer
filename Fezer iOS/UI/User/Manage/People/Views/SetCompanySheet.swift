import SwiftUI

struct SetCompanySheet: View {
	let user: User
	var onSaved: () -> Void = {}
	
	@Environment(\.dismiss) private var dismiss
	@State private var companyName: String
	@State private var isSaving = false
    @StateObject private var auth = AuthManager.shared
	
	init(user: User, onSaved: @escaping () -> Void = {}) {
		self.user = user
		self.onSaved = onSaved
		_companyName = State(initialValue: user.companyName ?? "")
	}
	
	var body: some View {
		NavigationView {
			Form {
				Section(header: Text("Company")) {
					TextField("Company name", text: $companyName)
				}
			}
			.navigationTitle("Set Company")
			.toolbar {
				ToolbarItem(placement: .navigationBarLeading) { Button("Cancel") { dismiss() } }
				ToolbarItem(placement: .navigationBarTrailing) {
					Button { Task { await save() } } label: { isSaving ? AnyView(ProgressView()) : AnyView(Text("Save")) }
						.disabled(isSaving)
				}
			}
		}
	}
	
	private func save() async {
		isSaving = true
		do {
			let trimmed = companyName.trimmingCharacters(in: .whitespacesAndNewlines)
            // 1) Update legacy/display field on users
            try await UserManagementService.shared.updateUserCompany(userId: user.id, companyName: trimmed.isEmpty ? nil : trimmed)

            // 2) Sync normalized company membership table
            if trimmed.isEmpty {
                // Clearing company: remove all memberships for the user
                try? await CompanySupabaseService.shared.removeAllMemberships(for: user.id)
            } else {
                // Find existing company by name; if none, create it (as developer)
                var targetCompany = try await CompanySupabaseService.shared.findCompanyByName(trimmed)
                if targetCompany == nil, let current = auth.currentUser {
                    targetCompany = try? await CompanySupabaseService.shared.createCompany(name: trimmed, createdBy: current.id)
                }
                if let company = targetCompany {
                    try? await CompanySupabaseService.shared.ensureMembership(companyId: company.id, userId: user.id)
                }
            }
			isSaving = false
			onSaved()
			dismiss()
		} catch {
			isSaving = false
		}
	}
}


