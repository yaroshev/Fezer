import SwiftUI

// MARK: - Company profile chrome FAB bridge

/// Signals + taps from `FloatingSearchAssistControlsRow` when the profile slot is replaced by the directory + FAB.
final class CompanyMembersFABBridge: ObservableObject {
    @Published var tapCount = 0
    @Published var longPressCount = 0

    func sendPlusTap() { tapCount += 1 }
    func sendPlusLongPress() { longPressCount += 1 }
}

private struct CompanyMembersFABBridgeKey: EnvironmentKey {
    static let defaultValue: CompanyMembersFABBridge? = nil
}

extension EnvironmentValues {
    var companyMembersFABBridge: CompanyMembersFABBridge? {
        get { self[CompanyMembersFABBridgeKey.self] }
        set { self[CompanyMembersFABBridgeKey.self] = newValue }
    }
}

private struct CompanyMembersFABBridgeListener: View {
    @ObservedObject var bridge: CompanyMembersFABBridge
    let onTap: () -> Void
    let onLongPress: () -> Void

    @State private var lastTap = 0
    @State private var lastLongPress = 0

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .onAppear {
                lastTap = bridge.tapCount
                lastLongPress = bridge.longPressCount
            }
            .onChange(of: bridge.tapCount) { _, new in
                guard new > lastTap else { return }
                lastTap = new
                onTap()
            }
            .onChange(of: bridge.longPressCount) { _, new in
                guard new > lastLongPress else { return }
                lastLongPress = new
                onLongPress()
            }
    }
}

// MARK: - Directory mode (company profile → Members / Clients / Contractors)

enum CompanyPeopleDirectory: Hashable {
    /// Org members, internal teams, and contacts not marked as clients (excludes partner-company rows).
    case members
    /// Contacts with `meta.is_client`.
    case clients
    /// Partner companies (`team` + `is_company`).
    case contractors
}

private enum CompanyMembersSectionKeys {
    static let unassigned = "Unassigned"
}

private struct EveryoneTreeVisibleRow: Identifiable {
    let id: String
    let member: CompanyMember
    let depth: Int
    let hasChildren: Bool
    let isExpanded: Bool
    let squadGapBefore: CGFloat
}

private struct ContactTrailItem: Identifiable {
    var id: String { entry.id }
    let entry: MemberEntry
    let topGap: CGFloat
}

// MARK: - Unified row

private enum MemberEntry: Identifiable {
    case member(CompanyMember)
    case contact(Obj)

    var id: String {
        switch self {
        case .member(let m): "m:\(m.id)"
        case .contact(let c): "c:\(c.id)"
        }
    }

    var displayName: String {
        switch self {
        case .member(let m): m.user.displayName
        case .contact(let c): c.name
        }
    }

    var subtitle: String {
        switch self {
        case .member(let m):
            [m.user.email, m.positionName].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: " · ")
        case .contact(let c):
            [c.contactRole, c.contactPhone].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: " · ")
        }
    }

    var groupKey: String {
        switch self {
        case .member: CompanyMembersSectionKeys.unassigned
        case .contact(let c): c.contactCompanyName ?? "Ungrouped"
        }
    }

    var sortName: String { displayName.lowercased() }

    var isMember: Bool { if case .member = self { return true }; return false }
    var isContact: Bool { if case .contact = self { return true }; return false }

    var phone: String? {
        switch self {
        case .member(let m): m.user.phoneNumber
        case .contact(let c): c.contactPhone
        }
    }
}

// MARK: - Organization mode

enum MembersOrganizationMode: String, CaseIterable {
    case company = "Company"
    case role = "Role"
    case all = "A–Z"

    var icon: String {
        switch self {
        case .company: "building.2"
        case .role: "person.badge.key"
        case .all: "textformat.abc"
        }
    }
}

// MARK: - View

struct CompanyMembersView<Header: View>: View {
    let company: Company
    /// Which slice of the org rolodex this screen shows (default: combined members view minus clients & subs).
    var directory: CompanyPeopleDirectory = .members
    var onMembersChanged: (() -> Void)?
    /// When true, omits push-style navigation title and adds bottom inset so the list clears parent chrome (e.g. company profile floating bar).
    var isEmbedded: Bool = false
    /// Extra space below the directory bottom bar when embedded above overlapping UI.
    var extraBottomInset: CGFloat = 0
    /// When set (e.g. company profile), toolbar + organize state live in the parent.
    var externalOrganizationMode: Binding<MembersOrganizationMode>?
    var externalShowArchived: Binding<Bool>?
    /// Parent sets to `true` to present `AddCompanyMemberSheet` (e.g. toolbar “Invite”).
    var inviteFromToolbar: Binding<Bool>?
    /// When embedded in a parent `ScrollView`, parent increments this on pull-to-refresh so this list reloads.
    var parentPullRefreshNonce: Int = 0
    @ViewBuilder private var header: () -> Header

    init(
        company: Company,
        directory: CompanyPeopleDirectory = .members,
        isEmbedded: Bool = false,
        extraBottomInset: CGFloat = 0,
        externalOrganizationMode: Binding<MembersOrganizationMode>? = nil,
        externalShowArchived: Binding<Bool>? = nil,
        inviteFromToolbar: Binding<Bool>? = nil,
        parentPullRefreshNonce: Int = 0,
        onMembersChanged: (() -> Void)? = nil,
        @ViewBuilder header: @escaping () -> Header
    ) {
        self.company = company
        self.directory = directory
        self.isEmbedded = isEmbedded
        self.extraBottomInset = extraBottomInset
        self.externalOrganizationMode = externalOrganizationMode
        self.externalShowArchived = externalShowArchived
        self.inviteFromToolbar = inviteFromToolbar
        self.parentPullRefreshNonce = parentPullRefreshNonce
        self.onMembersChanged = onMembersChanged
        self.header = header
    }

    @State private var members: [CompanyMember] = []
    @State private var contacts: [Obj] = []
    @State private var teamObjects: [Obj] = []
    @State private var isLoading = true
    @State private var searchText = ""
    @State private var organizationMode: MembersOrganizationMode = .company
    @State private var collapsedSections: Set<String> = []
    @State private var showArchived = false

    private var orgModeBinding: Binding<MembersOrganizationMode> {
        if let ext = externalOrganizationMode { return ext }
        return $organizationMode
    }

    private var resolvedOrganizationMode: MembersOrganizationMode {
        externalOrganizationMode?.wrappedValue ?? organizationMode
    }

    private var showArchivedBinding: Binding<Bool> {
        if let ext = externalShowArchived { return ext }
        return $showArchived
    }

    private var resolvedShowArchived: Bool {
        externalShowArchived?.wrappedValue ?? showArchived
    }

    @State private var addContactTrigger = false
    @State private var pendingContactIds: Set<UUID> = []
    @State private var pendingTeamIds: Set<UUID> = []
    @State private var scrollId: String?

    @State private var showAddMemberSheet = false
    @State private var showCreationMenu = false
    @State private var showNewContactSheet = false
    @State private var memberToAssignPosition: CompanyMember?
    @State private var memberToRemove: CompanyMember?
    @State private var contactToPermanentlyDelete: Obj?
    @State private var contactToArchive: Obj?
    @State private var contactSheetInvite: Obj?
    @State private var contactSheetReconcile: Obj?
    @State private var contactSheetAssignProject: Obj?
    @State private var memberRolesByUserId: [UUID: OrgRole] = [:]
    @State private var isRemovingMember = false
    @State private var error: String?
    @State private var isPlusPressed = false
    @State private var didPressHaptic = false
    @State private var didTriggerLongPress = false

    @State private var newContactCompanyPrefill = ""
    @State private var chainAboveMe: [CompanyMember] = []
    @State private var myDirectReports: [CompanyMember] = []
    @State private var reportingError: String?
    @State private var managerIdByUser: [UUID: UUID] = [:]
    /// User IDs shown as “active” on the org chart: currently only the signed-in user when this device has an open Plan / task timer on a task in `company`.
    @State private var clockedInUserIds: Set<UUID> = []
    /// When a member id is in this set, their direct reports are hidden in the Everyone tree.
    @State private var everyoneCollapsedBranches: Set<UUID> = []

    @ObservedObject private var permissions = PermissionEngine.shared
    @ObservedObject private var taskWorkSessionStore = TaskWorkSessionStore.shared
    @Environment(\.companyMembersFABBridge) private var companyMembersFABBridge

    private var canManageMembers: Bool {
        permissions.can(.orgManageMembers, in: .organization(id: company.id))
    }

    private var isOwner: Bool {
        permissions.isOwner(of: company.id)
    }

    private var currentUserId: UUID? {
        AuthManager.shared.currentUser?.id
    }

    private func canRemoveMember(_ member: CompanyMember) -> Bool {
        guard isOwner,
              let me = currentUserId,
              member.userId != me,
              let role = memberRolesByUserId[member.userId] else { return false }
        return role != .owner
    }

    // MARK: - Unified entries

