import Foundation
import SwiftUI

@MainActor
final class ProfileContextStore: ObservableObject {
    static let shared = ProfileContextStore()

    @Published private(set) var activeProfile: AppProfile
    @Published private(set) var availableProfiles: [AppProfile] = []
    @Published private(set) var isLoading = false

    private let companyService = CompanySupabaseService.shared
    private let userDefaultsKey = "fezer.lastActiveProfileId"
    private let userDefaultsTypeKey = "fezer.lastActiveProfileType"

    private init() {
        guard let user = AuthManager.shared.currentUser else {
            fatalError("ProfileContextStore requires authenticated user")
        }
        self.activeProfile = .user(UserProfile(user: user))
    }

    var currentUser: User {
        AuthManager.shared.currentUser!
    }

    var isUserProfile: Bool {
        activeProfile.profileType == .user
    }

    var isCompanyProfile: Bool {
        activeProfile.profileType == .company
    }

    // MARK: - Load

    func loadAvailableProfiles() async {
        guard let user = AuthManager.shared.currentUser else { return }
        isLoading = true
        defer { isLoading = false }

        var profiles: [AppProfile] = [.user(UserProfile(user: user))]

        do {
            let companies = try await companyService.fetchMyCompanies()
            profiles.append(contentsOf: companies.map { .company(CompanyProfile(company: $0)) })
        } catch {
            #if DEBUG
            print("ProfileContextStore: Failed to load companies: \(error)")
            #endif
        }

        availableProfiles = profiles
        restoreLastProfile(from: profiles)
    }

    private func restoreLastProfile(from profiles: [AppProfile]) {
        guard let savedId = UserDefaults.standard.string(forKey: userDefaultsKey),
              let savedType = UserDefaults.standard.string(forKey: userDefaultsTypeKey),
              let uuid = UUID(uuidString: savedId) else { return }

        let match = profiles.first { $0.id == uuid && $0.profileType.rawValue == savedType }
        if let match {
            activeProfile = match
        }
    }

    // MARK: - Switch

    func switchTo(_ profile: AppProfile) {
        guard availableProfiles.contains(where: { $0.id == profile.id }) else { return }
        activeProfile = profile
        persistSelection()
    }

    private func persistSelection() {
        UserDefaults.standard.set(activeProfile.id.uuidString, forKey: userDefaultsKey)
        UserDefaults.standard.set(activeProfile.profileType.rawValue, forKey: userDefaultsTypeKey)
    }

    /// Call when user logs in to reset and load profiles.
    func resetForNewSession() {
        guard let user = AuthManager.shared.currentUser else { return }
        activeProfile = .user(UserProfile(user: user))
        availableProfiles = []
    }
}
