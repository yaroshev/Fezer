import SwiftUI

struct LocationsView: View {
    let projectId: UUID
    let companyId: UUID
    let projectName: String
    var onDismiss: (() -> Void)? = nil
    /// When true, opens blueprint markup once on first appearance (e.g. legacy map fallback or in-flow open).
    var presentBlueprintMarkupInitially: Bool = false

    private enum DisplaySegment: String, CaseIterable {
        case map = "Map"
        case list = "List"

        var icon: String {
            switch self {
            case .map: return "map"
            case .list: return "list.bullet"
            }
        }
    }

    @StateObject private var viewModel: LocationViewModel
    @Environment(\.dismiss) private var dismiss

    @Namespace private var segmentNamespace
    private let segmentControlHeight: CGFloat = 44

    @State private var displaySegment: DisplaySegment = .map
    @State private var didPresentInitialBlueprint = false
    @State private var addingUnderParent: UUID? = nil
    @State private var isAddingRoot = false
    @State private var showDeleteConfirm = false
    @State private var locationToDelete: UUID?
    @State private var renamingId: UUID?
    @State private var renameText = ""
    @State private var detailLocation: LocationWithProgress?
    @State private var isBulkMode = false
    @State private var showBulkCreate = false
    @State private var showBlueprintMarkup = false
    @State private var duplicateSourceId: UUID?
    @State private var showDuplicateConfirm = false
    @State private var duplicateResult: String?
    @State private var showGenerateStructure = false
    @State private var generateStructureParentId: UUID? = nil