    private var allEntries: [MemberEntry] {
        switch directory {
        case .members:
            // Contacts tied to contractor companies belong in the Contractors directory only.
            // Internal teams are listed in `membersDirectoryList`, not as rows here.
            let contactEntries = contacts
                .filter { !$0.isClientContact && !contactBelongsToSubcontractorCompany($0) }
                .map { MemberEntry.contact($0) }
            return members.map { MemberEntry.member($0) } + contactEntries
        case .clients:
            return contacts.filter { $0.isClientContact }.map { MemberEntry.contact($0) }
        case .contractors:
            // Contractor rows are built in `contractorSectionsDisplay` (company header + contacts).
            return []
        }
    }

    /// `team` objects marked as contractor / partner companies, sorted by name.
    private var contractorCompanyObjects: [Obj] {
        teamObjects
            .filter { $0.meta.bool("is_company") ?? false }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var subcontractorCompanyNameSet: Set<String> {
        Set(contractorCompanyObjects.map(\.name))
    }

    /// Same linkage as `contactsUnderContractorCompany` / `TeamObjectDetailView`: company name on the contact matches a contractor `Obj` name.
    private func contactBelongsToSubcontractorCompany(_ contact: Obj) -> Bool {
        guard let cn = contact.contactCompanyName, !cn.isEmpty else { return false }
        return subcontractorCompanyNameSet.contains(cn)
    }

    private func contactsUnderContractorCompany(_ companyObj: Obj) -> [Obj] {
        contacts.filter { $0.contactCompanyName == companyObj.name }
    }

    /// One section per contractor company; rows are contacts linked via `contactCompanyName` (same rule as `TeamObjectDetailView`).
    private var contractorSectionsDisplay: [(company: Obj, people: [Obj])] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base: [(Obj, [Obj])] = contractorCompanyObjects.map { co in
            let people = contactsUnderContractorCompany(co).sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            return (co, people)
        }
        guard !q.isEmpty else { return base }
        return base.compactMap { co, people in
            let companyMatches = co.name.lowercased().contains(q)
            let matchingPeople = people.filter { person in
                person.name.lowercased().contains(q)
                || (person.contactRole ?? "").lowercased().contains(q)
                || (person.contactPhone ?? "").contains(q)
            }
            if companyMatches {
                return (co, people)
            }
            if !matchingPeople.isEmpty {
                return (co, matchingPeople)
            }
            return nil
        }
    }

    private func contractorSectionKey(_ companyId: UUID) -> String {
        "contractor:\(companyId.uuidString)"
    }

    private var showsContractorsDirectoryList: Bool {
        directory == .contractors && !contractorCompanyObjects.isEmpty
    }

    private var showsContractorsEmptyState: Bool {
        directory == .contractors && !isLoading && contractorCompanyObjects.isEmpty
    }

    private var shouldShowDirectoryBottomBar: Bool {
        if directory == .contractors {
            return !contractorCompanyObjects.isEmpty || !isLoading
        }
        if directory == .members {
            return membersDirectoryHasAnyContent || !isLoading
        }
        return !allEntries.isEmpty || !isLoading
    }

    private var membersSearchQuery: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var unassignedMemberEntries: [MemberEntry] {
        let people = members.map { MemberEntry.member($0) }
        let unassignedContacts = contacts.filter { c in
            !c.isClientContact && !contactBelongsToSubcontractorCompany(c)
        }
        return people + unassignedContacts.map { .contact($0) }
    }

    private func entryMatchesMembersSearch(_ entry: MemberEntry) -> Bool {
        let q = membersSearchQuery
        if q.isEmpty { return true }
        return entry.displayName.lowercased().contains(q)
            || entry.subtitle.lowercased().contains(q)
            || (entry.phone ?? "").contains(q)
    }

    private var filteredUnassignedEntriesList: [MemberEntry] {
        let sorted = unassignedMemberEntries.sorted { $0.sortName < $1.sortName }
        guard !membersSearchQuery.isEmpty else { return sorted }
        return sorted.filter { entryMatchesMembersSearch($0) }
    }

    private var everyoneAllowedMemberIdsFromList: Set<UUID> {
        Set(filteredUnassignedEntriesList.compactMap { entry in
            if case .member(let m) = entry { return m.userId }
            return nil
        })
    }

    /// Members who have direct reports in the current Everyone list (used for Hide all / Show all).
    private var everyoneCollapseAllTargetIds: Set<UUID> {
        let allowed = everyoneAllowedMemberIdsFromList
        guard !allowed.isEmpty else { return [] }
        let children = everyoneReportingChildrenMap(allowed: allowed)
        return Set(children.filter { !$0.value.isEmpty }.map(\.key))
    }

    /// Every manager row in the tree is collapsed (nothing to expand left except tapping Show all).
    private var everyoneReportingTreeFullyCollapsed: Bool {
        !everyoneCollapseAllTargetIds.isEmpty
            && everyoneCollapseAllTargetIds.isSubset(of: everyoneCollapsedBranches)
    }

    private var membersDirectoryHasAnyContent: Bool {
        !members.isEmpty || !contacts.filter({ !$0.isClientContact && !contactBelongsToSubcontractorCompany($0) }).isEmpty
    }

    private var contractorsSearchHadNoMatches: Bool {
        directory == .contractors
        && !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        && !contractorCompanyObjects.isEmpty
        && contractorSectionsDisplay.isEmpty
    }

    private var shouldShowSpinnerInEmptyState: Bool {
        if !isLoading { return false }
        switch directory {
        case .members: return members.isEmpty && contacts.isEmpty && teamObjects.isEmpty
        case .clients: return contacts.isEmpty
        case .contractors: return teamObjects.isEmpty
        }
    }

