import SwiftUI

private struct InspectionGalleryDestination: Identifiable, Hashable {
    let id = UUID()
    let tools: [Tool]
}

private struct ShareToolsDestination: Identifiable, Hashable {
    let id = UUID()
    let tools: [Tool]
}

struct WarehouseView: View {
    /// When provided, back button uses this instead of `dismiss()`. Used when presented as overlay (e.g. via InventoryViewPresenter).
    var onDismiss: (() -> Void)? = nil

    enum Tab: String, CaseIterable {
        case tools = "Tools"
        case supplies = "Supplies"
    }

    @State private var selectedTab: Tab = .tools
    @State private var toolSearchText = ""
    @State private var supplySearchText = ""
    @State private var addToolTrigger = false
    @State private var addSupplyTrigger = false
    @State private var bulkAddTrigger = false
    @State private var showBulkAddTools = false
    @State private var isPlusPressed = false
    @State private var didPressHaptic = false
    @State private var didTriggerBulkAdd = false
    @State private var searchExpanded = false
    @Namespace private var tabNamespace

    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var isLandscape: Bool { verticalSizeClass == .compact }

    @State private var toolSelection: (selectedIds: Set<UUID>, tools: [Tool])?
    @State private var supplySelection: (selectedIds: Set<UUID>, supplies: [Supply])?
    @State private var showBulkAddSupplies = false
    @State private var showPrintPreview = false
    @State private var showSupplyPrintPreview = false
    @State private var showSupplyDeleteConfirm = false
    @State private var showBulkEdit = false
    @State private var showBulkEditSupplies = false
    @State private var inspectionGalleryDestination: InspectionGalleryDestination?
    @State private var shareToolsDestination: ShareToolsDestination?
    @State private var assignError: String?
    @State private var showCreateBundleAlert = false
    @State private var newBundleName = ""
    @State private var navigateToBundleId: UUID?
    @State private var toolsToArchive: [Tool]?
    @StateObject private var projectManager = ProjectManager.shared
    @StateObject private var inventoryManager = InventoryManager.shared
    @StateObject private var inventoryVM = InventoryScreenViewModel()

    private var showSelectionBar: Bool {
        if selectedTab == .tools {
            return toolSelection != nil && !(toolSelection?.selectedIds.isEmpty ?? true)
        }
        return selectedTab == .supplies && supplySelection != nil && !(supplySelection?.selectedIds.isEmpty ?? true)
    }

    @Environment(\.dismiss) private var dismiss
    
