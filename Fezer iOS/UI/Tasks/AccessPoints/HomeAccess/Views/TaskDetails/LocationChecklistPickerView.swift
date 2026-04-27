import SwiftUI

/// Browse locations (single project or all projects), multi-select with range support,
/// then either import checklist items or assign a location to the task schedule.
struct LocationChecklistPickerView: View {
    @StateObject var viewModel: LocationChecklistPickerViewModel
    private let onImport: (([TaskChecklistItem]) -> Void)?
    private let onAssignTaskLocation: ((UUID, UUID) -> Void)?
    private let onClearLocation: (() -> Void)?

    @Environment(\.dismiss) private var dismiss

    @State private var showProjectPicker = false
    @State private var rangeMode = false
    @State private var showAddLocationSheet = false
    @State private var addLocationProjectId: UUID?
    @State private var showAddLocationProjectPicker = false

    private var isAssignmentMode: Bool { onAssignTaskLocation != nil }

    init(viewModel: LocationChecklistPickerViewModel, onImport: @escaping ([TaskChecklistItem]) -> Void) {
        _viewModel = StateObject(wrappedValue: viewModel)
        self.onImport = onImport
        self.onAssignTaskLocation = nil
        self.onClearLocation = nil
    }

    init(
        viewModel: LocationChecklistPickerViewModel,
        onAssignTaskLocation: @escaping (UUID, UUID) -> Void,
        onClearLocation: (() -> Void)? = nil
    ) {
        _viewModel = StateObject(wrappedValue: viewModel)
        self.onImport = nil
        self.onAssignTaskLocation = onAssignTaskLocation
        self.onClearLocation = onClearLocation
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if viewModel.showsProjectRoots && isAssignmentMode {
                    pickerToolbar(showProjectSwitcher: false)
                    Divider()
                    allProjectsOutline
                } else if !viewModel.showsProjectRoots && viewModel.selectedProjectId == nil {
                    projectSelectionPrompt
                } else {
                    pickerToolbar(showProjectSwitcher: true)
                    Divider()
                    singleProjectLocationTree
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(navigationTitleText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { navigationToolbar }
            .task {
                await viewModel.loadProjects()
                if !viewModel.showsProjectRoots, viewModel.selectedProjectId != nil {
                    await viewModel.loadLocations()
                }
            }
            .onChange(of: viewModel.searchText) { _, new in
                guard viewModel.showsProjectRoots, !new.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                Task { await viewModel.loadAllProjectLocationsForSearch() }
            }
            .sheet(isPresented: $showProjectPicker) {
                projectPickerSheet
            }
            .sheet(isPresented: $showAddLocationProjectPicker) {
                addLocationProjectPickerSheet
            }
            .sheet(isPresented: $showAddLocationSheet) {
                if let pid = addLocationProjectId, let cid = viewModel.companyId {
                    addLocationSheetContent(projectId: pid, companyId: cid)
                }
            }
        }
    }

    private var navigationTitleText: String {
        if isAssignmentMode { return "Location" }
        return "Import Locations"
    }
}

// MARK: - Project Selection (import, single-project)

private extension LocationChecklistPickerView {