    init(
        projectId: UUID,
        companyId: UUID,
        projectName: String,
        onDismiss: (() -> Void)? = nil,
        presentBlueprintMarkupInitially: Bool = false
    ) {
        self.projectId = projectId
        self.companyId = companyId
        self.projectName = projectName
        self.onDismiss = onDismiss
        self.presentBlueprintMarkupInitially = presentBlueprintMarkupInitially
        _viewModel = StateObject(wrappedValue: LocationViewModel(projectId: projectId, companyId: companyId))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                header
                displaySegmentSwitcher
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                if !viewModel.locations.isEmpty {
                    searchBar
                }
                Divider()
                content
            }
            .onChange(of: displaySegment) { _, newValue in
                if newValue == .list {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        isBulkMode = false
                        viewModel.clearBulkSelection()
                    }
                }
            }
            
            if isBulkMode && !viewModel.selectedForBulk.isEmpty && displaySegment == .map {
                bulkActionBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .background(Color(.systemGroupedBackground))
        .onAppear {
            guard presentBlueprintMarkupInitially, !didPresentInitialBlueprint else { return }
            didPresentInitialBlueprint = true
            showBlueprintMarkup = true
        }
        .task { await viewModel.load() }
        .alert("Delete Location", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) {
                if let id = locationToDelete {
                    Task { await viewModel.deleteLocation(id: id) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will delete the location and everything inside it.")
        }
        .sheet(item: $detailLocation) { loc in
            LocationDetailSheet(location: loc, viewModel: viewModel)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showBulkCreate) {
            BulkCreateTaskSheet(viewModel: viewModel)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showGenerateStructure) {
            GenerateStructureSheet(
                viewModel: viewModel,
                parentId: generateStructureParentId
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $showBlueprintMarkup) {
            BlueprintMarkupSheet(projectId: projectId, locationViewModel: viewModel)
        }
        .confirmationDialog(
            "Copy Structure to Siblings",
            isPresented: $showDuplicateConfirm,
            titleVisibility: .visible
        ) {
            Button("Copy to All") {
                if let sourceId = duplicateSourceId {
                    Task {
                        let count = await viewModel.duplicateChildrenToSiblings(sourceId: sourceId)
                        duplicateResult = "\(count) locations created"
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let sourceId = duplicateSourceId,
               let source = viewModel.locations.first(where: { $0.id == sourceId }) {
                let childCount = viewModel.locations.filter { $0.parentLocationId == sourceId }.count
                let siblingCount = viewModel.locations.filter {
                    $0.parentLocationId == source.parentLocationId
                        && $0.id != sourceId
                        && $0.locationType == source.locationType
                }.count
                Text("Copy \(childCount) children from \(source.name) to \(siblingCount) sibling \(source.locationTypeEnum.displayName.lowercased())s")
            }
        }
        .alert("Done", isPresented: .init(
            get: { duplicateResult != nil },
            set: { if !$0 { duplicateResult = nil } }
        )) {
            Button("OK") { duplicateResult = nil }
        } message: {
            Text(duplicateResult ?? "")
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            if let onDismiss {
                Button { onDismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 30, height: 30)
                        .background(Color(.systemGray5), in: Circle())
                }
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(projectName)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text("Locations")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
            }

            Spacer()

            if !viewModel.locations.isEmpty, displaySegment == .map {
                if isBulkMode {
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            isBulkMode = false
                            viewModel.clearBulkSelection()
                        }
                    } label: {
                        Text("Done")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.blue)
                    }
                } else {
                    Menu {
                        Button { withAnimation { viewModel.expandAll() } } label: {
                            Label("Expand All", systemImage: "arrow.down.right.and.arrow.up.left")
                        }
                        Button { withAnimation { viewModel.collapseAll() } } label: {
                            Label("Collapse All", systemImage: "arrow.up.left.and.arrow.down.right")
                        }
                        Divider()
                        Button {
                            generateStructureParentId = nil
                            showGenerateStructure = true
                        } label: {
                            Label("Generate Structure", systemImage: "rectangle.stack.badge.plus")
                        }
                        Divider()
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                isBulkMode = true
                                viewModel.expandAll()
                            }
                        } label: {
                            Label("Select for Tasks", systemImage: "checklist")
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .font(.system(size: 18))
                            .foregroundStyle(.secondary)
                            .frame(width: 34, height: 34)
                    }
                }
            }

            if !isBulkMode {
                Button {
                    generateStructureParentId = nil
                    showGenerateStructure = true
                } label: {
                    Image(systemName: "rectangle.stack.badge.plus")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                        .frame(width: 34, height: 34)
                        .background(Color(.systemGray5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .accessibilityLabel("Generate Structure")

                Button {
                    showBlueprintMarkup = true
                } label: {
                    Image(systemName: "pencil.and.ruler.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                        .frame(width: 34, height: 34)
                        .background(Color(.systemGray5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }

            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    displaySegment = .map
                    isAddingRoot = true
                }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Map / List switcher (matches `WarehouseView` / `TasksView` capsule style)

    private var displaySegmentSwitcher: some View {
        ZStack {
            Capsule(style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))

            Capsule(style: .continuous)
                .fill(Color.blue)
                .matchedGeometryEffect(id: displaySegment, in: segmentNamespace, properties: .frame, isSource: false)

            HStack(spacing: 0) {
                ForEach(DisplaySegment.allCases, id: \.self) { segment in
                    Button {
                        withAnimation(.interactiveSpring(response: 0.32, dampingFraction: 0.86, blendDuration: 0.2)) {
                            displaySegment = segment
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: segment.icon)
                                .font(.system(size: 14, weight: .medium))
                            Text(segment.rawValue)
                                .font(.system(size: 13, weight: .semibold))
                                .lineLimit(1)
                        }
                        .foregroundColor(displaySegment == segment ? .white : .primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: segmentControlHeight - 8)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .matchedGeometryEffect(id: segment, in: segmentNamespace, properties: .frame, isSource: true)
                }
            }
        }
        .padding(4)
        .frame(maxWidth: .infinity)
        .frame(height: segmentControlHeight)
    }

    // MARK: - Search

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14))
                .foregroundStyle(Color(.tertiaryLabel))
            TextField("Search locations", text: $viewModel.searchText)
                .font(.system(size: 15))
                .textFieldStyle(.plain)
            if !viewModel.searchText.isEmpty {
                Button {
                    viewModel.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(Color(.tertiaryLabel))
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading && viewModel.locations.isEmpty {
            Spacer()
            ProgressView()
                .scaleEffect(1.1)
            Spacer()
        } else if viewModel.locations.isEmpty && !isAddingRoot {
            emptyState
        } else if displaySegment == .map {
            tree
        } else {
            locationsListByType
        }
    }

    // MARK: - List (by type)

    private var listSections: [(type: LocationType, items: [LocationWithProgress])] {
        let q = viewModel.searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered: [LocationWithProgress]
        if q.isEmpty {
            filtered = viewModel.locations
        } else {
            filtered = viewModel.locations.filter { loc in
                loc.name.lowercased().contains(q)
                    || ((loc.code?.lowercased().contains(q)) ?? false)
            }
        }
        return LocationType.allCases.compactMap { type -> (LocationType, [LocationWithProgress])? in
            let items = filtered
                .filter { $0.locationTypeEnum == type }
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            guard !items.isEmpty else { return nil }
            return (type, items)
        }
    }

    private func parentPathLabel(for loc: LocationWithProgress) -> String? {
        var names: [String] = []
        var pid = loc.parentLocationId
        var safety = 0
        while let id = pid, safety < 64, let parent = viewModel.locations.first(where: { $0.id == id }) {
            names.insert(parent.name, at: 0)
            pid = parent.parentLocationId
            safety += 1
        }
        return names.isEmpty ? nil : names.joined(separator: " › ")
    }

    private var locationsListByType: some View {
        Group {
            if listSections.isEmpty {
                Spacer()
                ContentUnavailableView(
                    "No Locations",
                    systemImage: "magnifyingglass",
                    description: Text(viewModel.searchText.isEmpty ? "Add locations in Map view." : "Try a different search.")
                )
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                        ForEach(listSections, id: \.type) { section in
                            Section {
                                ForEach(section.items) { loc in
                                    locationListRow(loc)
                                }
                            } header: {
                                HStack(spacing: 8) {
                                    Image(systemName: section.type.icon)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(section.type.color)
                                    Text(section.type.displayName)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Text("\(section.items.count)")
                                        .font(.system(size: 12, weight: .medium, design: .rounded))
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(.systemGroupedBackground))
                            }
                        }
                    }
                    .padding(.bottom, 100)
                }
            }
        }
    }

    private func locationListRow(_ loc: LocationWithProgress) -> some View {
        Button {
            detailLocation = loc
        } label: {
            HStack(spacing: 10) {
                Image(systemName: loc.locationTypeEnum.icon)
                    .font(.system(size: 14))
                    .foregroundStyle(loc.locationTypeEnum.color)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.fullLabel)
                        .font(.system(size: 15))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let path = parentPathLabel(for: loc) {
                        Text(path)
                            .font(.system(size: 11))
                            .foregroundStyle(Color(.tertiaryLabel))
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                if loc.totalTasks > 0 {
                    let pct = loc.progressPercent
                    HStack(spacing: 3) {
                        Circle()
                            .fill(pct >= 100 ? Color.green : pct >= 50 ? Color.blue : Color.orange)
                            .frame(width: 5, height: 5)
                        Text("\(loc.completedTasks)/\(loc.totalTasks)")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color(.systemGray6), in: Capsule())
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color(.tertiaryLabel))
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tree

    private var tree: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if isAddingRoot {
                    InlineAddRow(
                        parentId: nil,
                        depth: 0,
                        viewModel: viewModel,
                        onDone: { withAnimation { isAddingRoot = false } }
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                ForEach(viewModel.filteredNodes) { node in
                    LocationRowView(
                        viewModel: viewModel,
                        node: node,
                        isBulkMode: isBulkMode,
                        renamingId: $renamingId,
                        renameText: $renameText,
                        addingUnderParent: $addingUnderParent,
                        locationToDelete: $locationToDelete,
                        showDeleteConfirm: $showDeleteConfirm,
                        detailLocation: $detailLocation,
                        duplicateSourceId: $duplicateSourceId,
                        showDuplicateConfirm: $showDuplicateConfirm,
                        showGenerateStructure: $showGenerateStructure,
                        generateStructureParentId: $generateStructureParentId
                    )
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .padding(.bottom, 100)
        }
    }

    // MARK: - Bulk Action Bar
    
    private var bulkActionBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text("\(viewModel.selectedForBulk.count) selected")
                    .font(.system(size: 15, weight: .semibold))
                Text("Create a task for each selected location")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Button {
                showBulkCreate = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 14))
                    Text("Create Tasks")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.accentColor, in: Capsule())
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) { Divider() }
    }
    
    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "building.2")
                .font(.system(size: 48, weight: .thin))
                .foregroundStyle(.quaternary)

            VStack(spacing: 4) {
                Text("No Locations Yet")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                Text("Add buildings, levels, and units to\norganize this project.")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    isAddingRoot = true
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                    Text("Add Location")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(Color.accentColor, in: Capsule())
            }

            Text("or").font(.system(size: 12)).foregroundStyle(.quaternary)

            Button {
                generateStructureParentId = nil
                showGenerateStructure = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "rectangle.stack.badge.plus")
                        .font(.system(size: 12))
                    Text("Generate Structure")
                        .font(.system(size: 14, weight: .medium))
                }
                .foregroundStyle(Color.accentColor)
            }

            Text("Create floors, units & rooms in bulk")
                .font(.system(size: 12))
                .foregroundStyle(.quaternary)

            Spacer()
        }
        .padding(.horizontal, 32)
    }
}

