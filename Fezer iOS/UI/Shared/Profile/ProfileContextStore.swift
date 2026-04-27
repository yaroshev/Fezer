import Foundation
import SwiftUI

@MainActor
final class ProfileContextStore: ObservableObject {
    static let shared = ProfileContextStore()

    @Published private(set) var activeProfile: AppProfile
    @Published private(set) var availableProfiles: [AppProfile] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isCreatingCompany = false
    /// Shown when **Create company** from the profile menu fails (e.g. network).
    @Published var companyActionError: String?

    /// Under **personal** umbrella: cached personal org (same scoping as a company org id).
    @Published private(set) var personalWorkspaceOrgId: UUID?
    /// `Company` shell for the personal org — mirrors `activeCompany` when on a company profile.
    @Published private(set) var personalUmbrellaCompany: Company?

    private let companyService = CompanySupabaseService.shared
    private let userDefaultsKey = "fezer.lastActiveProfileId"
    private let userDefaultsTypeKey = "fezer.lastActiveProfileType"

    /// Placeholder only so `shared` can load while logged out (e.g. `AuthManager.clearAuthState()` → `prepareForLogout()`).
    /// Real profile is set by `resetForNewSession()` once a session exists.
    private static let loggedOutPlaceholderUser = User(
        id: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!,
        email: "",
        role: .user
    )

    private init() {
        let user = AuthManager.shared.currentUser ?? Self.loggedOutPlaceholderUser
        self.activeProfile = .user(UserProfile(user: user))
    }

    var currentUser: User? {
        AuthManager.shared.currentUser
    }

    var isUserProfile: Bool {
        activeProfile.profileType == .user
    }

    var isCompanyProfile: Bool {
        activeProfile.profileType == .company
    }

    /// Company for the active profile when operating under a company umbrella; `nil` on personal profile.
    var activeCompany: Company? {
        switch activeProfile {
        case .company(let p): return p.company
        case .user: return nil
        }
    }

    /// Map + “umbrella” UI scope: this org only (company = that company; user = personal org — same as company, not all orgs).
    var mapScopeOrgId: UUID? {
        switch activeProfile {
        case .company(let p): return p.company.id
        case .user: return personalWorkspaceOrgId
        }
    }

    /// The org you’re “under” in the UI: the active company, or the personal org as a `Company` when on the user profile.
    var umbrellaWorkspaceCompany: Company? {
        switch activeProfile {
        case .company(let p): return p.company
        case .user: return personalUmbrellaCompany
        }
    }

    /// Org used for creating projects, tasks, sites, teams — matches active company or personal sandbox.
    func resolvedWorkspaceOrgId() async throws -> UUID {
        switch activeProfile {
        case .company(let p): return p.company.id
        case .user: return try await Store.shared.ensurePersonalOrgId()
        }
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
        await refreshUmbrellaContext()
    }

    /// Fetches/caches the personal org and umbrella `Company` when on the user profile; clears when on a company profile.
    func refreshUmbrellaContext() async {
        switch activeProfile {
        case .company:
            personalWorkspaceOrgId = nil
            personalUmbrellaCompany = nil
        case .user:
            do {
                let id = try await Store.shared.ensurePersonalOrgId()
                personalWorkspaceOrgId = id
                if let org = try await Store.shared.org(id: id) {
                    let n = (try? await Store.shared.members(orgId: id).count) ?? 0
                    personalUmbrellaCompany = org.toCompany(memberCount: n)
                } else {
                    personalUmbrellaCompany = nil
                }
            } catch {
                personalWorkspaceOrgId = nil
                personalUmbrellaCompany = nil
            }
        }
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
        Task { await refreshUmbrellaContext() }
    }

    /// Switches the app umbrella to the org that owns a deep-linked object when the user has that profile.
    /// Company orgs map directly to company profiles; the personal org maps to the user profile.
    @discardableResult
    func switchToWorkspaceOrgIfAvailable(_ orgId: UUID) async -> Bool {
        if availableProfiles.isEmpty {
            await loadAvailableProfiles()
        }

        if activeProfile.profileType == .company, activeProfile.id == orgId {
            return true
        }

        if let companyProfile = availableProfiles.first(where: {
            if case .company = $0 { return $0.id == orgId }
            return false
        }) {
            switchTo(companyProfile)
            return true
        }

        if personalWorkspaceOrgId == nil {
            await refreshUmbrellaContext()
        }
        if personalWorkspaceOrgId == orgId,
           let userProfile = availableProfiles.first(where: { $0.profileType == .user }) {
            switchTo(userProfile)
            return true
        }

        return false
    }

    /// Creates a new org, reloads profiles, and switches to its company umbrella (same behavior as Organization → **+**).
    func createCompany() async {
        guard let userId = AuthManager.shared.currentUser?.id else {
            companyActionError = "Not signed in"
            return
        }
        companyActionError = nil
        isCreatingCompany = true
        defer { isCreatingCompany = false }

        do {
            let existing = try await companyService.fetchMyCompanies()
            let name = uniqueCompanyName(base: "New Company", existing: existing)
            let created = try await companyService.createCompany(name: name, createdBy: userId)
            await loadAvailableProfiles()
            if let match = availableProfiles.first(where: { $0.id == created.id }) {
                switchTo(match)
            }
        } catch {
            let msg = error.localizedDescription
            if msg.contains("duplicate") || msg.contains("companies_name_key") || msg.contains("unique") {
                let fallback = "New Company \(UUID().uuidString.prefix(8))"
                do {
                    let created = try await companyService.createCompany(name: fallback, createdBy: userId)
                    await loadAvailableProfiles()
                    if let match = availableProfiles.first(where: { $0.id == created.id }) {
                        switchTo(match)
                    }
                } catch {
                    companyActionError = error.localizedDescription
                }
            } else {
                companyActionError = error.localizedDescription
            }
        }
    }

    private func uniqueCompanyName(base: String, existing: [Company]) -> String {
        let names = Set(existing.map(\.name))
        var name = base
        var n = 1
        while names.contains(name) {
            n += 1
            name = "\(base) \(n)"
        }
        return name
    }

    private func persistSelection() {
        UserDefaults.standard.set(activeProfile.id.uuidString, forKey: userDefaultsKey)
        UserDefaults.standard.set(activeProfile.profileType.rawValue, forKey: userDefaultsTypeKey)
    }

    /// Call when a session becomes authenticated so UI (e.g. tab-bar avatar) matches `AuthManager.currentUser`.
    func resetForNewSession() {
        guard let user = AuthManager.shared.currentUser else { return }
        activeProfile = .user(UserProfile(user: user))
        availableProfiles = []
        personalWorkspaceOrgId = nil
        personalUmbrellaCompany = nil
        Task { await refreshUmbrellaContext() }
    }

    /// Clears persisted workspace selection and cached profile list. Call on sign-out so the next account does not inherit stale `activeProfile` / UserDefaults.
    func prepareForLogout() {
        availableProfiles = []
        companyActionError = nil
        personalWorkspaceOrgId = nil
        personalUmbrellaCompany = nil
        UserDefaults.standard.removeObject(forKey: userDefaultsKey)
        UserDefaults.standard.removeObject(forKey: userDefaultsTypeKey)
    }
}
