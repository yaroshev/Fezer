import SwiftUI

/// Step **What**: action-aware category chips → search/select a **primary** object, then optional secondary inventory.
struct PlanWhatInvolvedCarousel: View {
    var actionSelection: PlanWizardActionSelection?
    /// True while the plan wizard is on the **What** step (drives search-strip filtering).
    var isWhatStepActive: Bool
    @ObservedObject var secondaryNavHolder: PlanWhatSecondaryNavHolder
    @ObservedObject private var profileStore = ProfileContextStore.shared
    @Environment(\.colorScheme) private var colorScheme

    var wizardStepReady: Binding<Bool>? = nil
    var onPickConfirmed: (([Obj]?) -> Void)? = nil
    var onWhatSearchFilterChanged: ((PlanWhatGlobalSearchFilter?) -> Void)? = nil

    private let tint = Color(hex: "1D9E75")
    private let cardH: CGFloat = 80
    private let cardPadding: CGFloat = 6
    private let cardCornerRadius: CGFloat = 12

    @State private var selectedCategory: PlanWhatPrimaryObjectCategory = .other
    @State private var searchText: String = ""
    @State private var primaryObject: Obj?
    @State private var secondaryObjectsById: [UUID: Obj] = [:]

    @State private var workspaceOrgId: UUID?
    @State private var orgScopeOverride: UUID?
    @State private var companies: [Company] = []
    @State private var mergedPrimaryCandidates: [Obj] = []
    @State private var isLoadingPrimary = false
    @State private var loadError: String?

    @State private var secondaryBundles: [Obj] = []
    @State private var secondaryLooseTools: [Obj] = []
    @State private var secondarySupplies: [Obj] = []
    @State private var secondaryLeafItems: [Obj] = []
    @State private var isLoadingSecondary = false
    @State private var secondaryLoadToken = UUID()

    private var actionIdForRules: String {
        actionSelection?.actionId ?? "other"
    }

    private var categoriesForAction: [PlanWhatPrimaryObjectCategory] {
        PlanWhatActionCategoryCatalog.primaryCategories(forActionId: actionIdForRules)
    }

    private var effectiveOrgId: UUID? {
        orgScopeOverride ?? workspaceOrgId
    }

    private var scopeSubtitle: String {
        guard let id = effectiveOrgId else { return "Loading workspace…" }
        if let match = companies.first(where: { $0.id == id }) {
            return match.name
        }
        if id == workspaceOrgId, profileStore.isUserProfile {
            return "Personal"
        }
        return "Workspace"
    }

    private var selectionSyncKey: String {
        let p = primaryObject?.id.uuidString ?? ""
        let s = secondaryObjectsById.keys.map(\.uuidString).sorted().joined(separator: ",")
        return "\(p)|\(s)"
    }