// MARK: - Location Row

private struct LocationRowView: View {
    @ObservedObject var viewModel: LocationViewModel
    let node: LocationTreeNode
    let isBulkMode: Bool
    @Binding var renamingId: UUID?
    @Binding var renameText: String
    @Binding var addingUnderParent: UUID?
    @Binding var locationToDelete: UUID?
    @Binding var showDeleteConfirm: Bool
    @Binding var detailLocation: LocationWithProgress?
    @Binding var duplicateSourceId: UUID?
    @Binding var showDuplicateConfirm: Bool
    @Binding var showGenerateStructure: Bool
    @Binding var generateStructureParentId: UUID?

    private var isExpanded: Bool { viewModel.expandedIds.contains(node.location.id) }
    private var isRenaming: Bool { renamingId == node.location.id }
    private var isSelected: Bool { viewModel.selectedForBulk.contains(node.location.id) }
    private var loc: LocationWithProgress { node.location }

    var body: some View {
        VStack(spacing: 0) {
            rowContent
                .padding(.vertical, 8)
                .padding(.horizontal, 8)
                .contentShape(Rectangle())
                .onTapGesture {
                    if isBulkMode {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            viewModel.toggleBulkSelection(loc.id)
                        }
                    } else if node.location.hasChildren {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            viewModel.toggleExpanded(loc.id)
                        }
                    } else {
                        detailLocation = loc
                    }
                }
                .contextMenu { contextMenuItems }

