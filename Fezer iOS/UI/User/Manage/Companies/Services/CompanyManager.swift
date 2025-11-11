import Foundation
import SwiftUI

@MainActor
final class CompanyManager: ObservableObject {
	static let shared = CompanyManager()
	private init() {}

	@Published var companies: [Company] = []
	@Published var isLoading = false
	@Published var searchText = ""
	@Published var errorMessage: String?

	private let service = CompanySupabaseService.shared
	private let auth = AuthManager.shared

	func load() async {
		isLoading = true
		do {
			let list = try await service.fetchCompanies()
			companies = list
			isLoading = false
		} catch {
			errorMessage = error.localizedDescription
			isLoading = false
		}
	}

	func create(name: String) async -> Company? {
		guard let user = auth.currentUser else { return nil }
		do {
			let c = try await service.createCompany(name: name, createdBy: user.id)
			await load()
			return c
		} catch {
			errorMessage = error.localizedDescription
			return nil
		}
	}

	func addMember(companyId: UUID, user: User) async -> Bool {
		do {
			try await service.addMember(companyId: companyId, user: user)
			// keep legacy company_name updated for compatibility
			try? await UserManagementService.shared.updateUserCompany(userId: user.id, companyName: companies.first(where: { $0.id == companyId })?.name)
			return true
		} catch {
			errorMessage = error.localizedDescription
			return false
		}
	}

	func removeMember(companyId: UUID, userId: UUID) async -> Bool {
		do {
			try await service.removeMember(companyId: companyId, userId: userId)
			try? await UserManagementService.shared.updateUserCompany(userId: userId, companyName: nil)
			return true
		} catch {
			errorMessage = error.localizedDescription
			return false
		}
	}

	var filteredCompanies: [Company] {
		let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !q.isEmpty else { return companies }
		return companies.filter { $0.name.localizedCaseInsensitiveContains(q) }
	}
}