    private var displayedPrimary: [Obj] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return mergedPrimaryCandidates }
        return mergedPrimaryCandidates.filter { matchesQuery($0, q) }
    }

    init(
        actionSelection: PlanWizardActionSelection?,
        isWhatStepActive: Bool,
        secondaryNavHolder: PlanWhatSecondaryNavHolder,
        wizardStepReady: Binding<Bool>? = nil,
        onPickConfirmed: (([Obj]?) -> Void)? = nil,
        onWhatSearchFilterChanged: ((PlanWhatGlobalSearchFilter?) -> Void)? = nil
    ) {
        self.actionSelection = actionSelection
        self.isWhatStepActive = isWhatStepActive
        self.secondaryNavHolder = secondaryNavHolder
        self.wizardStepReady = wizardStepReady
        self.onPickConfirmed = onPickConfirmed
        self.onWhatSearchFilterChanged = onWhatSearchFilterChanged
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            scopeRow
            categoryChipsRow
            searchField
            primarySection
            if primaryObject != nil {
                secondarySection
            }
        }
        .task(id: workspaceOrgId) {
            await loadCompanies()
        }
        .task(id: secondaryLoadToken) {
            await loadSecondaryInventory()
        }
        .onAppear {
            reconcileCategoryWithAction()
            publishWizardReady()
            emitPickToParent()
            if isWhatStepActive {
                onWhatSearchFilterChanged?(selectedCategory.globalSearchFilter())
            }
        }
        .onChange(of: selectionSyncKey) { _, _ in
            publishWizardReady()
            emitPickToParent()
        }
        .onChange(of: selectedCategory) { _, _ in
            Task { await reloadPrimaryCandidates() }
            if isWhatStepActive {
                onWhatSearchFilterChanged?(selectedCategory.globalSearchFilter())
            }
        }
        .onChange(of: actionIdForRules) { _, _ in
            reconcileCategoryWithAction()
            Task { await reloadPrimaryCandidates() }
        }
        .onChange(of: effectiveOrgId) { _, _ in
            Task { await reloadPrimaryCandidates() }
            secondaryLoadToken = UUID()
        }
        .onChange(of: isWhatStepActive) { _, active in
            if active {
                onWhatSearchFilterChanged?(selectedCategory.globalSearchFilter())
            }
        }
        .onChange(of: profileStore.activeProfile.id) { _, _ in
            orgScopeOverride = nil
            secondaryNavHolder.reset()
            workspaceOrgId = nil
            Task {
                await resolveWorkspaceOrg()
                await loadCompanies()
                secondaryLoadToken = UUID()
            }
            primaryObject = nil
            secondaryObjectsById = [:]
            mergedPrimaryCandidates = []
            emitPickToParent()
        }
        .onChange(of: secondaryNavHolder.nav) { _, nav in
            if case .bundleContents(let orgId, let bundle) = nav {
                Task { await loadBundleLeaves(orgId: orgId, bundleId: bundle.id) }
            } else {
                secondaryLeafItems = []
            }
        }
        .task {
            await resolveWorkspaceOrg()
        }
    }

    // MARK: - Scope (secondary to object selection)

    /// Company umbrella can pick another org for **What**; personal is locked to the personal org (mirrors one-org scope, no cross-org override).
    private var scopeMenuAvailable: Bool {
        profileStore.isCompanyProfile
    }

    private var scopeRow: some View {
        Group {
            if scopeMenuAvailable {
                Menu {
                    Button {
                        orgScopeOverride = nil
                    } label: {
                        Label(
                            profileStore.isCompanyProfile ? "This company (default)" : "Personal (default)",
                            systemImage: orgScopeOverride == nil ? "checkmark" : "circle"
                        )
                    }
                    if !companies.isEmpty {
                        Section("Organizations") {
                            ForEach(companies) { company in
                                Button {
                                    orgScopeOverride = company.id
                                } label: {
                                    HStack {
                                        Text(company.name)
                                        if orgScopeOverride == company.id {
                                            Spacer()
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                        }
                    }
                } label: {
                    scopeRowLabel
                }
                .buttonStyle(.plain)
            } else {
                scopeRowLabel
            }
        }
    }

    private var scopeRowLabel: some View {
        HStack(spacing: 10) {
            Image(systemName: "building.2.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 2) {
                Text("Workspace")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .textCase(.uppercase)
                    .tracking(0.3)
                Text(scopeSubtitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if scopeMenuAvailable {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.tertiarySystemFill))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.1 : 0.06), lineWidth: 1)
        }
    }

    private var categoryChipsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(categoriesForAction) { cat in
                    let on = cat == selectedCategory
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            selectedCategory = cat
                        }
                    } label: {
                        Text(cat.chipTitle)
                            .font(.system(size: 12, weight: .semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background {
                                Capsule(style: .continuous)
                                    .fill(on ? tint.opacity(0.22) : Color(.tertiarySystemFill))
                            }
                            .overlay {
                                Capsule(style: .continuous)
                                    .strokeBorder(on ? tint : Color.primary.opacity(0.06), lineWidth: on ? 1.5 : 1)
                            }
                            .foregroundStyle(on ? tint : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.tertiary)
            TextField("Search \(selectedCategory.chipTitle.lowercased())…", text: $searchText)
                .font(.system(size: 14, weight: .medium))
                .textFieldStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.tertiarySystemFill))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.1 : 0.06), lineWidth: 1)
        }
    }

    private var primarySection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("Primary object")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
                Text("(required)")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.tertiary)
                Spacer()
                if isLoadingPrimary {
                    ProgressView()
                        .scaleEffect(0.78)
                }
            }
            if let loadError {
                Text(loadError)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 8) {
                if displayedPrimary.isEmpty && !isLoadingPrimary {
                    Text(searchText.isEmpty ? "Nothing loaded for this category yet." : "No matches — try another word.")
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .gridCellColumns(3)
                } else {
                    ForEach(displayedPrimary) { obj in
                        primaryObjectCard(obj)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var secondarySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Also involve")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
                Text("(optional)")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
            .padding(.top, 6)

            switch secondaryNavHolder.nav {
            case .root:
                if isLoadingSecondary && secondaryBundles.isEmpty && secondaryLooseTools.isEmpty && secondarySupplies.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                } else {
                    secondaryRootGrid
                }
            case .bundleContents(_, let bundle):
                bundleSecondaryGrid(bundle: bundle)
            }
        }
    }

    private var secondaryGridColumns: [GridItem] {
        [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
    }

    @ViewBuilder
    private var secondaryRootGrid: some View {
        let allEmpty = secondaryBundles.isEmpty && secondaryLooseTools.isEmpty && secondarySupplies.isEmpty
        if allEmpty {
            Text("Nothing else to attach from inventory.")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .padding(.vertical, 8)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                if !secondaryBundles.isEmpty {
                    secondaryInventoryChunk(title: "Bundles", systemImage: "shippingbox.fill") {
                        LazyVGrid(columns: secondaryGridColumns, alignment: .leading, spacing: 8) {
                            ForEach(secondaryBundles) { bundle in
                                secondaryBundleCard(bundle)
                            }
                        }
                    }
                }
                if !secondaryLooseTools.isEmpty {
                    secondaryInventoryChunk(title: "Tools", systemImage: "wrench.and.screwdriver.fill") {
                        LazyVGrid(columns: secondaryGridColumns, alignment: .leading, spacing: 8) {
                            ForEach(secondaryLooseTools) { obj in
                                secondaryInventoryCard(obj: obj)
                            }
                        }
                    }
                }
                if !secondarySupplies.isEmpty {
                    secondaryInventoryChunk(title: "Supplies", systemImage: "cube.box.fill") {
                        LazyVGrid(columns: secondaryGridColumns, alignment: .leading, spacing: 8) {
                            ForEach(secondarySupplies) { obj in
                                secondaryInventoryCard(obj: obj)
                            }
                        }
                    }
                }
            }
        }
    }

    private func secondaryInventoryChunk<Content: View>(
        title: String,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            content()
        }
    }

    private func bundleSecondaryGrid(bundle: Obj) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    secondaryNavHolder.nav = .root
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 36, height: 36)
                        .background {
                            Circle().fill(Color(.tertiarySystemFill))
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back to inventory")

                Text(bundle.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Spacer(minLength: 0)
            }

            if secondaryLeafItems.isEmpty {
                Text("This bundle is empty.")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            } else {
                LazyVGrid(columns: secondaryGridColumns, alignment: .leading, spacing: 8) {
                    ForEach(secondaryLeafItems) { obj in
                        secondaryInventoryCard(obj: obj)
                    }
                }
            }
        }
    }

    private func secondaryBundleCard(_ bundle: Obj) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Image(systemName: "shippingbox.fill")
                .font(.system(size: 16))
                .foregroundStyle(tint)
            Text(bundle.name)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(2)
            Text("Open")
                .font(.system(size: 8))
                .foregroundStyle(.tertiary)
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
        .onTapGesture {
            guard let orgId = effectiveOrgId else { return }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            secondaryNavHolder.nav = .bundleContents(orgId: orgId, bundle: bundle)
        }
    }

    private func primaryObjectCard(_ obj: Obj) -> some View {
        let selected = primaryObject?.id == obj.id
        return VStack(alignment: .leading, spacing: 3) {
            InventoryObjectAvatarView(object: obj, size: 32)
            Text(obj.name)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(2)
            Text(primaryKindLabel(obj))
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
            if selected {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, tint)
                    .padding(3)
            }
        }
        .onTapGesture {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            if primaryObject?.id == obj.id {
                primaryObject = nil
                secondaryObjectsById = [:]
                secondaryNavHolder.reset()
                secondaryLoadToken = UUID()
            } else {
                primaryObject = obj
                secondaryObjectsById = [:]
                secondaryNavHolder.reset()
                secondaryLoadToken = UUID()
            }
        }
    }

    private func secondaryInventoryCard(obj: Obj) -> some View {
        let selected = secondaryObjectsById[obj.id] != nil
        let isPrimary = primaryObject?.id == obj.id
        return VStack(alignment: .leading, spacing: 3) {
            InventoryObjectAvatarView(object: obj, size: 28)
            Text(obj.name)
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(2)
            Text(obj.isTool ? "Tool" : (obj.isSupply ? "Supply" : "Item"))
                .font(.system(size: 8))
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, minHeight: cardH - 6, alignment: .topLeading)
        .padding(cardPadding)
        .background {
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .fill(Color(.tertiarySystemFill))
        }
        .overlay {
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .strokeBorder(selected ? tint : Color.primary.opacity(0.08), lineWidth: selected ? 2 : 1)
        }
        .opacity(isPrimary ? 0.35 : 1)
        .allowsHitTesting(!isPrimary)
        .onTapGesture {
            guard !isPrimary else { return }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            if secondaryObjectsById[obj.id] != nil {
                secondaryObjectsById.removeValue(forKey: obj.id)
            } else {
                secondaryObjectsById[obj.id] = obj
            }
        }
    }

    // MARK: - Helpers

    private func primaryKindLabel(_ obj: Obj) -> String {
        if obj.isProject { return "Project" }
        if obj.isTool { return "Tool" }
        if obj.isSupply { return "Supply" }
        if obj.isBundle { return "Bundle" }
        if obj.isSite { return "Site" }
        if obj.isDrawing { return "Drawing" }
        if obj.isTask { return "Task" }
        if obj.type == V2ObjectType.attachment.rawValue { return "Attachment" }
        return obj.objectType?.rawValue.replacingOccurrences(of: "_", with: " ") ?? "Item"
    }

    private func matchesQuery(_ obj: Obj, _ q: String) -> Bool {
        if obj.name.localizedCaseInsensitiveContains(q) { return true }
        if let c = obj.categoryName, c.localizedCaseInsensitiveContains(q) { return true }
        if let p = obj.projectName, p.localizedCaseInsensitiveContains(q) { return true }
        return false
    }

    private func reconcileCategoryWithAction() {
        let allowed = categoriesForAction
        guard !allowed.isEmpty else {
            selectedCategory = .other
            return
        }
        if !allowed.contains(selectedCategory) {
            selectedCategory = allowed[0]
        }
    }

    private func publishWizardReady() {
        wizardStepReady?.wrappedValue = primaryObject != nil
    }

    private func emitPickToParent() {
        guard let p = primaryObject else {
            onPickConfirmed?(nil)
            return
        }
        let secondary = secondaryObjectsById.values
            .filter { $0.id != p.id }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        onPickConfirmed?([p] + secondary)
    }

    @MainActor
    private func resolveWorkspaceOrg() async {
        loadError = nil
        do {
            let id = try await profileStore.resolvedWorkspaceOrgId()
            workspaceOrgId = id
            if orgScopeOverride == nil {
                await reloadPrimaryCandidates()
            }
        } catch {
            loadError = error.localizedDescription
        }
    }

    @MainActor
    private func loadCompanies() async {
        do {
            companies = try await CompanySupabaseService.shared.fetchMyCompanies()
        } catch {
            companies = []
        }
    }

    @MainActor
    private func reloadPrimaryCandidates() async {
        guard let orgId = effectiveOrgId else { return }
        isLoadingPrimary = true
        loadError = nil
        defer { isLoadingPrimary = false }
        let types = Array(Set(selectedCategory.primaryQueryTypes))
        var merged: [Obj] = []
        do {
            for t in types {
                let chunk = try await Store.shared.objects(inOrgId: orgId, type: t, limit: 2000)
                merged.append(contentsOf: chunk)
            }
            var seen = Set<UUID>()
            mergedPrimaryCandidates = merged
                .filter { $0.status != V2ObjectStatus.archived.rawValue && seen.insert($0.id).inserted }
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        } catch {
            mergedPrimaryCandidates = []
            loadError = error.localizedDescription
        }
    }

    @MainActor
    private func loadSecondaryInventory() async {
        guard let orgId = effectiveOrgId, primaryObject != nil else {
            secondaryBundles = []
            secondaryLooseTools = []
            secondarySupplies = []
            return
        }
        isLoadingSecondary = true
        defer { isLoadingSecondary = false }
        do {
            async let b = Store.shared.objects(inOrgId: orgId, type: .bundle, limit: 2000)
            async let t = Store.shared.objects(inOrgId: orgId, type: .tool, limit: 2000)
            async let s = Store.shared.objects(inOrgId: orgId, type: .supply, limit: 2000)
            let (b2, t2, s2) = try await (b, t, s)
            let nameSort: (Obj, Obj) -> Bool = {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            secondaryBundles = b2
                .filter { $0.status != V2ObjectStatus.archived.rawValue }
                .sorted(by: nameSort)
            secondaryLooseTools = t2.filter { $0.bundleId == nil }.sorted(by: nameSort)
            secondarySupplies = s2.sorted(by: nameSort)
        } catch {
            secondaryBundles = []
            secondaryLooseTools = []
            secondarySupplies = []
        }
    }

    @MainActor
    private func loadBundleLeaves(orgId: UUID, bundleId: UUID) async {
        do {
            async let t = Store.shared.objects(inOrgId: orgId, type: .tool, limit: 2000)
            async let s = Store.shared.objects(inOrgId: orgId, type: .supply, limit: 2000)
            let (t2, s2) = try await (t, s)
            secondaryLeafItems = (t2 + s2)
                .filter { $0.bundleId == bundleId }
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        } catch {
            secondaryLeafItems = []
        }
    }
}