            if addingUnderParent == loc.id {
                InlineAddRow(
                    parentId: loc.id,
                    depth: node.depth + 1,
                    viewModel: viewModel,
                    onDone: { withAnimation { addingUnderParent = nil } }
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if isExpanded {
                ForEach(node.children) { child in
                    LocationRowView(
                        viewModel: viewModel,
                        node: child,
                        isBulkMode: isBulkMode,
                        renamingId: $renamingId,
                        renameText: $renameText,
                        addingUnderParent: $addingUnderParent,
                        locationToDelete: $locationToDelete,
                        showDeleteConfirm: $showDeleteConfirm,
                        detailLocation: $detailLocation,
                        duplicateSourceId: $duplicateSourceId,
                        showDuplicateConfirm: $showDuplicateConfirm,
                        showGenerateStructure: $showGenerateStructure,
                        generateStructureParentId: $generateStructureParentId
                    )
                }
            }
        }
    }

    private var rowContent: some View {
        HStack(spacing: 6) {
            if isBulkMode {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(isSelected ? Color.accentColor : Color(.tertiaryLabel))
                    .frame(width: 22)
            }
            
            indentGuides

            chevron
                .frame(width: 16)

            Image(systemName: loc.locationTypeEnum.icon)
                .font(.system(size: 14))
                .foregroundStyle(loc.locationTypeEnum.color)
                .frame(width: 22)

            nameSection

            Spacer(minLength: 4)

            trailingBadges
        }
    }

    @ViewBuilder
    private var indentGuides: some View {
        if node.depth > 0 {
            HStack(spacing: 0) {
                ForEach(0..<node.depth, id: \.self) { _ in
                    Color(.systemGray4).opacity(0.5)
                        .frame(width: 1)
                        .padding(.leading, 14)
                }
            }
        }
    }

