import SwiftUI

/// Create or edit a position. Name, parent, permissions.
struct PositionFormSheet: View {
    let company: Company
    var parentPosition: Position? = nil
    var existingPosition: Position? = nil
    var allPositions: [Position] = []
    var onSave: () -> Void

    @State private var name: String = ""
    @State private var selectedParentId: UUID?
    @State private var selectedPermissions: Set<Permission> = []
    @State private var displayOrder: Int = 0
    @State private var isSaving = false
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss

    private var isEditing: Bool { existingPosition != nil }
    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var availableParents: [Position] {
        allPositions.filter { p in
            p.id != existingPosition?.id && !wouldCreateCycle(parentId: p.id)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Position name", text: $name)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                } header: {
                    Text("Name")
                }

                Section {
                    Picker("Reports to", selection: $selectedParentId) {
                        Text("None (top level)").tag(nil as UUID?)
                        ForEach(availableParents) { p in
                            Text(p.name).tag(p.id as UUID?)
                        }
                    }
                    .pickerStyle(.menu)
                } header: {
                    Text("Hierarchy")
                } footer: {
                    Text("Parent position in the org chart. Leave as None for top-level roles.")
                }

                Section {
                    ForEach(PermissionGroup.allCases, id: \.self) { group in
                        DisclosureGroup(group.title) {
                            ForEach(group.permissions, id: \.self) { perm in
                                Toggle(perm.displayLabel, isOn: Binding(
                                    get: { selectedPermissions.contains(perm) },
                                    set: { on in
                                        if on {
                                            selectedPermissions.insert(perm)
                                        } else {
                                            selectedPermissions.remove(perm)
                                        }
                                    }
                                ))
                                .toggleStyle(SwitchToggleStyle(tint: .accentColor))
                            }
                        }
                    }
                } header: {
                    Text("Permissions")
                } footer: {
                    Text("What someone in this position can do. Empty means no special permissions.")
                }
            }
            .navigationTitle(isEditing ? "Edit Position" : "New Position")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task { await save() }
                    }
                    .fontWeight(.semibold)
                    .disabled(!isValid || isSaving)
                }
            }
            .onAppear { loadFromExisting() }
            .alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) { error = nil }
            } message: {
                if let error { Text(error) }
            }
        }
    }

    private func loadFromExisting() {
        if let p = existingPosition {
            name = p.name
            selectedParentId = p.parentPositionId
            selectedPermissions = Set(p.permissions.compactMap { Permission(rawValue: $0) })
            displayOrder = p.displayOrder
        } else if let parent = parentPosition {
            selectedParentId = parent.id
        }
    }

    private func wouldCreateCycle(parentId: UUID) -> Bool {
        guard let existing = existingPosition else { return false }
        var current: UUID? = parentId
        var depth = 0
        while let id = current, depth < 100 {
            if id == existing.id { return true }
            current = allPositions.first(where: { $0.id == id })?.parentPositionId
            depth += 1
        }
        return false
    }

    private func save() async {
        guard isValid else { return }
        isSaving = true
        error = nil
        do {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let perms = selectedPermissions.map(\.rawValue)

            if var existing = existingPosition {
                existing.parentPositionId = selectedParentId
                existing.name = trimmed
                existing.permissions = perms
                existing.displayOrder = displayOrder
                existing.updatedAt = Date()
                try await PositionService.shared.updatePosition(existing)
            } else {
                _ = try await PositionService.shared.createPosition(
                    companyId: company.id,
                    name: trimmed,
                    parentPositionId: selectedParentId,
                    permissions: perms,
                    displayOrder: displayOrder
                )
            }
            onSave()
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
        isSaving = false
    }
}

// MARK: - Permission Groups

private enum PermissionGroup: String, CaseIterable {
    case organization
    case projects
    case inventory
    case teams
    case people

    var title: String {
        switch self {
        case .organization: return "Organization"
        case .projects: return "Projects"
        case .inventory: return "Inventory"
        case .teams: return "Teams"
        case .people: return "People"
        }
    }

    var permissions: [Permission] {
        switch self {
        case .organization:
            return [.orgManageMembers, .orgManageTeams, .orgManageProjects, .orgManageInventory,
                    .orgManageSettings, .orgViewAnalytics, .orgDelete]
        case .projects:
            return [.projectEdit, .projectDelete, .projectManageTasks, .projectManageTeam,
                    .projectManageDrawings, .projectView]
        case .inventory:
            return [.inventoryAdd, .inventoryEdit, .inventoryDelete, .inventoryCheckInOut,
                    .inventoryAssign, .inventoryView]
        case .teams:
            return [.teamEdit, .teamDelete, .teamManageMembers, .teamView]
        case .people:
            return [.peopleView, .peopleInvite, .peopleManage]
        }
    }
}
