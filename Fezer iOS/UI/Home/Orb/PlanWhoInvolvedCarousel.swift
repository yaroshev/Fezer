import SwiftUI

/// Owns drill-down navigation so the plan footer **Back** can pop levels without a duplicate in-grid control.
@MainActor
final class WhoInvolvedNavHolder: ObservableObject {
    @Published var nav: WhoNav

    init() {
        let store = ProfileContextStore.shared
        if let company = store.umbrellaWorkspaceCompany {
            nav = .companyTeams(company)
        } else {
            nav = .pickCompany
        }
    }

    /// Pops one drill level when possible; returns `true` if handled (footer should not change wizard step).
    @discardableResult
    func tryPopFooterBack() -> Bool {
        let workspaceCompany = ProfileContextStore.shared.umbrellaWorkspaceCompany
        switch nav {
        case .pickCompany:
            return false
        case .companyTeams(let company):
            if let w = workspaceCompany, w.id == company.id {
                return false
            }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            nav = .pickCompany
            return true
        }
    }

    func applyInitialNav(companies: [Company]) {
        let focus = ProfileContextStore.shared.umbrellaWorkspaceCompany
        if let focus {
            if let match = companies.first(where: { $0.id == focus.id }) {
                nav = .companyTeams(match)
            } else {
                nav = .companyTeams(focus)
            }
        } else {
            nav = .pickCompany
        }
    }

    func resetFromProfile() {
        let store = ProfileContextStore.shared
        if let company = store.umbrellaWorkspaceCompany {
            nav = .companyTeams(company)
        } else {
            nav = .pickCompany
        }
    }
}

/// Picker for **who is involved**: multi-select with checkmarks; Next enabled when selection is non-empty or **Just me**.
struct PlanWhoInvolvedCarousel: View {
    @ObservedObject var navHolder: WhoInvolvedNavHolder
    @ObservedObject private var auth = AuthManager.shared
    @ObservedObject private var profileStore = ProfileContextStore.shared
    /// Plan wizard: parent enables **Next** when there is a valid pick (selection or **Just me**).
    var wizardStepReady: Binding<Bool>? = nil
    /// Fires when the committed pick changes.
    var onPickConfirmed: ((PlanWhoConfirmed?) -> Void)? = nil
    /// When the user commits **Just me**, parent can advance the wizard without an extra tap.
    var onJustMeAdvance: (() -> Void)? = nil

    private let tint = Color(hex: "1D9E75")

    /// Company or personal umbrella — when set, we open this org’s hierarchy immediately (same as company org mode).
    private var workspaceCompany: Company? {
        profileStore.umbrellaWorkspaceCompany
    }

    private let cardH: CGFloat = 80
    private let cardPadding: CGFloat = 6
    private let cardCornerRadius: CGFloat = 12

    @State private var selection: Set<WhoToken> = []
    /// Per-involvement task role (manager / contributor / viewer); keyed while the token is selected.
    @State private var roleByToken: [WhoToken: ProjectRole] = [:]
    @State private var choice: PlanWhoConfirmed?

    private func publishWizardReady() {
        wizardStepReady?.wrappedValue = choice?.hasContent == true
    }

    private func emitPickIfConfirmed() {
        onPickConfirmed?(choice)
    }

    @State private var companies: [Company] = []
    @State private var contacts: [Obj] = []
    @State private var membersByCompany: [UUID: [CompanyMember]] = [:]
    @State private var isLoading = false
    @State private var loadError: String?