    @ViewBuilder
    private var chevron: some View {
        if loc.hasChildren {
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Color(.tertiaryLabel))
                .rotationEffect(.degrees(isExpanded ? 90 : 0))
        } else {
            Color.clear
        }
    }

    @ViewBuilder
    private var nameSection: some View {
        if isRenaming {
            TextField("Name", text: $renameText, onCommit: {
                let trimmed = renameText.trimmingCharacters(in: .whitespaces)
                if !trimmed.isEmpty {
                    Task {
                        await viewModel.updateLocation(
                            id: loc.id,
                            update: LocationUpdate(name: trimmed)
                        )
                    }
                }
                renamingId = nil
            })
            .font(.system(size: 15))
            .textFieldStyle(.plain)
            .onAppear { renameText = loc.name }
        } else {
            VStack(alignment: .leading, spacing: 1) {
                Text(loc.name)
                    .font(.system(size: 15))
                    .lineLimit(1)
                if loc.hasChildren {
                    Text("\(loc.childCount) \(loc.childCount == 1 ? "item" : "items")")
                        .font(.system(size: 11))
                        .foregroundStyle(Color(.tertiaryLabel))
                }
            }
        }
    }

    @ViewBuilder
    private var trailingBadges: some View {
        HStack(spacing: 6) {
            if loc.totalTasks > 0 {
                let pct = loc.progressPercent
                HStack(spacing: 3) {
                    Circle()
                        .fill(pct >= 100 ? .green : pct >= 50 ? .blue : .orange)
                        .frame(width: 5, height: 5)
                    Text("\(loc.completedTasks)/\(loc.totalTasks)")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color(.systemGray6), in: Capsule())
            }

            if loc.geometryX != nil {
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.green)
            }

            if loc.hasChildren {
                Button {
                    detailLocation = loc
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 14))
                        .foregroundStyle(Color(.tertiaryLabel))
                }
            }
        }
    }

    private var hasSiblingsWithSameType: Bool {
        guard loc.hasChildren else { return false }
        return viewModel.locations.contains {
            $0.parentLocationId == loc.parentLocationId
                && $0.id != loc.id
                && $0.locationType == loc.locationType
        }
    }

    @ViewBuilder
    private var contextMenuItems: some View {
        Button { detailLocation = loc } label: {
            Label("Details & Files", systemImage: "doc.on.doc")
        }
        if isBulkMode && loc.hasChildren {
            Button { viewModel.selectAllChildren(of: loc.id) } label: {
                Label("Select All Inside", systemImage: "checkmark.circle")
            }
        }
        if !isBulkMode {
            Button { addingUnderParent = loc.id } label: {
                Label("Add Inside", systemImage: "plus")
            }
            Button {
                generateStructureParentId = loc.id
                showGenerateStructure = true
            } label: {
                Label("Generate Inside", systemImage: "rectangle.stack.badge.plus")
            }
            if hasSiblingsWithSameType {
                Button {
                    duplicateSourceId = loc.id
                    showDuplicateConfirm = true
                } label: {
                    Label("Copy Children to Other \(loc.locationTypeEnum.displayName)s", systemImage: "doc.on.doc.fill")
                }
            }
            Button { renamingId = loc.id } label: {
                Label("Rename", systemImage: "pencil")
            }
            Divider()
            Button(role: .destructive) {
                locationToDelete = loc.id
                showDeleteConfirm = true
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}

// MARK: - Inline Add Row

struct InlineAddRow: View {
    let parentId: UUID?
    let depth: Int
    @ObservedObject var viewModel: LocationViewModel
    let onDone: () -> Void
    var onLocationsCreated: (([UUID]) -> Void)? = nil

    @State private var text = ""
    @State private var selectedType: LocationType = .zone
    @State private var isSaving = false
    @FocusState private var isFocused: Bool

    private var preview: [String] {
        viewModel.parseLocationInput(text)
    }

    private var parentType: LocationType? {
        guard let pid = parentId else { return nil }
        return viewModel.locations.first { $0.id == pid }?.locationTypeEnum
    }

    private var suggestedTypes: [LocationType] {
        if let pt = parentType {
            let allowed = pt.allowedChildTypes
            return allowed.isEmpty ? LocationType.allCases : allowed
        }
        return [.site, .building, .zone, .area]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if depth > 0 {
                    HStack(spacing: 0) {
                        ForEach(0..<depth, id: \.self) { _ in
                            Color(.systemGray4).opacity(0.5)
                                .frame(width: 1)
                                .padding(.leading, 14)
                        }
                    }
                }

                Image(systemName: selectedType.icon)
                    .font(.system(size: 14))
                    .foregroundStyle(selectedType.color)
                    .frame(width: 22)

                TextField("Units 401-429", text: $text)
                    .font(.system(size: 15))
                    .textFieldStyle(.plain)
                    .focused($isFocused)
                    .submitLabel(.done)
                    .onSubmit { save() }

                if isSaving {
                    ProgressView().scaleEffect(0.7)
                } else {
                    Button(action: save) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(text.trimmingCharacters(in: .whitespaces).isEmpty ? Color(.systemGray4) : Color.accentColor)
                    }
                    .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                Button(action: onDone) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(.tertiaryLabel))
                        .frame(width: 22, height: 22)
                        .background(Color(.systemGray5), in: Circle())
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 8)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(suggestedTypes, id: \.self) { type in
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) { selectedType = type }
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: type.icon)
                                    .font(.system(size: 9))
                                Text(type.displayName)
                                    .font(.system(size: 11, weight: selectedType == type ? .semibold : .regular))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                selectedType == type
                                    ? type.color.opacity(0.12)
                                    : Color(.systemGray6),
                                in: Capsule()
                            )
                            .foregroundStyle(selectedType == type ? type.color : .secondary)
                        }
                    }
                }
                .padding(.leading, CGFloat(depth * 14) + 36)
                .padding(.trailing, 8)
            }

            if preview.count > 1 {
                HStack(spacing: 4) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 9))
                    Text("\(preview.count) locations: \(preview.prefix(5).joined(separator: ", "))\(preview.count > 5 ? " ..." : "")")
                        .font(.system(size: 11))
                }
                .foregroundStyle(.secondary)
                .padding(.leading, CGFloat(depth * 14) + 36)
                .padding(.bottom, 4)
            }
        }
        .background(Color.accentColor.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onAppear {
            if let first = suggestedTypes.first {
                selectedType = first
            }
            isFocused = true
        }
    }

    private func save() {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        isSaving = true

        Task {
            let ids = await viewModel.quickAdd(input: trimmed, type: selectedType, parentId: parentId)
            text = ""
            isSaving = false
            if !ids.isEmpty {
                onLocationsCreated?(ids)
            }
        }
    }
}

