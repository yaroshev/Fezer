import SwiftUI

/// Positions define hierarchy and permissions. Navigate, create, edit.
struct PositionsListView: View {
    let company: Company
    var onPositionsChanged: (() -> Void)?

    private let positionService = PositionService.shared
    @ObservedObject private var permissions = PermissionEngine.shared

    @State private var positions: [Position] = []
    @State private var treeNodes: [PositionTreeNode] = []
    @State private var isLoading = true
    @State private var searchText = ""
    @State private var showCreateSheet = false
    @State private var selectedPosition: Position?
    @State private var error: String?
    private var canManage: Bool {
        permissions.can(.orgManageMembers, in: .organization(id: company.id))
    }

    private var filteredTree: [PositionTreeNode] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return treeNodes }
        let flat = positionService.flattenTree(treeNodes)
        let matching = flat.filter { $0.position.name.lowercased().contains(q) }
        return matching
    }

    var body: some View {
        Group {
            if isLoading {
                loadingView
            } else if positions.isEmpty {
                emptyState
            } else {
                content
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Positions")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if canManage {
                    Button {
                        showCreateSheet = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .symbolRenderingMode(.hierarchical)
                    }
                }
            }
        }
        .task { await loadPositions() }
        .refreshable { await loadPositions() }
        .sheet(isPresented: $showCreateSheet) {
            PositionFormSheet(company: company, parentPosition: nil, allPositions: positions) {
                showCreateSheet = false
                Task { await loadPositions() }
                onPositionsChanged?()
            }
        }
        .sheet(item: $selectedPosition) { position in
            PositionDetailSheet(
                company: company,
                position: position,
                allPositions: positions,
                onDismiss: {
                    selectedPosition = nil
                    Task { await loadPositions() }
                    onPositionsChanged?()
                }
            )
        }
        .alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: {
            if let error { Text(error) }
        }
    }

    private var loadingView: some View {
        VStack {
            Spacer()
            ProgressView()
                .scaleEffect(1.2)
                .tint(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "rectangle.3.group")
                .font(.system(size: 56, weight: .ultraLight))
                .foregroundStyle(.quaternary)

            Text("No Positions Yet")
                .font(.title3.weight(.semibold))

            Text("Positions define your company hierarchy and what each role can do. Create one to get started.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)

            if canManage {
                Button {
                    showCreateSheet = true
                } label: {
                    Label("Create Position", systemImage: "plus")
                        .font(.subheadline.weight(.medium))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
                .padding(.top, 8)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var content: some View {
        VStack(spacing: 0) {
            OrgSearchBar(text: $searchText, placeholder: "Search positions")
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

            hierarchyList
        }
    }

    private var hierarchyList: some View {
        List {
            ForEach(filteredTree) { node in
                PositionRowView(
                    node: node,
                    canManage: canManage,
                    onTap: { selectedPosition = node.position }
                )
            }
        }
        .listStyle(.insetGrouped)
    }

}

// MARK: - Position Row

private struct PositionRowView: View {
    let node: PositionTreeNode
    let canManage: Bool
    var onTap: () -> Void

    private let indentPerLevel: CGFloat = 20

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(hierarchyColor.opacity(0.12))
                    .frame(width: 40, height: 40)
                    .overlay {
                        Image(systemName: "person.badge.key")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(hierarchyColor)
                    }

                VStack(alignment: .leading, spacing: 2) {
                    Text(node.position.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)

                    if !node.position.permissions.isEmpty {
                        Text("\(node.position.permissions.count) permission\(node.position.permissions.count == 1 ? "" : "s")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 10)
            .padding(.leading, 12 + CGFloat(node.depth) * indentPerLevel)
        }
        .buttonStyle(.plain)
    }

    private var hierarchyColor: Color {
        switch node.depth {
        case 0: return .blue
        case 1: return .indigo
        case 2: return .purple
        default: return .gray
        }
    }
}

// MARK: - Position Detail Sheet

private struct PositionDetailSheet: View {
    let company: Company
    let position: Position
    let allPositions: [Position]
    var onDismiss: () -> Void

    @ObservedObject private var permissions = PermissionEngine.shared
    @State private var isEditing = false

    private var canManagePositions: Bool {
        permissions.can(.orgManageMembers, in: .organization(id: company.id))
    }
    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    headerCard
                    permissionsCard
                    if let parent = allPositions.first(where: { $0.id == position.parentPositionId }) {
                        reportsToCard(parent: parent)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(position.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        onDismiss()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            isEditing = true
                        } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                        if canManagePositions {
                            Button(role: .destructive) {
                                showDeleteConfirm = true
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $isEditing) {
                PositionFormSheet(company: company, existingPosition: position, allPositions: allPositions) {
                    isEditing = false
                    onDismiss()
                    dismiss()
                }
            }
            .confirmationDialog("Delete Position?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    Task { await deletePosition() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Members with this position will keep it until reassigned.")
            }
        }
    }

    private var headerCard: some View {
        SectionCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    OrgEntityIcon(systemName: "person.badge.key.fill", tint: .blue, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(position.name)
                            .font(.headline)
                        Text("\(position.permissions.count) permission\(position.permissions.count == 1 ? "" : "s")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
        }
    }

    private var permissionsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("PERMISSIONS")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            SectionCard {
                if position.permissions.isEmpty {
                    Text("No permissions assigned")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    FlowLayout(spacing: 6) {
                        ForEach(position.permissions, id: \.self) { p in
                            if let perm = Permission(rawValue: p) {
                                Text(perm.displayLabel)
                                    .font(.caption)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.blue.opacity(0.1))
                                    .foregroundStyle(.blue)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
            }
        }
    }

    private func reportsToCard(parent: Position) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("REPORTS TO")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            SectionCard {
                HStack(spacing: 12) {
                    OrgEntityIcon(systemName: "arrow.up", tint: .secondary, size: 36)
                    Text(parent.name)
                        .font(.subheadline.weight(.medium))
                    Spacer()
                }
            }
        }
    }

    private func deletePosition() async {
        isDeleting = true
        do {
            try await PositionService.shared.deletePosition(id: position.id)
            onDismiss()
            dismiss()
        } catch {
            // Show error
        }
        isDeleting = false
    }
}

// MARK: - Permission Display

extension Permission {
    var displayLabel: String {
        switch self {
        case .orgManageMembers: return "Manage members"
        case .orgManageTeams: return "Manage teams"
        case .orgManageProjects: return "Manage projects"
        case .orgManageInventory: return "Manage inventory"
        case .orgManageSettings: return "Manage settings"
        case .orgViewAnalytics: return "View analytics"
        case .orgDelete: return "Delete org"
        case .projectEdit: return "Edit project"
        case .projectDelete: return "Delete project"
        case .projectManageTasks: return "Manage tasks"
        case .projectManageTeam: return "Manage project team"
        case .projectManageDrawings: return "Manage drawings"
        case .projectView: return "View project"
        case .inventoryAdd: return "Add inventory"
        case .inventoryEdit: return "Edit inventory"
        case .inventoryDelete: return "Delete inventory"
        case .inventoryCheckInOut: return "Check in/out"
        case .inventoryAssign: return "Assign inventory"
        case .inventoryView: return "View inventory"
        case .teamEdit: return "Edit team"
        case .teamDelete: return "Delete team"
        case .teamManageMembers: return "Manage team members"
        case .teamView: return "View team"
        case .peopleView: return "View people"
        case .peopleInvite: return "Invite people"
        case .peopleManage: return "Manage people"
        }
    }
}

// MARK: - Flow Layout

private struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrange(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(proposal: proposal, subviews: subviews)
        for (i, pt) in result.positions.enumerated() {
            subviews[i].place(at: CGPoint(x: bounds.minX + pt.x, y: bounds.minY + pt.y), proposal: .unspecified)
        }
    }

    private func arrange(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, positions: [CGPoint]) {
        let maxWidth = proposal.width ?? .infinity
        var positions: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }

        return (CGSize(width: maxWidth, height: y + rowHeight), positions)
    }
}

// MARK: - Load

private extension PositionsListView {
    func loadPositions() async {
        isLoading = true
        error = nil
        do {
            positions = try await positionService.fetchPositions(companyId: company.id)
            treeNodes = positionService.buildTree(from: positions)
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }
}

#Preview {
    NavigationStack {
        PositionsListView(company: Company(
            id: UUID(),
            name: "Acme Corp",
            isActive: true,
            createdAt: Date(),
            createdBy: UUID(),
            updatedAt: Date(),
            memberCount: 5
        ))
    }
}