    init(
        navHolder: WhoInvolvedNavHolder,
        wizardStepReady: Binding<Bool>? = nil,
        onPickConfirmed: ((PlanWhoConfirmed?) -> Void)? = nil,
        onJustMeAdvance: (() -> Void)? = nil
    ) {
        self.navHolder = navHolder
        self.wizardStepReady = wizardStepReady
        self.onPickConfirmed = onPickConfirmed
        self.onJustMeAdvance = onJustMeAdvance
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            pickerContent
        }
        .task { await loadSources() }
        .onAppear {
            publishWizardReady()
        }
        .onChange(of: choice) { _, _ in
            publishWizardReady()
            emitPickIfConfirmed()
        }
        .onChange(of: profileStore.activeProfile.id) { _, _ in
            selection = []
            roleByToken = [:]
            choice = nil
            applyInitialNav()
        }
        .onChange(of: profileStore.personalUmbrellaCompany?.id) { _, _ in
            applyInitialNav()
        }
    }

    private var pickerContent: some View {
        Group {
            if isLoading && companies.isEmpty && contacts.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .frame(height: cardH + 4)
            } else {
                if let loadError {
                    Text(loadError)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                tileGrid
            }
        }
    }

    private var tileGridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
    }

    // MARK: - Partner / network contacts (aligned with `CompanyMembersView` partner-directory rule)

    /// Partner org directory entry: `contact_company_name` is set and is not the host org’s name (e.g. Horizon vs Farmer).
    private func isPartnerNetworkContact(_ contact: Obj, hostCompany: Company) -> Bool {
        guard let label = contact.contactCompanyName?
            .trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty
        else { return false }
        return label.compare(hostCompany.name, options: [.caseInsensitive, .diacriticInsensitive]) != .orderedSame
    }

    private func splitContactsForHostOrg(_ list: [Obj], hostCompany: Company) -> (primary: [Obj], network: [Obj]) {
        var primary: [Obj] = []
        var network: [Obj] = []
        for c in list {
            if isPartnerNetworkContact(c, hostCompany: hostCompany) {
                network.append(c)
            } else {
                primary.append(c)
            }
        }
        return (primary, network)
    }

    /// Partner-directory contacts (flat pick) — same rule as drill-down, keyed by the directory org (`contact.orgId`).
    private var partnerContactsAtPickLevel: [Obj] {
        contacts.filter { c in
            guard let host = companies.first(where: { $0.id == c.orgId }) else { return false }
            return isPartnerNetworkContact(c, hostCompany: host)
        }
    }

    /// **Just me** matches the width of one tile column; spacers preserve a three-column rhythm without phantom rows.
    private var myselfTileOnlyRow: some View {
        HStack(alignment: .top, spacing: 8) {
            myselfCard
                .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
                .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
                .frame(maxWidth: .infinity)
        }
        .accessibilityElement(children: .contain)
    }

    private func roleBinding(for token: WhoToken) -> Binding<ProjectRole> {
        Binding(
            get: { roleByToken[token] ?? .contributor },
            set: { newValue in
                roleByToken[token] = newValue
                Task { await syncChoiceFromSelection() }
            }
        )
    }

    /// Role strip shown under a selected tile (manager / contributor / viewer).
    private func taskRoleInlineRow(role: Binding<ProjectRole>) -> some View {
        HStack(spacing: 0) {
            ForEach(ProjectRole.allCases, id: \.self) { r in
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    role.wrappedValue = r
                } label: {
                    Image(systemName: r.icon)
                        .font(.system(size: 12, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill((role.wrappedValue == r) ? tint.opacity(0.22) : Color.clear)
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder((role.wrappedValue == r) ? tint.opacity(0.55) : Color.clear, lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)
                .foregroundStyle((role.wrappedValue == r) ? Color.primary : Color.secondary)
                .accessibilityLabel(r.displayName)
            }
        }
        .padding(4)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(.tertiarySystemFill).opacity(0.75))
        }
    }

    @ViewBuilder
    private func selectableTileWrapper<Content: View>(token: WhoToken, @ViewBuilder content: () -> Content) -> some View {
        let sel = selection.contains(token)
        VStack(alignment: .leading, spacing: 6) {
            content()
            if sel {
                taskRoleInlineRow(role: roleBinding(for: token))
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: sel)
    }

    @ViewBuilder
    private var tileGrid: some View {
        Group {
            switch navHolder.nav {
            case .pickCompany:
                pickCompanyLayout
            case .companyTeams(let company):
                companyTeamsLayout(company: company)
            }
        }
        .padding(.vertical, 2)
    }

    /// **Just me** on its own grid row as a single tile (same width as other cards); companies/contacts below.
    private var pickCompanyLayout: some View {
        VStack(alignment: .leading, spacing: 10) {
            myselfTileOnlyRow

            if companies.isEmpty {
                if !contacts.isEmpty {
                    Divider()
                        .opacity(0.35)
                }
                contactsOnlySection
            } else {
                Divider()
                    .opacity(0.35)
                Text("Your companies")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .textCase(.uppercase)
                    .tracking(0.3)

                LazyVGrid(columns: tileGridColumns, alignment: .leading, spacing: 8) {
                    ForEach(companies) { company in
                        companyPickCard(company: company)
                    }
                }

                if !partnerContactsAtPickLevel.isEmpty {
                    Divider()
                        .opacity(0.35)
                    Text("Partner network")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .textCase(.uppercase)
                        .tracking(0.3)

                    LazyVGrid(columns: tileGridColumns, alignment: .leading, spacing: 8) {
                        ForEach(partnerContactsAtPickLevel) { contact in
                            contactCard(contact: contact)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var contactsOnlySection: some View {
        if contacts.isEmpty {
            Text("No org contacts yet")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: cardH, alignment: .center)
        } else {
            Text("Contacts")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.tertiary)
                .textCase(.uppercase)
                .tracking(0.3)

            LazyVGrid(columns: tileGridColumns, alignment: .leading, spacing: 8) {
                ForEach(contacts) { contact in
                    contactCard(contact: contact)
                }
            }
        }
    }

    @ViewBuilder
    private func companyTeamsLayout(company: Company) -> some View {
        let scopedToHere = workspaceCompany?.id == company.id
        Group {
            if scopedToHere {
                VStack(alignment: .leading, spacing: 10) {
                    myselfTileOnlyRow
                    Divider()
                        .opacity(0.35)
                    companyOrganizationSections(company: company)
                }
            } else {
                companyOrganizationSections(company: company)
            }
        }
        .task(id: company.id) {
            await ensureMembersLoaded(for: company.id)
        }
    }

    @ViewBuilder
    private func companyOrganizationSections(company: Company) -> some View {
        let orgMembers = membersByCompany[company.id] ?? []
        let allContacts = contactsForOrg(company)
        let split = splitContactsForHostOrg(allContacts, hostCompany: company)
        let primaryContacts = split.primary
        let networkContacts = split.network

        let primaryEmpty = orgMembers.isEmpty && primaryContacts.isEmpty
        let whollyEmpty = primaryEmpty && networkContacts.isEmpty

        VStack(alignment: .leading, spacing: 10) {
            if whollyEmpty {
                Text("No people or contacts in this org yet")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: cardH, alignment: .center)
            } else {
                if !primaryEmpty {
                    LazyVGrid(columns: tileGridColumns, alignment: .leading, spacing: 8) {
                        if !orgMembers.isEmpty {
                            ForEach(orgMembers) { member in
                                companyMemberCard(member: member)
                            }
                        }

                        if !primaryContacts.isEmpty {
                            ForEach(primaryContacts) { contact in
                                contactCard(contact: contact)
                            }
                        }
                    }
                }

                if !networkContacts.isEmpty {
                    if !primaryEmpty {
                        Divider()
                            .opacity(0.35)
                    }
                    Text("Partner network")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .textCase(.uppercase)
                        .tracking(0.3)

                    LazyVGrid(columns: tileGridColumns, alignment: .leading, spacing: 8) {
                        ForEach(networkContacts) { contact in
                            contactCard(contact: contact)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Company (single org avatar)

    private func companyPickCard(company: Company) -> some View {
        let token = WhoToken.company(company.id)
        let selected = selection.contains(token)
        return selectableTileWrapper(token: token) {
            companyTitleCard(
                company: company,
                title: company.name,
                subtitle: "\(company.memberCount) members",
                selected: selected,
                onTap: {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    navHolder.nav = .companyTeams(company)
                },
                onLongPress: {
                    toggle(token)
                }
            )
        }
    }

    private func companyTitleCard(
        company: Company,
        title: String,
        subtitle: String,
        selected: Bool,
        onTap: @escaping () -> Void,
        onLongPress: (() -> Void)?
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            CompanyAvatarView(company: company, size: 24)
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(subtitle)
                .font(.system(size: 8))
                .foregroundStyle(.tertiary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: cardH, alignment: .topLeading)
        .padding(cardPadding)
        .background {
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .fill(Color(.tertiarySystemFill))
        }
        .overlay {
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .strokeBorder(selected ? tint : Color.primary.opacity(0.08), lineWidth: selected ? 2 : 1)
        }
        .overlay(alignment: .topTrailing) {
            selectionBadge(selected)
        }
        .contentShape(RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous))
        .onTapGesture { onTap() }
        .optionalLongPress(onLongPress)
    }

    private func companyMemberCard(member: CompanyMember) -> some View {
        let token = WhoToken.user(member.user.id)
        let selected = selection.contains(token)
        return selectableTileWrapper(token: token) {
            personAvatarCard(
                title: member.user.displayName,
                subtitle: member.positionName ?? "Member",
                user: member.user,
                selected: selected,
                onTap: { toggle(token) }
            )
        }
    }

    private func contactCard(contact: Obj) -> some View {
        let token = WhoToken.contact(contact.id)
        let selected = selection.contains(token)
        return selectableTileWrapper(token: token) {
            compactGlyphCard(
                title: contact.name,
                subtitle: contact.contactRole ?? contact.contactCompanyName ?? "Contact",
                systemImage: "person.crop.circle.fill",
                selected: selected,
                onTap: { toggle(token) }
            )
        }
    }

    private var myselfCard: some View {
        let me = auth.currentUser
        return VStack(alignment: .leading, spacing: 3) {
            if let me {
                AsyncImageView(
                    url: me.fullAvatarUrl,
                    size: 32,
                    cornerRadius: 16,
                    initials: AvatarInitials.fromDisplayName(me.displayName),
                    initialsTextColor: tint,
                    initialsFill: AnyShapeStyle(tint.opacity(0.18))
                )
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(tint)
                    .frame(width: 32, height: 32)
            }
            Text("Just me")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
            Text("Solo")
                .font(.system(size: 8))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: cardH, alignment: .topLeading)
        .padding(cardPadding)
        .background {
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .fill(Color(.tertiarySystemFill))
        }
        .overlay {
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .strokeBorder((choice?.myself == true) ? tint : Color.primary.opacity(0.08), lineWidth: (choice?.myself == true) ? 2 : 1)
        }
        .overlay(alignment: .topTrailing) {
            if choice?.myself == true {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, tint)
                    .padding(3)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous))
        .onTapGesture { confirmJustMe() }
    }

    // MARK: - Card shells

    private func personAvatarCard(
        title: String,
        subtitle: String,
        user: User,
        selected: Bool,
        onTap: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            AsyncImageView(
                url: user.fullAvatarUrl,
                size: 32,
                cornerRadius: 16,
                initials: AvatarInitials.fromDisplayName(user.displayName),
                initialsTextColor: tint,
                initialsFill: AnyShapeStyle(tint.opacity(0.18))
            )
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
            Text(subtitle)
                .font(.system(size: 8))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: cardH, alignment: .topLeading)
        .padding(cardPadding)
        .background {
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .fill(Color(.tertiarySystemFill))
        }
        .overlay {
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .strokeBorder(selected ? tint : Color.primary.opacity(0.08), lineWidth: selected ? 2 : 1)
        }
        .overlay(alignment: .topTrailing) {
            selectionBadge(selected)
        }
        .contentShape(RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous))
        .onTapGesture { onTap() }
    }

    private func compactGlyphCard(
        title: String,
        subtitle: String,
        systemImage: String,
        selected: Bool,
        onTap: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Image(systemName: systemImage)
                .font(.system(size: 14))
                .foregroundStyle(tint)
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(subtitle)
                .font(.system(size: 8))
                .foregroundStyle(.tertiary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: cardH, alignment: .topLeading)
        .padding(cardPadding)
        .background {
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .fill(Color(.tertiarySystemFill))
        }
        .overlay {
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .strokeBorder(selected ? tint : Color.primary.opacity(0.08), lineWidth: selected ? 2 : 1)
        }
        .overlay(alignment: .topTrailing) {
            selectionBadge(selected)
        }
        .contentShape(RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous))
        .onTapGesture { onTap() }
    }

    private func selectionBadge(_ selected: Bool) -> some View {
        Group {
            if selected {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, tint)
                    .padding(3)
            }
        }
    }

    private func toggle(_ token: WhoToken) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        if choice?.myself == true {
            choice = nil
        }
        if selection.contains(token) {
            selection.remove(token)
            roleByToken[token] = nil
        } else {
            selection.insert(token)
            if roleByToken[token] == nil {
                roleByToken[token] = .contributor
            }
        }
        Task { await syncChoiceFromSelection() }
    }

    private func confirmJustMe() {
        if choice?.myself == true {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            choice = nil
            return
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        choice = PlanWhoConfirmed(
            myself: true,
            wholeCompanies: [],
            users: [],
            contacts: [],
            participantTaskRoles: PlanParticipantTaskRoles()
        )
        selection = []
        roleByToken = [:]
        onPickConfirmed?(choice)
        DispatchQueue.main.async {
            onJustMeAdvance?()
        }
    }

    @MainActor
    private func syncChoiceFromSelection() async {
        guard !selection.isEmpty else {
            choice = nil
            return
        }
        guard let built = await buildConfirmed(), built.hasContent else {
            choice = nil
            return
        }
        choice = built
    }

    private func buildConfirmed() async -> PlanWhoConfirmed? {
        guard !selection.isEmpty else { return nil }
        let myself = false
        var wholeCompanies: [Company] = []
        var users: [User] = []
        var contactObjs: [Obj] = []

        for token in selection {
            switch token {
            case .company(let id):
                if let c = companies.first(where: { $0.id == id }) {
                    wholeCompanies.append(c)
                }
            case .user(let id):
                if let u = findUser(id: id) {
                    users.append(u)
                } else if let u = try? await Store.shared.lookupUser(id) {
                    users.append(u)
                }
            case .contact(let id):
                if let o = contacts.first(where: { $0.id == id }) {
                    contactObjs.append(o)
                }
            }
        }

        var seen = Set<UUID>()
        users = users.filter { seen.insert($0.id).inserted }

        var pr = PlanParticipantTaskRoles()
        for tok in selection {
            let r = roleByToken[tok] ?? .contributor
            switch tok {
            case .company(let id): pr.companies[id] = r
            case .user(let id): pr.users[id] = r
            case .contact(let id): pr.contacts[id] = r
            }
        }

        return PlanWhoConfirmed(
            myself: myself,
            wholeCompanies: wholeCompanies,
            users: users,
            contacts: contactObjs,
            participantTaskRoles: pr
        )
    }

    private func findUser(id: UUID) -> User? {
        if auth.currentUser?.id == id { return auth.currentUser }
        for (_, members) in membersByCompany {
            if let m = members.first(where: { $0.user.id == id }) {
                return m.user
            }
        }
        return nil
    }

    @MainActor
    private func loadSources() async {
        isLoading = true
        loadError = nil
        defer { isLoading = false }
        do {
            if profileStore.isUserProfile {
                await profileStore.refreshUmbrellaContext()
                companies = []
                if let u = profileStore.umbrellaWorkspaceCompany {
                    await loadMembers(for: u.id)
                }
            } else {
                companies = try await CompanySupabaseService.shared.fetchMyCompanies()
                for c in companies {
                    await loadMembers(for: c.id)
                }
            }
            guard let userId = AuthManager.shared.currentUser?.id else {
                contacts = []
                applyInitialNav()
                return
            }
            let memberships = try await Store.shared.memberships(userId: userId)
            let orgFilter: Set<UUID>?
            if profileStore.isUserProfile, let oid = profileStore.mapScopeOrgId {
                orgFilter = [oid]
            } else {
                orgFilter = nil
            }
            var byId: [UUID: Obj] = [:]
            for m in memberships {
                if let orgFilter, !orgFilter.contains(m.orgId) { continue }
                let batch = try await Store.shared.contacts(orgId: m.orgId)
                for o in batch { byId[o.id] = o }
            }
            contacts = Array(byId.values).sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            applyInitialNav()
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func ensureMembersLoaded(for companyId: UUID) async {
        if membersByCompany[companyId] != nil { return }
        await loadMembers(for: companyId)
    }

    private func loadMembers(for companyId: UUID) async {
        do {
            let rows = try await CompanySupabaseService.shared.fetchMembers(companyId: companyId)
            membersByCompany[companyId] = rows
        } catch {
            membersByCompany[companyId] = []
        }
    }

    private func contactsForOrg(_ company: Company) -> [Obj] {
        contacts.filter { $0.orgId == company.id }
    }

    private func applyInitialNav() {
        navHolder.applyInitialNav(companies: companies)
    }
}

private extension View {
    @ViewBuilder
    func optionalLongPress(_ action: (() -> Void)?) -> some View {
        if let action {
            self.onLongPressGesture(minimumDuration: 0.45) { action() }
        } else {
            self
        }
    }
}

// MARK: - Navigation

enum WhoNav: Equatable {
    case pickCompany
    case companyTeams(Company)
}

// MARK: - Selection

private enum WhoToken: Hashable {
    case company(UUID)
    case user(UUID)
    case contact(UUID)
}

/// Task roles chosen in the plan wizard for each involvement (maps to assignee capabilities on create).
struct PlanParticipantTaskRoles: Equatable {
    var users: [UUID: ProjectRole] = [:]
    var contacts: [UUID: ProjectRole] = [:]
    var companies: [UUID: ProjectRole] = [:]
}

struct PlanWhoConfirmed: Equatable {
    var myself: Bool
    var wholeCompanies: [Company]
    var users: [User]
    var contacts: [Obj]
    var participantTaskRoles: PlanParticipantTaskRoles

    var hasContent: Bool {
        myself || !wholeCompanies.isEmpty || !users.isEmpty || !contacts.isEmpty
    }

    var summaryLine: String {
        var parts: [String] = []
        if myself { parts.append("You") }
        parts.append(contentsOf: wholeCompanies.map(\.name))
        parts.append(contentsOf: users.map(\.displayName))
        parts.append(contentsOf: contacts.map(\.name))
        if parts.isEmpty { return "—" }
        if parts.count <= 4 {
            return parts.joined(separator: ", ")
        }
        let head = parts.prefix(3).joined(separator: ", ")
        return "\(head) + \(parts.count - 3) more"
    }
}