    var projectSelectionPrompt: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "building.2")
                .font(.system(size: 48))
                .foregroundStyle(.tertiary)
            Text("Choose a project to browse its location tree.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Button { showProjectPicker = true } label: {
                Text("Select Project")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Color.blue))
                    .foregroundColor(.white)
            }
            Spacer()
        }
    }

    var projectPickerSheet: some View {
        NavigationStack {
            List {
                ForEach(viewModel.projects, id: \.id) { project in
                    Button {
                        viewModel.selectProject(project.id)
                        showProjectPicker = false
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(project.name)
                                    .font(.body.weight(.medium))
                                    .foregroundColor(.primary)
                                if let subtitle = project.projectLocation?.trimmingCharacters(in: .whitespacesAndNewlines),
                                   !subtitle.isEmpty {
                                    Text(subtitle)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            Spacer()
                            if viewModel.selectedProjectId == project.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Project")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showProjectPicker = false }
                }
            }
        }
    }

    /// When the task has no default project (browse-all mode), choose which project receives the new site.
    var addLocationProjectPickerSheet: some View {
        NavigationStack {
            List {
                ForEach(viewModel.projects, id: \.id) { project in
                    Button {
                        addLocationProjectId = project.id
                        showAddLocationProjectPicker = false
                        showAddLocationSheet = true
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(project.name)
                                .font(.body.weight(.medium))
                                .foregroundColor(.primary)
                            if let subtitle = project.projectLocation?.trimmingCharacters(in: .whitespacesAndNewlines),
                               !subtitle.isEmpty {
                                Text(subtitle)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Add location to…")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showAddLocationProjectPicker = false }
                }
            }
        }
    }

    @ViewBuilder
    func addLocationSheetContent(projectId: UUID, companyId: UUID) -> some View {
        let projectName = viewModel.projects.first(where: { $0.id == projectId })?.name ?? "Project"
        AddRootLocationForTaskSheet(
            projectId: projectId,
            companyId: companyId,
            projectName: projectName,
            onCreated: { ids in
                guard let lid = ids.last else { return }
                Task {
                    await viewModel.invalidateAndReloadProject(projectId: projectId)
                    await MainActor.run {
                        showAddLocationSheet = false
                        addLocationProjectId = nil
                        onAssignTaskLocation?(projectId, lid)
                        dismiss()
                    }
                }
            },
            onCancel: {
                showAddLocationSheet = false
                addLocationProjectId = nil
            }
        )
    }

    private func beginAddLocation() {
        guard viewModel.companyId != nil else { return }
        if let pid = viewModel.targetProjectIdForNewLocation() {
            addLocationProjectId = pid
            showAddLocationSheet = true
        } else {
            showAddLocationProjectPicker = true
        }
    }
}

// MARK: - Toolbar

private extension LocationChecklistPickerView {

    func pickerToolbar(showProjectSwitcher: Bool) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                if showProjectSwitcher {
                    Button { showProjectPicker = true } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "building.2")
                                .font(.system(size: 12, weight: .semibold))
                            Text(viewModel.selectedProject?.name ?? "Project")
                                .font(.system(size: 13, weight: .semibold))
                                .lineLimit(1)
                        }
                        .foregroundColor(.blue)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.blue.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Button {
                    rangeMode.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: rangeMode ? "arrow.up.and.down.circle.fill" : "arrow.up.and.down.circle")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Range")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(rangeMode ? .white : .orange)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(rangeMode ? Color.orange : Color.orange.opacity(0.12)))
                }
                .buttonStyle(.plain)

                Menu {
                    Button {
                        Task { await viewModel.expandAll() }
                    } label: {
                        Label("Expand All", systemImage: "arrow.down.right.and.arrow.up.left")
                    }
                    Button { viewModel.collapseAll() } label: {
                        Label("Collapse All", systemImage: "arrow.up.left.and.arrow.down.right")
                    }
                    Divider()
                    Button { Task { await viewModel.selectAllLocationsAsync() } } label: {
                        Label("Select All", systemImage: "checkmark.circle")
                    }
                    Button(role: .destructive) { viewModel.clearSelection() } label: {
                        Label("Clear Selection", systemImage: "xmark.circle")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.blue)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                    .font(.system(size: 14))
                TextField("Search locations", text: $viewModel.searchText)
                    .font(.system(size: 14))
                    .textFieldStyle(.plain)
                if !viewModel.searchText.isEmpty {
                    Button { viewModel.searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                            .font(.system(size: 14))
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(.tertiarySystemGroupedBackground))
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        }
    }
}

// MARK: - All projects outline (task location)

private extension LocationChecklistPickerView {

    var allProjectsOutline: some View {
        Group {
            if viewModel.projects.isEmpty {
                emptyState(icon: "building.2", message: "No active projects")
            } else if viewModel.outlineItems().isEmpty {
                emptyState(icon: "mappin.slash", message: "No locations match your search")
            } else {
                ZStack(alignment: .bottom) {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(viewModel.outlineItems()) { item in
                                outlineRow(item)
                                if case .location = item.kind {
                                    let depth = outlineDividerLeading(item)
                                    Divider().padding(.leading, CGFloat(depth) * 20 + 52)
                                } else {
                                    Divider().padding(.leading, 12)
                                }
                            }
                        }
                        .padding(.bottom, bottomInsetPadding)
                    }

                    if viewModel.selectionCount > 0 {
                        assignLocationBar
                    }
                }
            }
        }
    }

    private var bottomInsetPadding: CGFloat {
        if viewModel.selectionCount > 0 { return 80 }
        return 16
    }

    func outlineDividerLeading(_ item: LocationOutlineItem) -> Int {
        guard case .location(_, let displayDepth) = item.kind else { return 0 }
        return displayDepth
    }

    @ViewBuilder
    func outlineRow(_ item: LocationOutlineItem) -> some View {
        switch item.kind {
        case .project(let id, let name, let subtitle):
            projectOutlineRow(projectId: id, name: name, subtitle: subtitle)
        case .loadingProject:
            HStack(spacing: 8) {
                ProgressView().scaleEffect(0.9)
                Text("Loading locations…")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Spacer()
            }
            .padding(.leading, 32)
            .padding(.trailing, 16)
            .padding(.vertical, 10)
        case .emptyProject:
            Text("No locations for this project")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 32)
                .padding(.trailing, 16)
                .padding(.vertical, 8)
        case .location(let loc, let displayDepth):
            importLocationRow(loc, outlineDisplayDepth: displayDepth)
        }
    }

    func projectOutlineRow(projectId: UUID, name: String, subtitle: String?) -> some View {
        let expanded = viewModel.expandedProjectIds.contains(projectId)
        return HStack(spacing: 8) {
            Button {
                viewModel.toggleProjectExpanded(projectId)
            } label: {
                Image(systemName: expanded ? "chevron.down" : "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.secondary)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)

            Image(systemName: "folder.fill")
                .font(.system(size: 15))
                .foregroundColor(.blue)
                .frame(width: 22, alignment: .center)

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(2)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
        }
        .padding(.leading, 12)
        .padding(.trailing, 16)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture {
            viewModel.toggleProjectExpanded(projectId)
        }
    }
}

// MARK: - Single-project tree (import)

private extension LocationChecklistPickerView {

    var singleProjectLocationTree: some View {
        Group {
            if viewModel.isLoading {
                VStack(spacing: 12) {
                    ProgressView().scaleEffect(1.2).tint(.blue)
                    Text("Loading locations…")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.filteredNodes.isEmpty {
                emptyState(icon: "mappin.slash", message: "No locations found")
            } else {
                ZStack(alignment: .bottom) {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(viewModel.flatVisibleLocations) { loc in
                                importLocationRow(loc, outlineDisplayDepth: nil)
                                Divider().padding(.leading, CGFloat(viewModel.depthForLocation(loc.id)) * 20 + 52)
                            }
                        }
                        .padding(.bottom, viewModel.selectionCount > 0 ? 80 : 16)
                    }

                    if viewModel.selectionCount > 0 {
                        importBar
                    }
                }
            }
        }
    }

    func emptyState(icon: String, message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 40))
                .foregroundStyle(.tertiary)
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Location row (shared)

private extension LocationChecklistPickerView {

    func importLocationRow(_ loc: LocationWithProgress, outlineDisplayDepth: Int?) -> some View {
        let depth = outlineDisplayDepth ?? viewModel.depthForLocation(loc.id)
        let isSelected = viewModel.selectedIds.contains(loc.id)
        let hasChildren = loc.hasChildren
        let isExpanded = viewModel.expandedIds.contains(loc.id)

        return HStack(spacing: 8) {
            if hasChildren {
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        viewModel.toggleExpanded(loc.id)
                    }
                } label: {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.secondary)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
            } else {
                Color.clear.frame(width: 20, height: 20)
            }

            Button {
                if rangeMode {
                    viewModel.rangeSelect(to: loc.id)
                } else {
                    viewModel.toggleSelection(loc.id)
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 18))
                        .foregroundColor(isSelected ? .blue : Color(.tertiaryLabel))

                    Image(systemName: loc.locationTypeEnum.icon)
                        .font(.system(size: 13))
                        .foregroundColor(loc.locationTypeEnum.color)
                        .frame(width: 20, alignment: .center)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(loc.name)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        if let code = loc.code, !code.isEmpty {
                            Text(code)
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer()

                    if loc.locationTypeEnum.allowedChildTypes.isEmpty == false {
                        Text(loc.locationTypeEnum.displayName)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                Capsule().fill(Color(.tertiarySystemFill))
                            )
                    }
                }
            }
            .buttonStyle(.plain)
            .contextMenu {
                if hasChildren {
                    Button { viewModel.selectAllChildren(of: loc.id) } label: {
                        Label("Select All Children", systemImage: "checkmark.circle")
                    }
                    Button { viewModel.deselectAllChildren(of: loc.id) } label: {
                        Label("Deselect All Children", systemImage: "xmark.circle")
                    }
                    Divider()
                    Button {
                        viewModel.expandedIds.insert(loc.id)
                    } label: {
                        Label("Expand", systemImage: "arrow.down.right.and.arrow.up.left")
                    }
                }
            }
        }
        .padding(.leading, CGFloat(depth) * 20 + 12)
        .padding(.trailing, 16)
        .padding(.vertical, 8)
        .background(isSelected ? Color.blue.opacity(0.06) : Color.clear)
    }

    var importBar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(viewModel.selectionCount) location\(viewModel.selectionCount == 1 ? "" : "s") selected")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                    if rangeMode {
                        Text("Range mode active")
                            .font(.system(size: 11))
                            .foregroundColor(.orange)
                    }
                }
                Spacer()
                Button { viewModel.clearSelection() } label: {
                    Text("Clear")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                Button {
                    performImport()
                } label: {
                    Text("Import")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Color.blue))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial)
        }
    }

    var assignLocationBar: some View {
        let canApply = viewModel.assignableSingleSelection() != nil
        return VStack(spacing: 0) {
            Divider()
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(viewModel.selectionCount) location\(viewModel.selectionCount == 1 ? "" : "s") selected")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                    if rangeMode {
                        Text("Range mode active")
                            .font(.system(size: 11))
                            .foregroundColor(.orange)
                    }
                }
                Spacer()
                Button { viewModel.clearSelection() } label: {
                    Text("Clear")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                Button {
                    performAssignLocation()
                } label: {
                    Text("Set location")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(canApply ? Color.blue : Color.gray.opacity(0.45)))
                }
                .buttonStyle(.plain)
                .disabled(!canApply)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial)
        }
    }
}