// MARK: - Bulk Create Task Sheet

struct BulkCreateTaskSheet: View {
    @ObservedObject var viewModel: LocationViewModel
    @Environment(\.dismiss) private var dismiss
    
    @State private var title = ""
    @State private var description = ""
    @State private var priority: FezerTaskPriority = .medium
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var showSuccess = false
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 8) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(.green)
                        Text("\(viewModel.selectedForBulk.count) locations selected")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Task Title")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        TextField("e.g. Paint walls", text: $title)
                            .font(.body)
                            .textFieldStyle(.plain)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(.tertiarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Description")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        TextField("Optional description", text: $description, axis: .vertical)
                            .font(.body)
                            .textFieldStyle(.plain)
                            .padding(12)
                            .background(Color(.tertiarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .lineLimit(2...4)
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Priority")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 0) {
                            ForEach(FezerTaskPriority.allCases, id: \.self) { p in
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) { priority = p }
                                } label: {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(p.priorityColor)
                                            .frame(width: 10, height: 10)
                                        Text(p.displayName)
                                            .font(.system(size: 13, weight: .medium))
                                    }
                                    .foregroundColor(priority == p ? .white : .primary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 38)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(priority == p ? Color.blue : Color.clear)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(3)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    
                    if let error = errorMessage {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                            Text(error)
                                .font(.callout)
                                .foregroundStyle(.red)
                        }
                        .padding(12)
                        .background(Color.red.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Create Tasks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await createTasks() }
                    } label: {
                        if isSaving {
                            ProgressView().scaleEffect(0.8)
                        } else {
                            Text("Create \(viewModel.selectedForBulk.count)")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || isSaving)
                }
            }
            .alert("Tasks Created", isPresented: $showSuccess) {
                Button("OK") {
                    viewModel.clearBulkSelection()
                    dismiss()
                }
            } message: {
                Text("\(viewModel.selectedForBulk.count) tasks created successfully.")
            }
        }
    }
    
    private func createTasks() async {
        isSaving = true
        errorMessage = nil
        do {
            let _ = try await viewModel.bulkCreateTasks(
                title: title.trimmingCharacters(in: .whitespaces),
                description: description.isEmpty ? nil : description,
                priority: priority
            )
            showSuccess = true
        } catch {
            errorMessage = error.localizedDescription
        }
        isSaving = false
    }
}

