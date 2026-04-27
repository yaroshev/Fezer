import SwiftUI

/// Picker for **where it is happening**: company → project → locations (tile grid + footer back, same pattern as **who**).
struct PlanWhereInvolvedCarousel: View {
    @ObservedObject var navHolder: WhereInvolvedNavHolder
    @ObservedObject private var profileStore = ProfileContextStore.shared

    var wizardStepReady: Binding<Bool>? = nil
    var onPickConfirmed: (([Obj]?) -> Void)? = nil

    private let tint = Color(hex: "1D9E75")

    private var workspaceCompany: Company? {
        profileStore.umbrellaWorkspaceCompany
    }

    private let cardH: CGFloat = 80
    private let cardPadding: CGFloat = 6
    private let cardCornerRadius: CGFloat = 12

    @State private var companies: [Company] = []
    @State private var selectedSitesById: [UUID: Obj] = [:]
    @State private var isLoadingCompanies = false
    @State private var isLoadingLevel = false
    @State private var loadError: String?

    private var selectionSyncKey: String {
        selectedSitesById.keys.map(\.uuidString).sorted().joined(separator: ",")
    }

    init(
        navHolder: WhereInvolvedNavHolder,
        wizardStepReady: Binding<Bool>? = nil,
        onPickConfirmed: (([Obj]?) -> Void)? = nil
    ) {
        self.navHolder = navHolder
        self.wizardStepReady = wizardStepReady
        self.onPickConfirmed = onPickConfirmed
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            pickerContent
        }
        .task { await loadCompanies() }
        .onAppear {
            publishWizardReady()
        }
        .onChange(of: selectionSyncKey) { _, _ in
            publishWizardReady()
            emitPickToParent()
        }
        .onChange(of: profileStore.activeProfile.id) { _, _ in
            navHolder.projects = []
            navHolder.allSites = []
            selectedSitesById = [:]
            emitPickToParent()
            applyInitialNav()
            Task { await loadCompanies() }
        }
        .onChange(of: profileStore.personalUmbrellaCompany?.id) { _, _ in
            applyInitialNav()
            Task { await loadCompanies() }
        }
    }

    private func publishWizardReady() {
        wizardStepReady?.wrappedValue = !selectedSitesById.isEmpty
    }

    private func emitPickToParent() {
        let sorted = selectedSitesById.values.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        onPickConfirmed?(sorted.isEmpty ? nil : sorted)
    }

    private var pickerContent: some View {
        Group {
            if isLoadingCompanies && companies.isEmpty && navHolder.nav.isPickCompany {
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

    @ViewBuilder
    private var tileGrid: some View {
        LazyVGrid(columns: tileGridColumns, alignment: .leading, spacing: 8) {
            switch navHolder.nav {
            case .pickCompany:
                pickCompanyContent
            case .companyProjects(let company):
                companyProjectsContent(company: company)
            case .projectLocations(let company, let project, let drillParent):
                projectLocationsContent(company: company, project: project, drillParent: drillParent)
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private var pickCompanyContent: some View {
        if companies.isEmpty && loadError == nil && !isLoadingCompanies {
            Text("No companies yet")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: cardH, alignment: .center)
                .gridCellColumns(3)
        } else {
            ForEach(companies) { company in
                companyPickCard(company: company)
            }
        }
    }

    @ViewBuilder
    private func companyProjectsContent(company: Company) -> some View {
        Group {
            if isLoadingLevel && navHolder.projects.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: cardH)
            } else if navHolder.projects.isEmpty && !isLoadingLevel {
                Text("No projects in this org yet")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: cardH, alignment: .center)
                    .gridCellColumns(3)
            } else {
                ForEach(navHolder.projects) { project in
                    projectCard(company: company, project: project)
                }
            }
        }
        .task(id: company.id) {
            await loadProjects(for: company)
        }
    }

    @ViewBuilder
    private func projectLocationsContent(company: Company, project: Obj, drillParent: UUID?) -> some View {
        let visible = sitesAtLevel(parentId: drillParent, in: navHolder.allSites)
        Group {
            if isLoadingLevel && navHolder.allSites.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: cardH)
            } else if visible.isEmpty && !isLoadingLevel {
                Text(drillParent == nil ? "No locations in this project yet" : "No sub-locations here")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: cardH, alignment: .center)
                    .gridCellColumns(3)
            } else {
                ForEach(visible) { site in
                    siteCard(company: company, site: site, project: project, hasChildren: hasChildSites(site, in: navHolder.allSites))
                }
            }
        }
        .task(id: project.id) {
            await loadAllSites(for: project.id)
        }
    }

    private func companyPickCard(company: Company) -> some View {
        companyTitleCard(
            company: company,
            title: company.name,
            subtitle: "\(company.memberCount) members",
            onTap: {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                navHolder.nav = .companyProjects(company)
            }
        )
    }

    private func companyTitleCard(
        company: Company,
        title: String,
        subtitle: String,
        onTap: @escaping () -> Void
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
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous))
        .onTapGesture { onTap() }
    }

    private func projectCard(company: Company, project: Obj) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Image(systemName: "folder.fill")
                .font(.system(size: 16))
                .foregroundStyle(tint)
            Text(project.name)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(company.name)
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
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous))
        .onTapGesture {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            navHolder.allSites = []
            navHolder.nav = .projectLocations(company, project, nil)
        }
    }

    private func siteCard(company: Company, site: Obj, project: Obj, hasChildren: Bool) -> some View {
        let selected = selectedSitesById[site.id] != nil
        let typeLabel = site.locationType?.replacingOccurrences(of: "_", with: " ").capitalized ?? "Location"
        return VStack(alignment: .leading, spacing: 3) {
            Image(systemName: site.iconSystemName)
                .font(.system(size: 14))
                .foregroundStyle(tint)
            Text(site.name)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(hasChildren ? "Hold to open · \(project.name)" : project.name)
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
        .contentShape(RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous))
        .onTapGesture { toggle(site: site) }
        .optionalWhereLongPress(hasChildren ? {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            navHolder.nav = .projectLocations(company, project, site.id)
        } : nil)
        .accessibilityLabel("\(site.name), \(typeLabel), \(project.name)")
    }

    private func sitesAtLevel(parentId: UUID?, in all: [Obj]) -> [Obj] {
        let rows = all.filter { site in
            switch (parentId, site.parentSiteId) {
            case (nil, nil): return true
            case (let p?, let c?): return p == c
            default: return false
            }
        }
        return rows.sorted {
            let a = $0.sortOrder ?? 0
            let b = $1.sortOrder ?? 0
            if a != b { return a < b }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    private func hasChildSites(_ site: Obj, in all: [Obj]) -> Bool {
        all.contains { $0.parentSiteId == site.id }
    }

    private func toggle(site: Obj) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        if selectedSitesById[site.id] != nil {
            selectedSitesById.removeValue(forKey: site.id)
        } else {
            selectedSitesById[site.id] = site
        }
    }

    @MainActor
    private func loadCompanies() async {
        isLoadingCompanies = true
        loadError = nil
        defer { isLoadingCompanies = false }
        do {
            if profileStore.isUserProfile {
                await profileStore.refreshUmbrellaContext()
                companies = []
            } else {
                companies = try await CompanySupabaseService.shared.fetchMyCompanies()
            }
            applyInitialNav()
        } catch {
            loadError = error.localizedDescription
            companies = []
        }
    }

    @MainActor
    private func loadProjects(for company: Company) async {
        isLoadingLevel = true
        defer { isLoadingLevel = false }
        do {
            let list = try await Store.shared.projects(orgId: company.id, includeArchived: false, limit: 500)
            navHolder.projects = list.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        } catch {
            navHolder.projects = []
        }
    }

    @MainActor
    private func loadAllSites(for projectId: UUID) async {
        isLoadingLevel = true
        defer { isLoadingLevel = false }
        do {
            let list = try await Store.shared.siteObjects(projectId: projectId, activeOnly: true, limit: 500)
            navHolder.allSites = list
        } catch {
            navHolder.allSites = []
        }
    }

    private func applyInitialNav() {
        navHolder.applyInitialNav(companies: companies)
    }
}

private extension View {
    @ViewBuilder
    func optionalWhereLongPress(_ action: (() -> Void)?) -> some View {
        if let action {
            self.onLongPressGesture(minimumDuration: 0.45) { action() }
        } else {
            self
        }
    }
}