    private var activeSearchText: Binding<String> {
        switch selectedTab {
        case .tools: return $toolSearchText
        case .supplies: return $supplySearchText
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch selectedTab {
                case .tools:
                    MyToolsView(
                        searchText: $toolSearchText,
                        addToolTrigger: $addToolTrigger,
                        bulkAddTrigger: $bulkAddTrigger,
                        toolSelection: $toolSelection,
                        inventory: inventoryVM,
                        onShareTools: { tools in
                            guard !tools.isEmpty else { return }
                            shareToolsDestination = ShareToolsDestination(tools: tools)
                        }
                    )
                case .supplies:
                    MySuppliesView(
                        searchText: $supplySearchText,
                        addSupplyTrigger: $addSupplyTrigger,
                        bulkAddTrigger: $bulkAddTrigger,
                        supplySelection: $supplySelection,
                        inventory: inventoryVM
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                backButton
            }
            ToolbarItem(placement: .principal) {
                tabSwitcher
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !isLandscape {
                bottomBarContent
            }
        }
        .overlay(alignment: .bottom) {
            if isLandscape { landscapeFABOverlay }
        }
        .onChange(of: selectedTab) { _, newTab in
            if newTab == .supplies {
                toolSelection = nil
                bulkAddTrigger = false
                addToolTrigger = false
                showBulkAddTools = false
            } else {
                supplySelection = nil
                showBulkAddSupplies = false
            }
            isPlusPressed = false
            didTriggerBulkAdd = false
            didPressHaptic = false
            searchExpanded = false
        }
        .onChange(of: bulkAddTrigger) { _, triggered in
            if triggered {
                if selectedTab == .supplies {
                    showBulkAddSupplies = true
                } else {
                    showBulkAddTools = true
                }
                bulkAddTrigger = false
            }
        }
        .sheet(isPresented: $showBulkAddTools, onDismiss: {
            didTriggerBulkAdd = false
            isPlusPressed = false
        }) {
            BulkAddToolsSheet()
        }
        .sheet(isPresented: $showBulkAddSupplies, onDismiss: {
            didTriggerBulkAdd = false
            isPlusPressed = false
        }) {
            BulkAddSuppliesSheet()
        }
        .sheet(isPresented: $showPrintPreview, onDismiss: {
            toolSelection = nil
        }) {
            if let ctx = toolSelection {
                QRBatchPrintView(items: ctx.tools
                    .filter { ctx.selectedIds.contains($0.id) }
                    .map(\.batchItem))
            }
        }
        .sheet(isPresented: $showSupplyPrintPreview, onDismiss: {
            supplySelection = nil
        }) {
            if let ctx = supplySelection {
                QRBatchPrintView(items: ctx.supplies
                    .filter { ctx.selectedIds.contains($0.id) }
                    .map(\.batchItem))
            }
        }
        .sheet(isPresented: $showBulkEdit) {
            if let ctx = toolSelection {
                BulkEditToolsSheet(selectedIds: ctx.selectedIds, tools: ctx.tools) {
                    showBulkEdit = false
                    toolSelection = nil
                }
            }
        }
        .sheet(isPresented: $showBulkEditSupplies) {
            if let ctx = supplySelection {
                BulkEditSuppliesSheet(selectedIds: ctx.selectedIds, supplies: ctx.supplies) {
                    showBulkEditSupplies = false
                    supplySelection = nil
                }
            }
        }
        .sheet(item: $shareToolsDestination) { destination in
            ShareToolSheet(tools: destination.tools)
        }
        .confirmationDialog(
            "Delete \(supplySelection?.selectedIds.count ?? 0) suppl\(supplySelection?.selectedIds.count == 1 ? "y" : "ies")?",
            isPresented: $showSupplyDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                Task { await performDeleteSelectedSupplies() }
            }
        } message: {
            Text("This action cannot be undone.")
        }
        .navigationDestination(item: $inspectionGalleryDestination) { dest in
            BulkInspectionGallerySheet(tools: dest.tools) {
                inspectionGalleryDestination = nil
                toolSelection = nil
            }
        }
        .confirmationDialog("Archive \(toolsToArchive?.count == 1 ? "tool" : "tools")?", isPresented: Binding(
            get: { toolsToArchive != nil },
            set: { if !$0 { toolsToArchive = nil } }
        ), titleVisibility: .visible) {
            ForEach(ToolArchiveReason.allCases) { reason in
                Button(reason.displayName) {
                    if let tools = toolsToArchive {
                        Task { await performArchiveSelected(tools, reason: reason) }
                    }
                    toolsToArchive = nil
                }
            }
            Button("Cancel", role: .cancel) { toolsToArchive = nil }
        } message: {
            Text("Choose a reason for archiving.")
        }
        .alert("Error", isPresented: Binding(
            get: { assignError != nil },
            set: { if !$0 { assignError = nil } }
        )) {
            Button("OK", role: .cancel) { assignError = nil }
        } message: {
            if let msg = assignError { Text(msg) }
        }
        .alert("Create Bundle", isPresented: $showCreateBundleAlert) {
            TextField("Name (e.g. Tool Pouch, Sea Can #1)", text: $newBundleName)
            Button("Create") {
                Task { await createBundleWithSelected() }
            }
            Button("Cancel", role: .cancel) {
                newBundleName = ""
            }
        } message: {
            let count = toolSelection?.selectedIds.count ?? 0
            Text("Create a new bundle with \(count) selected tool\(count == 1 ? "" : "s"). A QR code will be generated automatically.")
        }
        .navigationDestination(item: $navigateToBundleId) { bundleId in
            BundleDetailView(bundleId: bundleId, onDelete: nil, onUpdate: {
                NotificationCenter.default.post(name: NotificationNames.toolsInventoryChanged, object: nil)
            })
        }
        .task(id: selectedTab) {
            // Load data when entering Inventory or when switching tabs.
            if projectManager.projects.isEmpty {
                await projectManager.loadProjects()
            }
            if ToolCategoryService.shared.categories.isEmpty {
                await ToolCategoryService.shared.refresh()
            }
            if ToolTagService.shared.tags.isEmpty {
                await ToolTagService.shared.refresh()
            }
            if selectedTab == .tools {
                await inventoryVM.loadTools(force: false)
            } else {
                await inventoryVM.loadSupplies(force: false)
            }
        }
    }

    // MARK: - Selection Action Bar

    @ViewBuilder
    private var selectionActionBarContent: some View {
        if selectedTab == .tools {
            selectionActionBar
        } else {
            supplySelectionActionBar
        }
    }

    private var selectionActionBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                // 1. Share
                selectionAction(icon: "square.and.arrow.up", label: "Share") {
                    if let ctx = toolSelection {
                        let toolsToShare = ctx.tools.filter { ctx.selectedIds.contains($0.id) }
                        guard !toolsToShare.isEmpty else { return }
                        shareToolsDestination = ShareToolsDestination(tools: toolsToShare)
                    }
                }

                selectionBarDivider

                // 2. Print
                selectionAction(icon: "printer", label: "Print") {
                    showPrintPreview = true
                }

                selectionBarDivider

                // 3. Assign
                selectionAssignAction

                selectionBarDivider

                // 4. Inspect
                selectionAction(icon: "checkmark.shield", label: "Inspect") {
                    if let ctx = toolSelection {
                        let toolsToInspect = ctx.tools.filter { ctx.selectedIds.contains($0.id) }
                        inspectionGalleryDestination = InspectionGalleryDestination(tools: toolsToInspect)
                    }
                }

                selectionBarDivider

                // 5. Create Bundle
                selectionAction(icon: "tray.2.fill", label: "Create Bundle") {
                    showCreateBundleAlert = true
                }

                selectionBarDivider

                // 6. Edit
                selectionAction(icon: "pencil", label: "Edit") {
                    showBulkEdit = true
                }

                selectionBarDivider

                // 7. Archive
                selectionAction(icon: "archivebox", label: "Archive", tint: .orange) {
                    if let ctx = toolSelection {
                        toolsToArchive = ctx.tools.filter { ctx.selectedIds.contains($0.id) }
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 60)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .background(Capsule(style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        .overlay(Capsule(style: .continuous).stroke(Color(.separator).opacity(0.6), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
    }

    private var supplySelectionActionBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                selectionAction(icon: "printer", label: "Print") {
                    showSupplyPrintPreview = true
                }
                selectionBarDivider
                supplySelectionAssignAction
                selectionBarDivider
                selectionAction(icon: "pencil", label: "Edit") {
                    showBulkEditSupplies = true
                }
                selectionBarDivider
                selectionAction(icon: "trash", label: "Delete", tint: .red) {
                    showSupplyDeleteConfirm = true
                }
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 60)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .background(Capsule(style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        .overlay(Capsule(style: .continuous).stroke(Color(.separator).opacity(0.6), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
    }

    private var supplySelectionAssignAction: some View {
        Menu {
            Button {
                Task { await assignSelectedSuppliesToProject(nil) }
            } label: {
                Label("No Project", systemImage: "xmark.circle")
            }
            if !projectManager.projects.filter(\.isActive).isEmpty {
                Divider()
                ForEach(projectManager.projects.filter(\.isActive)) { project in
                    Button {
                        Task { await assignSelectedSuppliesToProject(project) }
                    } label: {
                        Text(project.name)
                    }
                }
            }
        } label: {
            selectionActionLabel(icon: "building.2", label: "Assign", tint: .orange)
        }
        .frame(minWidth: 72)
    }

    private func assignSelectedSuppliesToProject(_ project: Project?) async {
        guard let ctx = supplySelection else { return }
        var suppliesCopy = ctx.supplies
        do {
            try await inventoryManager.moveSuppliesToProject(
                ctx.selectedIds,
                projectId: project?.id,
                supplies: &suppliesCopy
            )
            NotificationCenter.default.post(name: NotificationNames.suppliesInventoryChanged, object: nil)
            supplySelection = nil
        } catch {
            assignError = error.localizedDescription
        }
    }

    private func performDeleteSelectedSupplies() async {
        guard let ctx = supplySelection else { return }
        let idsToDelete = ctx.selectedIds
        for id in idsToDelete {
            guard let supply = ctx.supplies.first(where: { $0.id == id }) else { continue }
            do {
                try await SupplyService.shared.delete(supply)
            } catch {
                assignError = "Failed to delete: \(error.localizedDescription)"
                return
            }
        }
        await MainActor.run {
            var next = inventoryVM.supplies
            next.removeAll { idsToDelete.contains($0.id) }
            if next.isEmpty {
                var t = Transaction()
                t.animation = nil
                withTransaction(t) { inventoryVM.setSupplies(next) }
            } else {
                inventoryVM.setSupplies(next)
            }
            supplySelection = nil
        }
        NotificationCenter.default.post(name: NotificationNames.suppliesInventoryChanged, object: nil)
    }

    private var selectionBarDivider: some View {
        RoundedRectangle(cornerRadius: 0.5)
            .fill(Color(.separator).opacity(0.5))
            .frame(width: 1, height: 28)
    }

    private func selectionAction(icon: String, label: String, tint: Color = .accentColor, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            selectionActionLabel(icon: icon, label: label, tint: tint)
        }
        .buttonStyle(.plain)
        .frame(minWidth: 72)
    }

    private func selectionActionLabel(icon: String, label: String, tint: Color) -> some View {
        VStack(spacing: 3) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(tint)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(tint.opacity(0.8))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
    }

    private var selectionAssignAction: some View {
        Menu {
            Button {
                Task { await assignSelectedToProject(nil) }
            } label: {
                Label("No Project", systemImage: "xmark.circle")
            }
            if !projectManager.projects.filter(\.isActive).isEmpty {
                Divider()
                ForEach(projectManager.projects.filter(\.isActive)) { project in
                    Button {
                        Task { await assignSelectedToProject(project) }
                    } label: {
                        Text(project.name)
                    }
                }
            }
        } label: {
            selectionActionLabel(icon: "building.2", label: "Assign", tint: .accentColor)
        }
        .frame(minWidth: 72)
        .onAppear {
            if projectManager.projects.isEmpty {
                Task { await projectManager.loadProjects() }
            }
        }
    }

    private func assignSelectedToProject(_ project: Project?) async {
        guard let ctx = toolSelection else { return }
        var toolsCopy = ctx.tools
        do {
            try await inventoryManager.moveToProject(
                ctx.selectedIds,
                projectId: project?.id,
                tools: &toolsCopy
            )
            NotificationCenter.default.post(name: NotificationNames.toolsInventoryChanged, object: nil)
            toolSelection = nil
        } catch {
            assignError = error.localizedDescription
        }
    }

    private func performArchiveSelected(_ tools: [Tool], reason: ToolArchiveReason) async {
        for tool in tools {
            do {
                try await ToolService.shared.archive(tool, reason: reason)
            } catch {
                assignError = "Failed to archive \(tool.name): \(error.localizedDescription)"
                return
            }
        }
        await MainActor.run {
            var next = inventoryVM.tools
            next.removeAll { tools.map(\.id).contains($0.id) }
            if next.isEmpty {
                var t = Transaction()
                t.animation = nil
                withTransaction(t) { inventoryVM.setTools(next) }
            } else {
                inventoryVM.setTools(next)
            }
            toolSelection = nil
        }
        NotificationCenter.default.post(name: NotificationNames.toolsInventoryChanged, object: nil)
    }

    private func createBundleWithSelected() async {
        let name = newBundleName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            assignError = "Bundle name cannot be empty"
            return
        }
        guard let ctx = toolSelection else { return }
        let selectedTools = ctx.tools.filter { ctx.selectedIds.contains($0.id) }
        let distinctCompanyIds = Set(selectedTools.map(\.companyId))
        guard distinctCompanyIds.count <= 1 else {
            assignError = "A bundle can only contain tools from one ownership scope at a time."
            return
        }
        do {
            let created = try await ToolBundleService.shared.create(
                name: name,
                companyId: distinctCompanyIds.first ?? nil,
                toolIds: Array(ctx.selectedIds)
            )
            newBundleName = ""
            toolSelection = nil
            NotificationCenter.default.post(name: NotificationNames.toolsInventoryChanged, object: nil)
            navigateToBundleId = created.id
        } catch {
            assignError = "Failed to create bundle: \(error.localizedDescription)"
        }
    }

    // MARK: - Back Button

    private let toolbarControlSize: CGFloat = 44

    private var backButton: some View {
        Button {
            if let onDismiss {
                onDismiss()
            } else {
                dismiss()
            }
        } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)
                .frame(width: toolbarControlSize, height: toolbarControlSize)
                .background(Circle().fill(Color(.secondarySystemGroupedBackground)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tab Switcher

    private var tabSwitcher: some View {
        ZStack {
            Capsule(style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))

            Capsule(style: .continuous)
                .fill(Color.blue)
                .matchedGeometryEffect(id: selectedTab, in: tabNamespace, properties: .frame, isSource: false)

            HStack(spacing: 0) {
                ForEach(Tab.allCases, id: \.self) { tab in
                    Button {
                        withAnimation(.interactiveSpring(response: 0.32, dampingFraction: 0.86, blendDuration: 0.2)) {
                            selectedTab = tab
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: tab == .tools ? "wrench.and.screwdriver" : "shippingbox.fill")
                                .font(.system(size: 15, weight: .medium))
                            Text(tab.rawValue)
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundColor(selectedTab == tab ? .white : .primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: toolbarControlSize - 8)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .matchedGeometryEffect(id: tab, in: tabNamespace, properties: .frame, isSource: true)
                }
            }
        }
        .padding(4)
        .frame(width: 260, height: toolbarControlSize)
    }

    // MARK: - Bottom Bar (Portrait)

    @ViewBuilder
    private var bottomBarContent: some View {
        VStack(spacing: 0) {
            Group {
                if showSelectionBar {
                    selectionActionBarContent
                } else {
                    HStack(spacing: 10) {
                        floatingSearchPill
                            .frame(maxWidth: 360)
                            .layoutPriority(1)
                        addFAB
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: showSelectionBar ? .center : .trailing)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 8)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea(edges: .bottom))
    }

    // MARK: - Landscape Overlay (FABs only, no container)

    @ViewBuilder
    private var landscapeFABOverlay: some View {
        ZStack(alignment: .bottomTrailing) {
            if searchExpanded && !showSelectionBar {
                Color.clear
                    .contentShape(Rectangle())
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onTapGesture {
                        withAnimation(.snappy(duration: 0.25)) {
                            searchExpanded = false
                        }
                    }
            }
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                    .allowsHitTesting(false)
                if showSelectionBar {
                    selectionActionBarContent
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                } else {
                    HStack(spacing: 10) {
                        if searchExpanded {
                            floatingSearchPill
                                .frame(maxWidth: 360)
                                .transition(.asymmetric(
                                    insertion: .opacity.combined(with: .scale(scale: 0.92)),
                                    removal: .opacity.combined(with: .scale(scale: 0.92))
                                ))
                        }
                        if !searchExpanded {
                            searchFAB
                        }
                        addFAB
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 8)
                    .padding(.bottom, 8)
                }
            }
        }
        .animation(.snappy(duration: 0.25), value: searchExpanded)
    }

    // MARK: - Search FAB (Landscape)

    private var searchFAB: some View {
        Button {
            withAnimation(.snappy(duration: 0.25)) {
                searchExpanded = true
            }
        } label: {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 56, height: 56)
                .background(Color(.tertiaryLabel))
                .clipShape(Circle())
                .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Search \(selectedTab.rawValue.lowercased())")
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - Floating Search

    private var floatingSearchPill: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.secondary)
            TextField("Search \(selectedTab.rawValue.lowercased())…", text: activeSearchText)
                .font(.system(size: 16, weight: .medium))
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
            if !activeSearchText.wrappedValue.isEmpty {
                Button { activeSearchText.wrappedValue = "" } label: {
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

    // MARK: - Add FAB

    private var addFAB: some View {
        let handleTap = {
            if didTriggerBulkAdd {
                didTriggerBulkAdd = false
                return
            }
            lightImpact()
            if selectedTab == .supplies {
                addSupplyTrigger = true
            } else {
                addToolTrigger = true
            }
        }

        return Image(systemName: "plus")
            .font(.system(size: 22, weight: .bold))
            .foregroundColor(.white)
            .frame(width: 56, height: 56)
            .background(Color.blue)
            .clipShape(Circle())
            .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 6)
            .scaleEffect(isPlusPressed ? 0.92 : 1)
            .animation(.snappy(duration: 0.18), value: isPlusPressed)
            .contentShape(Circle())
            .onTapGesture(perform: handleTap)
            .onLongPressGesture(
                minimumDuration: 0.35,
                maximumDistance: 80,
                pressing: { pressing in
                    isPlusPressed = pressing
                    if pressing {
                        if !didPressHaptic {
                            didPressHaptic = true
                            lightImpact()
                        }
                    } else {
                        didPressHaptic = false
                    }
                },
                perform: {
                    didTriggerBulkAdd = true
                    if selectedTab == .supplies {
                        showBulkAddSupplies = true
                    } else {
                        showBulkAddTools = true
                    }
                    impact()
                }
            )
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(selectedTab == .supplies ? "Add supply" : "Add tool")
            .accessibilityHint("Double tap to add one. Press and hold to bulk add tools.")
            .accessibilityAction { handleTap() }
            .accessibilityAction(named: "Bulk Add") {
                didTriggerBulkAdd = true
                if selectedTab == .supplies {
                    showBulkAddSupplies = true
                } else {
                    showBulkAddTools = true
                }
            }
    }

    private func impact() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
    }

    private func lightImpact() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
}

typealias MyInventoryView = WarehouseView