// MARK: - Navigation Toolbar

private extension LocationChecklistPickerView {

    @ToolbarContentBuilder
    var navigationToolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { dismiss() }
        }
        if isAssignmentMode, viewModel.companyId != nil {
            ToolbarItem(placement: .primaryAction) {
                Button(action: beginAddLocation) {
                    Label("Add Location", systemImage: "plus")
                }
            }
        }
        if isAssignmentMode, onClearLocation != nil {
            ToolbarItem(placement: .primaryAction) {
                Button("No location") {
                    onClearLocation?()
                    dismiss()
                }
            }
        }
    }
}

// MARK: - Actions

private extension LocationChecklistPickerView {

    func performImport() {
        let items = viewModel.generateChecklistItems(startingSortOrder: 0)
        guard !items.isEmpty else { return }
        onImport?(items)
        dismiss()
    }

    func performAssignLocation() {
        guard let pair = viewModel.assignableSingleSelection() else { return }
        onAssignTaskLocation?(pair.projectId, pair.locationId)
        dismiss()
    }
}

// MARK: - Add root location (same flow as project Locations map, scoped to task’s project)

private struct AddRootLocationForTaskSheet: View {
    let projectName: String
    let onCreated: ([UUID]) -> Void
    let onCancel: () -> Void

    @StateObject private var locationViewModel: LocationViewModel

    init(
        projectId: UUID,
        companyId: UUID,
        projectName: String,
        onCreated: @escaping ([UUID]) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.projectName = projectName
        self.onCreated = onCreated
        self.onCancel = onCancel
        _locationViewModel = StateObject(wrappedValue: LocationViewModel(projectId: projectId, companyId: companyId))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Project: \(projectName)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("Add a site, zone, or building on this project. You can refine the hierarchy later from the project map.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    InlineAddRow(
                        parentId: nil,
                        depth: 0,
                        viewModel: locationViewModel,
                        onDone: onCancel,
                        onLocationsCreated: { ids in
                            onCreated(ids)
                        }
                    )
                }
                .padding(16)
            }
            .navigationTitle("New location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { onCancel() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .task {
            await locationViewModel.load()
        }
    }
}