    private var filteredEntries: [MemberEntry] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return allEntries }
        return allEntries.filter { entry in
            entry.displayName.lowercased().contains(q)
            || entry.subtitle.lowercased().contains(q)
            || entry.groupKey.lowercased().contains(q)
            || (entry.phone ?? "").contains(q)
        }
    }

    private var organizedGroups: [(key: String, icon: String, tint: Color, entries: [MemberEntry])] {
        let entries = filteredEntries.sorted { $0.sortName < $1.sortName }

        switch resolvedOrganizationMode {
        case .company:
            let dict = Dictionary(grouping: entries, by: \.groupKey)
            let keys = dict.keys.sorted { a, b in
                if a == CompanyMembersSectionKeys.unassigned { return true }
                if b == CompanyMembersSectionKeys.unassigned { return false }
                return a.localizedCaseInsensitiveCompare(b) == .orderedAscending
            }
            return keys.map { key in
                let icon: String
                let tint: Color
                switch key {
                case CompanyMembersSectionKeys.unassigned: icon = "person.2.fill"; tint = .blue
                case "Contractors": icon = "building.2.fill"; tint = .orange
                default:           icon = "building.2"; tint = .orange
                }
                return (key: key, icon: icon, tint: tint, entries: dict[key] ?? [])
            }

        case .role:
            let dict = Dictionary(grouping: entries) { entry -> String in
                switch entry {
                case .member(let m): m.positionName ?? "No position"
                case .contact(let c): c.contactRole ?? "No role"
                }
            }
            return dict
                .sorted { $0.key.localizedCaseInsensitiveCompare($1.key) == .orderedAscending }
                .map { (key: $0.key, icon: "person.badge.key", tint: .purple, entries: $0.value) }

        case .all:
            return [(key: "Everyone", icon: "person.3", tint: .blue, entries: entries)]
        }
    }

    // MARK: - Body

    private var directoryMain: some View {
        VStack(spacing: 0) {
            header()
            if isEmbedded {
                embeddedDirectoryBody
            } else {
                ZStack(alignment: .bottom) {
                    Group {
                        if shouldShowSpinnerInEmptyState {
                            ProgressView()
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else if showsContractorsEmptyState
                            || (directory == .members && !isLoading && !membersDirectoryHasAnyContent)
                            || (directory != .contractors && directory != .members && allEntries.isEmpty) {
                            emptyState
                        } else {
                            membersList
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if shouldShowDirectoryBottomBar {
                        bottomBar
                    }
                }
            }
        }
    }

    /// No nested `ScrollView` / flexible height: parent (`CompanyProfileView`) owns vertical scrolling.
    private var embeddedDirectoryBody: some View {
        Group {
            if shouldShowSpinnerInEmptyState {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 36)
            } else if showsContractorsEmptyState
                || (directory == .members && !isLoading && !membersDirectoryHasAnyContent)
                || (directory != .contractors && directory != .members && allEntries.isEmpty) {
                embeddedEmptyState
            } else {
                membersList
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var embeddedEmptyState: some View {
        emptyStateContent
            .frame(maxWidth: .infinity)
            .frame(minHeight: 240)
    }

    @ViewBuilder
    private var emptyStateContent: some View {
        let config: (icon: String, title: String, message: String, label: String) = {
            switch directory {
            case .members:
                return (
                    "person.2",
                    "No people yet",
                    "Tap + to add a contact, or use the menu to invite Fezer members.",
                    "Add Contact"
                )
            case .clients:
                return (
                    "person.text.rectangle",
                    "No clients yet",
                    "Add a client contact here, or open any contact and turn on “Client contact.”",
                    "Add Client"
                )
            case .contractors:
                return (
                    "building.2",
                    "No contractor companies",
                    "Tap + to add a contact, or hold to add a company.",
                    "Add Contact"
                )
            }
        }()
        OrgEmptyState(
            icon: config.icon,
            title: config.title,
            message: config.message,
            action: {
                switch directory {
                case .members, .clients, .contractors:
                    addContactTrigger = true
                }
            },
            actionLabel: config.label
        )
    }

    var body: some View {
        companyMembersAlertsLayer
    }

    private var companyMembersBaseLayer: some View {
        directoryMain
            .background(Color(.systemGroupedBackground))
            .modifier(EmbeddedNavigationTitleModifier(
                title: directoryNavigationTitle,
                isEmbedded: isEmbedded
            ))
            .toolbar { if !isEmbedded { toolbarContent } }
            .task { await loadAll() }
            .onChange(of: taskWorkSessionStore.activeTaskId) { _, _ in
                Task { await refreshClockInPresence() }
            }
            .onChange(of: taskWorkSessionStore.sessionStartedAt) { _, _ in
                Task { await refreshClockInPresence() }
            }
            .modifier(CompanyMembersPullToRefreshModifier(isEmbedded: isEmbedded) {
                await loadAll()
            })
            .onChange(of: parentPullRefreshNonce) { _, _ in
                guard isEmbedded else { return }
                Task { await loadAll() }
            }
            .onChange(of: resolvedShowArchived) { old, new in
                guard isEmbedded, externalShowArchived != nil, old != new else { return }
                Task { await loadContacts() }
            }
            .onChange(of: addContactTrigger) { _, triggered in
                guard triggered else { return }
                newContactCompanyPrefill = ""
                showNewContactSheet = true
                addContactTrigger = false
            }
    }

    private var companyMembersSheetsLayer: some View {
        companyMembersBaseLayer
            .sheet(isPresented: $showNewContactSheet) { newContactSheet }
            .sheet(isPresented: $showAddMemberSheet) { addMemberInviteSheet }
            .sheet(item: $memberToAssignPosition) { member in
                assignPositionSheet(member: member)
            }
            .sheet(item: $contactSheetInvite) { contact in
                InviteContactSheet(contact: contact, orgId: company.id) { _ in
                    Task {
                        await loadContacts()
                        onMembersChanged?()
                    }
                }
            }
            .sheet(item: $contactSheetReconcile) { contact in
                ReconcileContactSheet(contact: contact) { _ in
                    Task {
                        await loadContacts()
                        onMembersChanged?()
                    }
                }
            }
            .sheet(item: $contactSheetAssignProject) { contact in
                AssignContactToProjectSheet(contact: contact, orgId: company.id) {
                    Task {
                        await loadContacts()
                        onMembersChanged?()
                    }
                }
            }
    }

    private var companyMembersAlertsLayer: some View {
        companyMembersSheetsLayer
            .alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) { error = nil }
            } message: {
                if let error { Text(error) }
            }
            .alert("Reporting line", isPresented: Binding(get: { reportingError != nil }, set: { if !$0 { reportingError = nil } })) {
                Button("OK", role: .cancel) { reportingError = nil }
            } message: {
                if let reportingError { Text(reportingError) }
            }
            .alert("Remove from organization?", isPresented: Binding(
                get: { memberToRemove != nil },
                set: { if !$0 { memberToRemove = nil } }
            )) {
                Button("Cancel", role: .cancel) { memberToRemove = nil }
                Button("Remove", role: .destructive) {
                    guard let m = memberToRemove else { return }
                    memberToRemove = nil
                    Task { await removeMember(m) }
                }
            } message: {
                if let m = memberToRemove {
                    Text("\(m.user.displayName) will lose access to \(company.name).")
                }
            }
            .alert("Delete contact permanently?", isPresented: Binding(
                get: { contactToPermanentlyDelete != nil },
                set: { if !$0 { contactToPermanentlyDelete = nil } }
            )) {
                Button("Cancel", role: .cancel) { contactToPermanentlyDelete = nil }
                Button("Delete", role: .destructive) {
                    guard let c = contactToPermanentlyDelete else { return }
                    contactToPermanentlyDelete = nil
                    Task { await permanentlyDeleteContact(c) }
                }
            } message: {
                if let c = contactToPermanentlyDelete {
                    Text("\(c.name) will be removed for everyone in \(company.name). This cannot be undone.")
                }
            }
            .confirmationDialog("Archive Contact?", isPresented: Binding(
                get: { contactToArchive != nil },
                set: { if !$0 { contactToArchive = nil } }
            ), titleVisibility: .visible) {
                Button("Archive", role: .destructive) {
                    guard let c = contactToArchive else { return }
                    contactToArchive = nil
                    Task { await archiveContactFromList(c) }
                }
                Button("Cancel", role: .cancel) { contactToArchive = nil }
            } message: {
                if let c = contactToArchive {
                    Text("This will remove \(c.name) from all projects. You can view archived contacts later.")
                }
            }
            .confirmationDialog("Create", isPresented: $showCreationMenu, titleVisibility: .hidden) {
                creationMenuContent
            }
            .background {
                if isEmbedded, let bridge = companyMembersFABBridge {
                    CompanyMembersFABBridgeListener(
                        bridge: bridge,
                        onTap: { performDirectoryPlusTap() },
                        onLongPress: { performDirectoryPlusLongPress() }
                    )
                }
            }
            .background {
                if let bind = inviteFromToolbar {
                    Color.clear
                        .onChange(of: bind.wrappedValue) { _, new in
                            guard new else { return }
                            showAddMemberSheet = true
                            bind.wrappedValue = false
                        }
                }
            }
    }

    private var newContactSheet: some View {
        NewOrgContactSheet(
            orgId: company.id,
            markAsClient: directory == .clients,
            initialCompanyName: newContactCompanyPrefill,
            promoteToOrgMemberIfUserExists: directory == .members,
            lockCompanyField: directory == .contractors && !newContactCompanyPrefill.isEmpty,
            contractorCompanyNames: directory == .contractors
                ? contractorCompanyObjects.map(\.name).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
                : [],
            onCreated: { contact in
                newContactCompanyPrefill = ""
                showNewContactSheet = false
                Task {
                    await loadAll()
                    await MainActor.run {
                        scrollId = "c:\(contact.id)"
                        onMembersChanged?()
                    }
                }
            },
            onCancel: {
                newContactCompanyPrefill = ""
                showNewContactSheet = false
            }
        )
    }

    private var addMemberInviteSheet: some View {
        AddCompanyMemberSheet(company: company) {
            showAddMemberSheet = false
            Task { await loadAll() }
            onMembersChanged?()
        }
    }

    private func assignPositionSheet(member: CompanyMember) -> some View {
        AssignPositionSheet(
            company: company,
            member: member,
            onDismiss: {
                memberToAssignPosition = nil
                Task { await loadAll() }
                onMembersChanged?()
            }
        )
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                if directory != .members {
                    Picker("Organize by", selection: orgModeBinding) {
                        ForEach(MembersOrganizationMode.allCases, id: \.self) { mode in
                            Label(mode.rawValue, systemImage: mode.icon).tag(mode)
                        }
                    }
                }
                if directory != .contractors {
                    if directory != .members { Divider() }
                    Button {
                        showArchivedBinding.wrappedValue.toggle()
                        Task { await loadContacts() }
                    } label: {
                        Label(
                            showArchivedBinding.wrappedValue ? "Hide Archived" : "Show Archived",
                            systemImage: showArchivedBinding.wrappedValue ? "eye.slash" : "archivebox"
                        )
                    }
                }
            } label: {
                Image(systemName: "gearshape")
            }
        }
    }

    private var directoryNavigationTitle: String {
        switch directory {
        case .members: return "Members"
        case .clients: return "Clients"
        case .contractors: return "Contractors"
        }
    }

    private var searchFieldPlaceholder: String {
        switch directory {
        case .members: return "Search members…"
        case .clients: return "Search clients…"
        case .contractors: return "Search companies or people…"
        }
    }

    private var accessibilityHintForAddFab: String {
        switch directory {
        case .members: return "Tap to add a contact. Hold for more options."
        case .clients: return "Tap to add a client contact. Hold for more options."
        case .contractors: return "Tap to add a contact. Hold for more options."
        }
    }

    // MARK: - Empty

    private var emptyState: some View {
        emptyStateContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - List

    private var membersList: some View {
        Group {
            if isEmbedded {
                embeddedMembersList
            } else if directory == .contractors {
                contractorsMembersList
            } else if directory == .members {
                membersDirectoryList
            } else {
                standardMembersList
            }
        }
    }

    /// `List` + `scrollDisabled` inside a parent `ScrollView` collapses to zero height; use stack layout instead.
    private var embeddedMembersList: some View {
        Group {
            if directory == .contractors {
                embeddedContractorsMembersList
            } else if directory == .members {
                embeddedMembersDirectoryList
            } else {
                embeddedStandardMembersList
            }
        }
    }

    private var embeddedMembersDirectoryList: some View {
        VStack(spacing: 12) {
            if membersSearchQuery.isEmpty, currentUserId != nil,
               !chainAboveMe.isEmpty || !myDirectReports.isEmpty
               || members.contains(where: { $0.userId == currentUserId }) {
                myTeamStripContent
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
            }

            VStack(alignment: .leading, spacing: 0) {
                if membersSearchQuery.isEmpty, !everyoneCollapseAllTargetIds.isEmpty {
                    everyoneExpansionToolbarEmbedded
                }

                if filteredUnassignedEntriesList.isEmpty {
                    Text("No people yet. Invite members or add a contact.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                } else if !membersSearchQuery.isEmpty {
                    embeddedEnumeratedEntryRows(filteredUnassignedEntriesList)
                } else {
                    embeddedEveryoneTreeAndTrail
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            }

            Color.clear.frame(height: 28 + extraBottomInset)
        }
        .padding(.horizontal, 16)
    }

    private var embeddedStandardMembersList: some View {
        VStack(spacing: 12) {
            ForEach(organizedGroups, id: \.key) { group in
                VStack(alignment: .leading, spacing: 0) {
                    CollapsibleSectionHeader(
                        title: group.key,
                        count: group.entries.count,
                        systemImage: group.icon,
                        tint: group.tint,
                        isCollapsed: collapsedSections.contains(group.key),
                        onToggle: { toggleSection(group.key) }
                    )

                    if !collapsedSections.contains(group.key) {
                        embeddedEnumeratedEntryRows(group.entries)
                    }
                }
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                }
            }

            Color.clear.frame(height: 28 + extraBottomInset)
        }
        .padding(.horizontal, 16)
    }

    private var embeddedContractorsMembersList: some View {
        VStack(spacing: 12) {
            if contractorsSearchHadNoMatches {
                Text("No matching companies or people.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                    }
            } else {
                ForEach(contractorSectionsDisplay, id: \.company.id) { section in
                    embeddedContractorCompanyBlock(section)
                }
            }

            Color.clear.frame(height: 28 + extraBottomInset)
        }
        .padding(.horizontal, 16)
    }

    private func embeddedContractorCompanyBlock(_ section: (company: Obj, people: [Obj])) -> some View {
        let key = contractorSectionKey(section.company.id)
        return VStack(alignment: .leading, spacing: 0) {
            contractorCompanySectionHeader(section: section, sectionKey: key)
                .padding(.horizontal, 4)

            if !collapsedSections.contains(key) {
                if section.people.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("No people yet. Add one here with this company name, or open the company to manage it.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button {
                            newContactCompanyPrefill = section.company.name
                            showNewContactSheet = true
                        } label: {
                            Label("Add person", systemImage: "person.badge.plus")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 16)
                } else {
                    embeddedEnumeratedContactRows(section.people)
                }
            }
        }
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        }
    }

    private func embeddedEnumeratedEntryRows(_ entries: [MemberEntry]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                VStack(spacing: 0) {
                    entryRow(entry)
                    if idx < entries.count - 1 {
                        Divider().padding(.leading, 16)
                    }
                }
            }
        }
    }

    private func embeddedEnumeratedContactRows(_ people: [Obj]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(people.enumerated()), id: \.element.id) { idx, contact in
                VStack(spacing: 0) {
                    entryRow(.contact(contact))
                    if idx < people.count - 1 {
                        Divider().padding(.leading, 16)
                    }
                }
            }
        }
    }

    private var embeddedEveryoneTreeAndTrail: some View {
        VStack(spacing: 0) {
            embeddedEveryoneTreeRows
            embeddedEveryoneTrailRows
        }
    }

    private var embeddedEveryoneTreeRows: some View {
        let treeRows = everyoneTreeVisibleRows(from: filteredUnassignedEntriesList)
        return VStack(spacing: 0) {
            ForEach(Array(treeRows.enumerated()), id: \.element.id) { idx, row in
                VStack(spacing: 0) {
                    everyoneExpandableMemberRow(row)
                    if idx < treeRows.count - 1 {
                        Divider().padding(.leading, 8)
                    }
                }
            }
        }
    }

    private var embeddedEveryoneTrailRows: some View {
        let trailRows = everyoneContactTrailRows(from: filteredUnassignedEntriesList)
        return VStack(spacing: 0) {
            ForEach(Array(trailRows.enumerated()), id: \.element.id) { idx, item in
                VStack(spacing: 0) {
                    entryRow(item.entry, squadGapBefore: item.topGap)
                    if idx < trailRows.count - 1 {
                        Divider().padding(.leading, 16)
                    }
                }
            }
        }
    }

    private var everyoneExpansionToolbarEmbedded: some View {
        HStack {
            Spacer(minLength: 0)
            Button {
                withAnimation(.snappy(duration: 0.2)) {
                    if everyoneReportingTreeFullyCollapsed {
                        everyoneCollapsedBranches.removeAll()
                    } else {
                        everyoneCollapsedBranches = everyoneCollapseAllTargetIds
                    }
                }
            } label: {
                Text(everyoneReportingTreeFullyCollapsed ? "Show all" : "Hide all")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tint)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 20)
        .accessibilityHint(
            everyoneReportingTreeFullyCollapsed
                ? "Expands every reporting branch in the list."
                : "Collapses every reporting branch to squad leads only."
        )
    }

    private var membersDirectoryList: some View {
        List {
            if membersSearchQuery.isEmpty, currentUserId != nil,
               !chainAboveMe.isEmpty || !myDirectReports.isEmpty
               || members.contains(where: { $0.userId == currentUserId }) {
                myTeamHorizontalSection
            }

            Section {
                if membersSearchQuery.isEmpty, !everyoneCollapseAllTargetIds.isEmpty {
                    everyoneExpansionToolbar
                }

                if filteredUnassignedEntriesList.isEmpty {
                    Text("No people yet. Invite members or add a contact.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                } else if !membersSearchQuery.isEmpty {
                    ForEach(filteredUnassignedEntriesList) { entry in
                        entryRow(entry)
                    }
                } else {
                    ForEach(everyoneTreeVisibleRows(from: filteredUnassignedEntriesList)) { row in
                        everyoneExpandableMemberRow(row)
                    }
                    ForEach(everyoneContactTrailRows(from: filteredUnassignedEntriesList)) { item in
                        entryRow(item.entry, squadGapBefore: item.topGap)
                    }
                }
            }

            Color.clear.frame(height: (isEmbedded ? 28 : 80) + (isEmbedded ? extraBottomInset : 0))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.immediately)
    }

    private var myTeamHorizontalSection: some View {
        Section {
            myTeamStripContent
                .listRowBackground(Color(.systemGroupedBackground))
        }
    }

    private var myTeamStripContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("My team")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(chainAboveMe) { m in
                        myTeamAvatarCell(m, role: .chain)
                    }

                    if !chainAboveMe.isEmpty, members.contains(where: { $0.userId == currentUserId }) {
                        myTeamScrollDivider()
                    }

                    if let me = members.first(where: { $0.userId == currentUserId }) {
                        myTeamAvatarCell(me, role: .currentUser)
                    }

                    if !myDirectReports.isEmpty {
                        myTeamScrollDivider()
                    }

                    ForEach(myDirectReports) { m in
                        myTeamAvatarCell(m, role: .report)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .padding(.vertical, 4)
    }

    private enum MyTeamStripRole {
        case chain
        case currentUser
        case report
    }

    private func myTeamScrollDivider() -> some View {
        Rectangle()
            .fill(Color.secondary.opacity(0.35))
            .frame(width: 1, height: 44)
            .padding(.horizontal, 2)
    }

    private func myTeamShortName(_ displayName: String) -> String {
        let t = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let sp = t.firstIndex(of: " ") else { return t }
        return String(t[..<sp])
    }

    private func myTeamAvatarCell(_ member: CompanyMember, role: MyTeamStripRole) -> some View {
        let isMe = role == .currentUser
        let size: CGFloat = isMe ? 56 : 48
        let corner = size / 2
        return NavigationLink {
            CompanyMemberDetailView(member: member, company: company)
        } label: {
            VStack(spacing: 4) {
                memberAvatarMyTeamStrip(member, size: size, cornerRadius: corner, emphasizeSelf: isMe)
                Text(myTeamShortName(member.user.displayName))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: 76)
            }
        }
        .buttonStyle(.plain)
    }

    private func memberAvatarMyTeamStrip(
        _ member: CompanyMember,
        size: CGFloat,
        cornerRadius: CGFloat,
        emphasizeSelf: Bool
    ) -> some View {
        let active = memberAppearsActive(member)
        let dotSize = max(8, size * 0.26)
        return ZStack(alignment: .bottomTrailing) {
            AsyncImageView(url: member.user.fullAvatarUrl, size: size, cornerRadius: cornerRadius)
                .overlay {
                    Circle()
                        .strokeBorder(
                            active
                                ? Color.green
                                : (emphasizeSelf ? Color.blue.opacity(0.5) : Color.primary.opacity(0.1)),
                            lineWidth: active ? 3.5 : (emphasizeSelf ? 2.5 : 1)
                        )
                }
            if active {
                Circle()
                    .fill(Color.green)
                    .frame(width: dotSize, height: dotSize)
                    .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 2))
                    .offset(x: 2, y: 2)
            }
        }
    }

    private var everyoneExpansionToolbar: some View {
        HStack {
            Spacer(minLength: 0)
            Button {
                withAnimation(.snappy(duration: 0.2)) {
                    if everyoneReportingTreeFullyCollapsed {
                        everyoneCollapsedBranches.removeAll()
                    } else {
                        everyoneCollapsedBranches = everyoneCollapseAllTargetIds
                    }
                }
            } label: {
                Text(everyoneReportingTreeFullyCollapsed ? "Show all" : "Hide all")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tint)
        }
        .padding(.vertical, 6)
        .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
        .listRowSeparator(.hidden)
        .accessibilityHint(
            everyoneReportingTreeFullyCollapsed
                ? "Expands every reporting branch in the list."
                : "Collapses every reporting branch to squad leads only."
        )
    }

    @ViewBuilder
    private func everyoneExpandableMemberRow(_ row: EveryoneTreeVisibleRow) -> some View {
        let member = row.member
        HStack(alignment: .center, spacing: 6) {
            if row.hasChildren {
                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        if everyoneCollapsedBranches.contains(member.userId) {
                            everyoneCollapsedBranches.remove(member.userId)
                        } else {
                            everyoneCollapsedBranches.insert(member.userId)
                        }
                    }
                } label: {
                    Image(systemName: row.isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.tertiary)
                        .frame(width: 28, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                Color.clear.frame(width: 28, height: 36)
            }

            NavigationLink {
                CompanyMemberDetailView(member: member, company: company)
            } label: {
                memberRowContent(member, depth: 0, showManagerSubtitle: row.depth == 0)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .contextMenu {
                reportingContextMenu(member)
                if canManageMembers {
                    Button { memberToAssignPosition = member } label: {
                        Label("Assign Position", systemImage: "person.badge.key")
                    }
                }
                if canRemoveMember(member) {
                    Divider()
                    Button(role: .destructive) { memberToRemove = member } label: {
                        Label("Remove from Organization", systemImage: "person.fill.xmark")
                    }
                }
            }
        }
        .padding(.leading, CGFloat(row.depth) * 14)
        .padding(.top, row.squadGapBefore)
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            if canManageMembers {
                Button { memberToAssignPosition = member } label: {
                    Label("Position", systemImage: "person.badge.key")
                }
                .tint(.purple)
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            if canRemoveMember(member) {
                Button(role: .destructive) {
                    memberToRemove = member
                } label: {
                    Label("Remove", systemImage: "person.fill.xmark")
                }
            }
        }
    }

    @ViewBuilder
    private func memberAvatarWithPresence(_ member: CompanyMember, size: CGFloat, cornerRadius: CGFloat) -> some View {
        let dotSize = max(8, size * 0.28)
        ZStack(alignment: .bottomTrailing) {
            AsyncImageView(url: member.user.fullAvatarUrl, size: size, cornerRadius: cornerRadius)
            if memberAppearsActive(member) {
                Circle()
                    .fill(Color.green)
                    .frame(width: dotSize, height: dotSize)
                    .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 2))
                    .offset(x: 1, y: 1)
            }
        }
    }

    private var standardMembersList: some View {
        List {
            ForEach(organizedGroups, id: \.key) { group in
                Section {
                    CollapsibleSectionHeader(
                        title: group.key,
                        count: group.entries.count,
                        systemImage: group.icon,
                        tint: group.tint,
                        isCollapsed: collapsedSections.contains(group.key),
                        onToggle: { toggleSection(group.key) }
                    )

                    if !collapsedSections.contains(group.key) {
                        ForEach(group.entries) { entry in
                            entryRow(entry)
                        }
                    }
                }
            }

            Color.clear.frame(height: (isEmbedded ? 28 : 80) + (isEmbedded ? extraBottomInset : 0))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.immediately)
    }

    private var contractorsMembersList: some View {
        List {
            if contractorsSearchHadNoMatches {
                Section {
                    Text("No matching companies or people.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else {
                ForEach(contractorSectionsDisplay, id: \.company.id) { section in
                    contractorCompanySection(section)
                }
            }

            Color.clear.frame(height: (isEmbedded ? 28 : 80) + (isEmbedded ? extraBottomInset : 0))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.immediately)
    }

    @ViewBuilder
    private func contractorCompanySection(_ section: (company: Obj, people: [Obj])) -> some View {
        let key = contractorSectionKey(section.company.id)
        Section {
            contractorCompanySectionHeader(section: section, sectionKey: key)

            if !collapsedSections.contains(key) {
                if section.people.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("No people yet. Add one here with this company name, or open the company to manage it.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button {
                            newContactCompanyPrefill = section.company.name
                            showNewContactSheet = true
                        } label: {
                            Label("Add person", systemImage: "person.badge.plus")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(.vertical, 4)
                } else {
                    ForEach(section.people) { contact in
                        entryRow(.contact(contact))
                    }
                }
            }
        }
    }

    private func contractorCompanySectionHeader(section: (company: Obj, people: [Obj]), sectionKey: String) -> some View {
        CollapsibleSectionHeader(
            title: section.company.name,
            count: section.people.count,
            systemImage: "building.2.fill",
            tint: .orange,
            isCollapsed: collapsedSections.contains(sectionKey),
            onToggle: { toggleSection(sectionKey) },
            trailingAccessory: {
                Group {
                    if !pendingTeamIds.contains(section.company.id) {
                        NavigationLink {
                            TeamObjectDetailView(team: section.company, ownerOrgId: company.id) {
                                Task { await loadTeams() }
                            }
                        } label: {
                            Image(systemName: "info.circle")
                                .font(.system(size: 22, weight: .regular))
                                .foregroundStyle(.secondary)
                                .frame(width: 36, height: 36)
                                .contentShape(Rectangle())
                                .accessibilityLabel("Company details and rename")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        )
    }

    @ViewBuilder
    private func entryRow(
        _ entry: MemberEntry,
        depth: Int = 0,
        showManagerSubtitle: Bool = true,
        squadGapBefore: CGFloat = 0
    ) -> some View {
        switch entry {
        case .member(let member):
            NavigationLink {
                CompanyMemberDetailView(member: member, company: company)
            } label: {
                memberRowContent(member, depth: depth, showManagerSubtitle: showManagerSubtitle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .contextMenu {
                reportingContextMenu(member)
                if canManageMembers {
                    Button { memberToAssignPosition = member } label: {
                        Label("Assign Position", systemImage: "person.badge.key")
                    }
                }
                if canRemoveMember(member) {
                    Divider()
                    Button(role: .destructive) { memberToRemove = member } label: {
                        Label("Remove from Organization", systemImage: "person.fill.xmark")
                    }
                }
            }
            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                if canManageMembers {
                    Button { memberToAssignPosition = member } label: {
                        Label("Position", systemImage: "person.badge.key")
                    }
                    .tint(.purple)
                }
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                if canRemoveMember(member) {
                    Button(role: .destructive) {
                        memberToRemove = member
                    } label: {
                        Label("Remove", systemImage: "person.fill.xmark")
                    }
                }
            }
            .padding(.top, squadGapBefore)

        case .contact(let contact):
            let isPending = pendingContactIds.contains(contact.id)
            NavigationLink {
                ContactDetailView(contact: contact, ownerOrgId: company.id) {
                    Task { await loadContacts() }
                }
            } label: {
                contactRowContent(contact, isPending: isPending)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isPending)
            .contextMenu {
                contactContextMenu(contact, isPending: isPending)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                if contact.isArchived {
                    Button(role: .destructive) {
                        contactToPermanentlyDelete = contact
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
            .id("c:\(contact.id)")
            .padding(.top, squadGapBefore)
        }
    }

    @ViewBuilder
    private func contactContextMenu(_ contact: Obj, isPending: Bool) -> some View {
        if !isPending {
            if let phone = contact.contactPhone, !phone.isEmpty {
                Button {
                    callPhone(phone)
                } label: {
                    Label("Call", systemImage: "phone.fill")
                }
            }
            if let email = contact.contactEmail, !email.isEmpty {
                Button {
                    openMailto(email)
                } label: {
                    Label("Email", systemImage: "envelope.fill")
                }
            }
            Button {
                contactSheetAssignProject = contact
            } label: {
                Label("Assign to Project", systemImage: "hammer.fill")
            }
            if contact.linkedUserId == nil {
                Button {
                    contactSheetInvite = contact
                } label: {
                    Label("Invite to Fezer", systemImage: "envelope.badge.plus")
                }
                Button {
                    contactSheetReconcile = contact
                } label: {
                    Label("Link Existing User", systemImage: "person.badge.key")
                }
            }
            if !contact.isArchived {
                contactReportingContextMenu(contact)
                Button(role: .destructive) {
                    contactToArchive = contact
                } label: {
                    Label("Archive Contact", systemImage: "archivebox")
                }
            }
        }
        if contact.isArchived {
            Button(role: .destructive) {
                contactToPermanentlyDelete = contact
            } label: {
                Label("Delete permanently", systemImage: "trash")
            }
        }
    }

    /// Reporting lines use `reports_to` edges; subject/target may be member user ids or contact object ids.
    @ViewBuilder
    private func contactReportingContextMenu(_ contact: Obj) -> some View {
        if contact.linkedUserId == nil, let me = currentUserId {
            if canManageMembers {
                Button {
                    Task { await applyReportingLine(subordinateId: contact.id, managerId: me) }
                } label: {
                    Label("They report to you", systemImage: "arrow.down.person.fill")
                }
            }
            Button {
                Task { await applyReportingLine(subordinateId: me, managerId: contact.id) }
            } label: {
                Label("You report to them", systemImage: "arrow.up.person.fill")
            }
            if managerIdByUser[contact.id] != nil, canManageMembers {
                Button(role: .destructive) {
                    Task { await applyReportingLine(subordinateId: contact.id, managerId: nil) }
                } label: {
                    Label("Clear their manager", systemImage: "link.badge.minus")
                }
            }
            if managerIdByUser[me] == contact.id {
                Button(role: .destructive) {
                    Task { await applyReportingLine(subordinateId: me, managerId: nil) }
                } label: {
                    Label("Clear your manager", systemImage: "link.badge.minus")
                }
            }
        }
    }

    @ViewBuilder
    private func reportingContextMenu(_ member: CompanyMember) -> some View {
        if canEditReportingLine(for: member), let me = currentUserId {
            if member.userId != me {
                Button {
                    Task { await applyReportingLine(subordinateId: member.userId, managerId: me) }
                } label: {
                    Label("They report to you", systemImage: "arrow.down.person.fill")
                }
                Button {
                    Task { await applyReportingLine(subordinateId: me, managerId: member.userId) }
                } label: {
                    Label("You report to them", systemImage: "arrow.up.person.fill")
                }
            }
            if managerIdByUser[member.userId] != nil {
                Button(role: .destructive) {
                    Task { await applyReportingLine(subordinateId: member.userId, managerId: nil) }
                } label: {
                    Label(
                        member.userId == me ? "Clear your manager" : "Clear their manager",
                        systemImage: "link.badge.minus"
                    )
                }
            }
        }
    }

    private func canEditReportingLine(for member: CompanyMember) -> Bool {
        guard let me = currentUserId else { return false }
        if member.userId == me { return true }
        return canManageMembers
    }

    private func applyReportingLine(subordinateId: UUID, managerId: UUID?) async {
        guard let createdBy = AuthManager.shared.currentUser?.id else { return }
        do {
            try await Store.shared.setReportsTo(
                subordinateId: subordinateId,
                managerId: managerId,
                orgId: company.id,
                createdBy: createdBy
            )
            await refreshReportingEdges()
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } catch {
            reportingError = error.localizedDescription
        }
    }

    private func refreshReportingEdges() async {
        do {
            let edges = try await Store.shared.edges(orgId: company.id, predicate: .reportsTo, activeOnly: true)
            var m: [UUID: UUID] = [:]
            for e in edges { m[e.subjectId] = e.targetId }
            await MainActor.run {
                managerIdByUser = m
                recomputeHierarchyFromCache()
            }
        } catch {
            await MainActor.run {
                managerIdByUser = [:]
                recomputeHierarchyFromCache()
            }
        }
    }

    private func recomputeHierarchyFromCache() {
        guard let me = currentUserId else {
            chainAboveMe = []
            myDirectReports = []
            return
        }
        var upward: [CompanyMember] = []
        var walk: UUID? = managerIdByUser[me]
        var seen = Set<UUID>()
        while let uid = walk, seen.insert(uid).inserted {
            guard let mbr = members.first(where: { $0.userId == uid }) else { break }
            upward.append(mbr)
            walk = managerIdByUser[uid]
        }
        chainAboveMe = upward.reversed()
        myDirectReports = members
            .filter { managerIdByUser[$0.userId] == me }
            .sorted { $0.user.displayName.localizedCaseInsensitiveCompare($1.user.displayName) == .orderedAscending }
    }

    private func memberDisplayName(for userId: UUID) -> String {
        members.first { $0.userId == userId }?.user.displayName ?? ""
    }

    /// Resolves `reports_to` target id to a member or contact name (managers can be non-user contacts).
    private func reportingEntityDisplayName(for id: UUID) -> String {
        if let m = members.first(where: { $0.userId == id }) { return m.user.displayName }
        if let c = contacts.first(where: { $0.id == id }) { return c.name }
        return "Someone"
    }

    private func everyoneReportingChildrenMap(allowed: Set<UUID>) -> [UUID: [UUID]] {
        let memberIds = Set(members.map(\.userId))
        var children: [UUID: [UUID]] = [:]
        for m in members where allowed.contains(m.userId) {
            let uid = m.userId
            if let mgr = managerIdByUser[uid], memberIds.contains(mgr), allowed.contains(mgr) {
                children[mgr, default: []].append(uid)
            }
        }
        for key in children.keys {
            children[key]?.sort {
                memberDisplayName(for: $0).localizedCaseInsensitiveCompare(memberDisplayName(for: $1)) == .orderedAscending
            }
        }
        return children
    }

    private func everyoneReportingRoots(allowed: Set<UUID>) -> [UUID] {
        let memberIds = Set(members.map(\.userId))
        var roots: [UUID] = []
        for uid in allowed {
            if let p = managerIdByUser[uid], memberIds.contains(p), allowed.contains(p) { continue }
            roots.append(uid)
        }
        roots.sort {
            memberDisplayName(for: $0).localizedCaseInsensitiveCompare(memberDisplayName(for: $1)) == .orderedAscending
        }
        return roots
    }

    private func everyoneTreeVisibleRows(from entries: [MemberEntry]) -> [EveryoneTreeVisibleRow] {
        let memberPairs = entries.compactMap { entry -> (UUID, MemberEntry)? in
            if case .member(let m) = entry { return (m.userId, entry) }
            return nil
        }
        let allowed = Set(memberPairs.map(\.0))
        guard !allowed.isEmpty else { return [] }

        let children = everyoneReportingChildrenMap(allowed: allowed)
        let roots = everyoneReportingRoots(allowed: allowed)

        var rows: [EveryoneTreeVisibleRow] = []
        var listedInVisibleTree = Set<UUID>()

        /// Full subtree under org roots (ignores collapse). Prevents “Hide all” from re-listing
        /// every report as a fake top-level row because they weren’t visited under a folded parent.
        var reachableFromForestRoots = Set<UUID>()
        func markReachableFromRoots(_ uid: UUID) {
            guard allowed.contains(uid), reachableFromForestRoots.insert(uid).inserted else { return }
            for c in children[uid] ?? [] {
                markReachableFromRoots(c)
            }
        }
        if !roots.isEmpty {
            for r in roots {
                markReachableFromRoots(r)
            }
        }

        func visit(_ uid: UUID, depth: Int, isSquadRoot: Bool, isFirstSquad: Bool) {
            guard allowed.contains(uid), listedInVisibleTree.insert(uid).inserted,
                  let m = members.first(where: { $0.userId == uid }) else { return }
            let kids = children[uid] ?? []
            let hasKids = !kids.isEmpty
            let expanded = !everyoneCollapsedBranches.contains(uid)
            let gap: CGFloat = isSquadRoot && !isFirstSquad ? 14 : 0
            rows.append(EveryoneTreeVisibleRow(
                id: "m:\(m.id)",
                member: m,
                depth: depth,
                hasChildren: hasKids,
                isExpanded: expanded,
                squadGapBefore: gap
            ))
            guard hasKids, expanded else { return }
            for c in kids {
                visit(c, depth: depth + 1, isSquadRoot: false, isFirstSquad: isFirstSquad)
            }
        }

        let nameSort: (UUID, UUID) -> Bool = {
            memberDisplayName(for: $0).localizedCaseInsensitiveCompare(memberDisplayName(for: $1)) == .orderedAscending
        }

        var firstSquad = true
        if roots.isEmpty {
            for uid in allowed.sorted(by: nameSort) {
                guard !listedInVisibleTree.contains(uid) else { continue }
                visit(uid, depth: 0, isSquadRoot: true, isFirstSquad: firstSquad)
                firstSquad = false
            }
        } else {
            for r in roots {
                visit(r, depth: 0, isSquadRoot: true, isFirstSquad: firstSquad)
                firstSquad = false
            }
            for uid in allowed.subtracting(reachableFromForestRoots).sorted(by: nameSort) {
                guard !listedInVisibleTree.contains(uid) else { continue }
                visit(uid, depth: 0, isSquadRoot: true, isFirstSquad: firstSquad)
                firstSquad = false
            }
        }

        return rows
    }

    private func everyoneContactTrailRows(from entries: [MemberEntry]) -> [ContactTrailItem] {
        let sorted = entries.filter(\.isContact).sorted { $0.sortName < $1.sortName }
        let hasMembers = entries.contains { entry in
            if case .member = entry { return true }
            return false
        }
        let topGap: CGFloat = hasMembers ? 14 : 0
        return sorted.enumerated().map { idx, entry in
            ContactTrailItem(entry: entry, topGap: idx == 0 ? topGap : 0)
        }
    }

    private func memberRowContent(_ member: CompanyMember, depth: Int = 0, showManagerSubtitle: Bool = true) -> some View {
        let mgrLine: String? = {
            guard showManagerSubtitle,
                  let mid = managerIdByUser[member.userId]
            else { return nil }
            return "Reports to \(reportingEntityDisplayName(for: mid))"
        }()
        return HStack(spacing: 12) {
            memberAvatarWithPresence(member, size: 40, cornerRadius: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(member.user.displayName)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                HStack(spacing: 4) {
                    Text(member.user.email)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let pos = member.positionName, !pos.isEmpty {
                        Text("·")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                        Text(pos)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                if let mgrLine {
                    Text(mgrLine)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer()
        }
        .padding(.leading, CGFloat(depth) * 14)
        .padding(.vertical, 4)
    }

    private func contactRowContent(_ contact: Obj, isPending: Bool) -> some View {
        HStack(spacing: 12) {
            contactAvatar(contact)
                .opacity(isPending ? 0.5 : 1)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(contact.name)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(isPending ? .secondary : .primary)
                    if contact.linkedUserId != nil {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.caption2)
                            .foregroundStyle(.green)
                    }
                }
                let sub = [contact.contactRole, contact.contactPhone]
                    .compactMap { $0?.isEmpty == false ? $0 : nil }
                    .joined(separator: " · ")
                if !sub.isEmpty {
                    Text(sub)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let mgrId = managerIdByUser[contact.id] {
                    Text("Reports to \(reportingEntityDisplayName(for: mgrId))")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer()

            if isPending {
                ProgressView().controlSize(.small)
            } else if let phone = contact.contactPhone, !phone.isEmpty {
                Button { callPhone(phone) } label: {
                    Image(systemName: "phone.fill")
                        .font(.caption2)
                        .foregroundStyle(.green)
                        .padding(6)
                        .background(Color.green.opacity(0.1))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }

    private func contactAvatar(_ contact: Obj) -> some View {
        let initials = contact.name
            .split(separator: " ")
            .prefix(2)
            .compactMap { $0.first.map(String.init) }
            .joined()
        let seed = contact.contactCompanyName ?? contact.name
        let colors: [Color] = [.blue, .purple, .orange, .teal, .pink, .indigo, .mint, .cyan]
        let color = colors[abs(seed.hashValue) % colors.count]

        return Circle()
            .fill(color.opacity(0.15))
            .frame(width: 40, height: 40)
            .overlay {
                Text(initials.isEmpty ? "?" : initials)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color)
            }
    }

    @ViewBuilder
    private var creationMenuContent: some View {
        switch directory {
        case .members:
            Button { showNewContactSheet = true } label: {
                Label("New Contact", systemImage: "person.badge.plus")
            }
            Button { Task { await quickCreateCompany() } } label: {
                Label("New Company", systemImage: "building.2")
            }
            Divider()
            Button { showAddMemberSheet = true } label: {
                Label("Invite Fezer Member", systemImage: "envelope.badge.plus")
            }
        case .clients:
            Button { showNewContactSheet = true } label: {
                Label("New Client Contact", systemImage: "person.badge.plus")
            }
        case .contractors:
            Button { Task { await quickCreateCompany() } } label: {
                Label("New Company", systemImage: "building.2")
            }
            Button {
                newContactCompanyPrefill = ""
                showNewContactSheet = true
            } label: {
                Label("Add Contact", systemImage: "person.badge.plus")
            }
        }
        Button("Cancel", role: .cancel) {}
    }

    private func performDirectoryPlusTap() {
        switch directory {
        case .members, .clients, .contractors:
            addContactTrigger = true
        }
    }

    private func performDirectoryPlusLongPress() {
        showCreationMenu = true
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                floatingSearchPill
                    .frame(maxWidth: 360)
                    .layoutPriority(1)
                addFAB
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 8 + (isEmbedded ? extraBottomInset : 0))
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea(edges: .bottom))
    }

    private var floatingSearchPill: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.secondary)
            TextField(searchFieldPlaceholder, text: $searchText)
                .font(.system(size: 16, weight: .medium))
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .background(Capsule(style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        .overlay(Capsule(style: .continuous).stroke(Color(.separator).opacity(0.6), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
    }

    private var addFAB: some View {
        Image(systemName: "plus")
            .font(.system(size: 22, weight: .bold))
            .foregroundColor(.white)
            .frame(width: 56, height: 56)
            .background(Color.blue)
            .clipShape(Circle())
            .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 6)
            .scaleEffect(isPlusPressed ? 0.92 : 1)
            .animation(.snappy(duration: 0.18), value: isPlusPressed)
            .contentShape(Circle())
            .onTapGesture {
                if didTriggerLongPress { didTriggerLongPress = false; return }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                switch directory {
                case .members, .clients, .contractors:
                    addContactTrigger = true
                }
            }
            .onLongPressGesture(
                minimumDuration: 0.35,
                maximumDistance: 80,
                pressing: { pressing in
                    isPlusPressed = pressing
                    if pressing, !didPressHaptic {
                        didPressHaptic = true
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                    if !pressing { didPressHaptic = false }
                },
                perform: {
                    didTriggerLongPress = true
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    showCreationMenu = true
                }
            )
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("Add")
            .accessibilityHint(accessibilityHintForAddFab)
    }

    // MARK: - Section Toggle

    private func toggleSection(_ key: String) {
        withAnimation(.snappy(duration: 0.25)) {
            if collapsedSections.contains(key) {
                collapsedSections.remove(key)
            } else {
                collapsedSections.insert(key)
            }
        }
    }

    // MARK: - Quick Create Contact

    private func removeMember(_ member: CompanyMember) async {
        guard !isRemovingMember else { return }
        isRemovingMember = true
        defer { isRemovingMember = false }
        do {
            try await CompanySupabaseService.shared.removeMember(companyId: company.id, userId: member.userId)
            await MainActor.run {
                members.removeAll { $0.userId == member.userId }
                memberRolesByUserId[member.userId] = nil
                onMembersChanged?()
            }
        } catch {
            await MainActor.run {
                self.error = error.localizedDescription
            }
        }
    }

    private func permanentlyDeleteContact(_ contact: Obj) async {
        do {
            try await Store.shared.delete(objectId: contact.id)
            await MainActor.run {
                contacts.removeAll { $0.id == contact.id }
                onMembersChanged?()
            }
        } catch {
            await MainActor.run {
                self.error = error.localizedDescription
            }
        }
    }

    private func archiveContactFromList(_ contact: Obj) async {
        do {
            try await Store.shared.archiveContact(contact.id)
            await MainActor.run {
                onMembersChanged?()
            }
            await loadContacts()
        } catch {
            await MainActor.run {
                self.error = error.localizedDescription
            }
        }
    }

    private func quickCreateCompany() async {
        let orgId = company.id
        let placeholderId = UUID()
        let optimistic = Obj(
            id: placeholderId, orgId: orgId, type: .team, name: "New Company",
            meta: ["is_company": .bool(true)]
        )

        await MainActor.run {
            withAnimation(.snappy(duration: 0.35)) {
                teamObjects.insert(optimistic, at: 0)
                pendingTeamIds.insert(placeholderId)
                scrollId = "t:\(placeholderId)"
            }
        }

        do {
            try await Store.shared.insert(optimistic)
            await MainActor.run {
                _ = withAnimation(.snappy(duration: 0.25)) {
                    pendingTeamIds.remove(placeholderId)
                }
                if directory == .contractors {
                    newContactCompanyPrefill = optimistic.name
                    showNewContactSheet = true
                }
            }
        } catch {
            await MainActor.run {
                withAnimation(.snappy(duration: 0.25)) {
                    teamObjects.removeAll { $0.id == placeholderId }
                    pendingTeamIds.remove(placeholderId)
                    self.error = "Failed to create company: \(error.localizedDescription)"
                }
            }
        }
    }

    // MARK: - Helpers

    private func callPhone(_ number: String) {
        let cleaned = number.replacingOccurrences(of: "[^0-9+]", with: "", options: .regularExpression)
        guard let url = URL(string: "tel://\(cleaned)") else { return }
        UIApplication.shared.open(url)
    }

    private func openMailto(_ email: String) {
        guard let url = URL(string: "mailto:\(email)") else { return }
        UIApplication.shared.open(url)
    }

    // MARK: - Data

    private func loadAll() async {
        let showSpinner = members.isEmpty && contacts.isEmpty && teamObjects.isEmpty
        if showSpinner { isLoading = true }
        async let m: () = loadMembers()
        async let c: () = loadContacts()
        async let t: () = loadTeams()
        _ = await (m, c, t)
        await refreshReportingEdges()
        await refreshClockInPresence()
        if showSpinner { isLoading = false }
    }

    private func memberAppearsActive(_ member: CompanyMember) -> Bool {
        clockedInUserIds.contains(member.userId)
    }

    private func refreshClockInPresence() async {
        let localPlanActive = await localUserHasOpenPlanTaskSessionInOrg(company.id)
        await MainActor.run {
            var ids = Set<UUID>()
            if localPlanActive, let me = currentUserId {
                ids.insert(me)
            }
            clockedInUserIds = ids
        }
    }

    /// Plan / Home orb timer uses `TaskWorkSessionStore`.
    private func localUserHasOpenPlanTaskSessionInOrg(_ orgId: UUID) async -> Bool {
        let snapshot = await MainActor.run {
            (
                userId: AuthManager.shared.currentUser?.id,
                taskId: TaskWorkSessionStore.shared.activeTaskId,
                sessionUserId: TaskWorkSessionStore.shared.activeSessionUserId,
                startedAt: TaskWorkSessionStore.shared.sessionStartedAt
            )
        }
        guard let me = snapshot.userId,
              snapshot.startedAt != nil,
              snapshot.sessionUserId == me,
              let taskId = snapshot.taskId
        else { return false }
        guard let obj = try? await Store.shared.object(id: taskId) else { return false }
        return obj.orgId == orgId
    }

    private func loadMembers() async {
        do {
            let rows = try await Store.shared.members(orgId: company.id)
                .sorted { $0.joinedAt < $1.joinedAt }
            memberRolesByUserId = Dictionary(uniqueKeysWithValues: rows.map { ($0.userId, $0.role) })
            var result: [CompanyMember] = []
            for m in rows {
                if let user = try await Store.shared.lookupUser(m.userId) {
                    result.append(CompanyMember(id: user.id, user: user, positionId: nil, positionName: nil))
                }
            }
            members = result
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func loadContacts() async {
        do {
            if resolvedShowArchived {
                contacts = try await Store.shared.objects(type: .contact, excludeArchived: false, limit: 500)
                    .filter { $0.orgId == company.id }
            } else {
                contacts = try await Store.shared.contacts(orgId: company.id)
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func loadTeams() async {
        do {
            teamObjects = try await Store.shared.objects(type: .team, limit: 500)
                .filter { $0.orgId == company.id }
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct EmbeddedNavigationTitleModifier: ViewModifier {
    let title: String
    let isEmbedded: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isEmbedded {
            content
        } else {
            content
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct CompanyMembersPullToRefreshModifier: ViewModifier {
    let isEmbedded: Bool
    let load: () async -> Void

    func body(content: Content) -> some View {
        if isEmbedded {
            content
        } else {
            content.refreshable { await load() }
        }
    }
}

extension CompanyMembersView where Header == EmptyView {
    init(
        company: Company,
        directory: CompanyPeopleDirectory = .members,
        isEmbedded: Bool = false,
        extraBottomInset: CGFloat = 0,
        externalOrganizationMode: Binding<MembersOrganizationMode>? = nil,
        externalShowArchived: Binding<Bool>? = nil,
        inviteFromToolbar: Binding<Bool>? = nil,
        parentPullRefreshNonce: Int = 0,
        onMembersChanged: (() -> Void)? = nil
    ) {
        self.init(
            company: company,
            directory: directory,
            isEmbedded: isEmbedded,
            extraBottomInset: extraBottomInset,
            externalOrganizationMode: externalOrganizationMode,
            externalShowArchived: externalShowArchived,
            inviteFromToolbar: inviteFromToolbar,
            parentPullRefreshNonce: parentPullRefreshNonce,
            onMembersChanged: onMembersChanged,
            header: { EmptyView() }
        )
    }
}

// MARK: - Add Company Member Sheet

private struct AddCompanyMemberSheet: View {
    let company: Company
    var onDismiss: () -> Void

    @State private var searchText = ""
    @State private var searchResults: [User] = []
    @State private var memberIds: Set<UUID> = []
    @State private var isSearching = false
    @State private var addingUserId: UUID?
    @State private var error: String?
    @State private var showingInviteSheet = false
    @State private var addedCount = 0
    @Environment(\.dismiss) private var dismiss

    private var filteredResults: [User] {
        searchResults.filter { !memberIds.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                OrgSearchBar(text: $searchText, placeholder: "Search by name or email…")
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                if searchText.count < 2 {
                    searchPromptView
                } else if isSearching {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if filteredResults.isEmpty {
                    emptyResultsView
                } else {
                    userResultsList
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Add Member")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        if addedCount > 0 { onDismiss() }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingInviteSheet = true
                    } label: {
                        Label("Invite by email", systemImage: "envelope.badge")
                    }
                }
            }
            .task(id: searchText) {
                await performSearch()
            }
            .task {
                await loadMemberIds()
            }
            .sheet(isPresented: $showingInviteSheet) {
                CompanyInviteSheet(company: company)
            }
            .alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) { error = nil }
            } message: {
                if let error { Text(error) }
            }
        }
    }

    private var searchPromptView: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.crop.circle.badge.plus")
                .font(.system(size: 48))
                .foregroundStyle(.tertiary)
            Text("Type 2+ characters to find people")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("Anyone with a Fezer account will appear here")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyResultsView: some View {
        VStack(spacing: 12) {
            Image(systemName: searchResults.isEmpty ? "magnifyingglass" : "checkmark.circle")
                .font(.system(size: 40))
                .foregroundStyle(.tertiary)
            Text(searchResults.isEmpty ? "No results" : "All matches already in company")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if !searchResults.isEmpty {
                Button("Invite by email instead") {
                    showingInviteSheet = true
                }
                .font(.subheadline.weight(.medium))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var userResultsList: some View {
        List {
            ForEach(filteredResults, id: \.id) { user in
                Button {
                    Task { await addUser(user) }
                } label: {
                    HStack(spacing: 12) {
                        AsyncImageView(url: user.fullAvatarUrl, size: 44, cornerRadius: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(user.displayName)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                            Text(user.email)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if addingUserId == user.id {
                            ProgressView().scaleEffect(0.8)
                        } else {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.blue)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
                .disabled(addingUserId != nil)
            }
        }
        .listStyle(.insetGrouped)
    }

    private func loadMemberIds() async {
        do {
            let members = try await CompanySupabaseService.shared.fetchMembers(companyId: company.id)
            memberIds = Set(members.map(\.userId))
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func performSearch() async {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else {
            searchResults = []
            return
        }
        try? await Task.sleep(nanoseconds: 250_000_000)
        guard searchText.trimmingCharacters(in: .whitespacesAndNewlines) == q else { return }
        isSearching = true
        searchResults = []
        let people = await SearchService.shared.searchPeople(query: q, limit: 25)
        searchResults = people
        isSearching = false
    }

    private func addUser(_ user: User) async {
        addingUserId = user.id
        error = nil
        do {
            try await CompanySupabaseService.shared.addMember(companyId: company.id, user: user, positionId: nil)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            addedCount += 1
            memberIds.insert(user.id)
            searchResults.removeAll { $0.id == user.id }
        } catch {
            self.error = error.localizedDescription
        }
        addingUserId = nil
    }
}

// MARK: - Assign Position Sheet

private struct AssignPositionSheet: View {
    let company: Company
    let member: CompanyMember
    var onDismiss: () -> Void

    @State private var positions: [Position] = []
    @State private var selectedPositionId: UUID?
    @State private var isLoading = true
    @State private var isSaving = false
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            mainContent
                .navigationTitle("Assign Position")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbarContent }
                .task { await loadPositions() }
                .onAppear { selectedPositionId = member.positionId }
                .alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                    Button("OK", role: .cancel) { error = nil }
                } message: {
                    if let error { Text(error) }
                }
        }
    }

    @ViewBuilder
    private var mainContent: some View {
        if isLoading {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List {
                memberSection
                positionSection
            }
            .listStyle(.insetGrouped)
        }
    }

    private var memberSection: some View {
        Section {
            HStack(spacing: 12) {
                AsyncImageView(url: member.user.fullAvatarUrl, size: 44, cornerRadius: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(member.user.displayName)
                        .font(.headline)
                    Text(member.user.email)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder
    private var positionSection: some View {
        Section {
            Button("No position") {
                selectedPositionId = nil
            }
            .foregroundStyle(selectedPositionId == nil ? Color.accentColor : .primary)

            ForEach(positions) { pos in
                positionRow(pos)
            }
        } header: {
            Text("Position")
        }
    }

    private func positionRow(_ pos: Position) -> some View {
        let isSelected = selectedPositionId == pos.id
        return Button {
            selectedPositionId = pos.id
        } label: {
            HStack {
                Text(pos.name)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                }
            }
        }
        .foregroundStyle(.primary)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") {
                onDismiss()
                dismiss()
            }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save") {
                Task { await save() }
            }
            .fontWeight(.semibold)
            .disabled(isSaving)
        }
    }

    private func loadPositions() async {
        isLoading = true
        do {
            positions = try await PositionService.shared.fetchPositions(companyId: company.id)
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }

    private func save() async {
        guard selectedPositionId != member.positionId else {
            onDismiss()
            dismiss()
            return
        }
        isSaving = true
        error = nil
        do {
            try await CompanySupabaseService.shared.updateMemberPosition(companyId: company.id, userId: member.userId, positionId: selectedPositionId)
            onDismiss()
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
        isSaving = false
    }
}
