import SwiftUI

/// Full-screen sheet for managing a specific user's permissions across all scopes.
/// Surfaces contextually from person cards, team detail, etc.
///
/// ```swift
/// .sheet(isPresented: $showPermissions) {
///     PermissionSheet(user: targetUser, companyId: companyId)
/// }
/// ```
struct PermissionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var engine = PermissionEngine.shared

    let user: User
    let companyId: UUID?

    @State private var selectedOrgRole: OrgRole = .member
    @State private var isSaving = false
    @State private var hasChanges = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    header
                    orgSection
                    capabilitiesPreview
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Permissions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if hasChanges {
                        Button("Save") { Task { await save() } }
                            .fontWeight(.semibold)
                            .disabled(isSaving)
                    }
                }
            }
        }
        .onAppear { loadCurrent() }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 14) {
            Circle()
                .fill(Color.blue.opacity(0.1))
                .frame(width: 52, height: 52)
                .overlay {
                    Text(user.displayName.prefix(1).uppercased())
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.blue)
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(user.displayName)
                    .font(.headline)
                Text(user.email)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            RoleBadgeView(role: selectedOrgRole, style: .prominent)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Org Role

    private var orgSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ORGANIZATION ROLE")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(assignableRoles) { role in
                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            selectedOrgRole = role
                            hasChanges = true
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: role.icon)
                                .font(.body)
                                .foregroundStyle(tint(for: role))
                                .frame(width: 28)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(role.displayName)
                                    .font(.subheadline.weight(.medium))
                                Text(role.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if selectedOrgRole == role {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(tint(for: role))
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if role != assignableRoles.last {
                        Divider().padding(.leading, 54)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    // MARK: - Capabilities Preview

    private var capabilitiesPreview: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("WHAT THEY CAN DO")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 0) {
                ForEach(capabilityGroups, id: \.title) { group in
                    HStack(spacing: 10) {
                        Image(systemName: group.icon)
                            .font(.caption)
                            .foregroundStyle(group.granted ? Color.green : Color(.tertiaryLabel))
                            .frame(width: 20)

                        Text(group.title)
                            .font(.subheadline)
                            .foregroundStyle(group.granted ? Color.primary : Color(.tertiaryLabel))

                        Spacer()

                        Image(systemName: group.granted ? "checkmark" : "minus")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(group.granted ? Color.green : Color(.quaternaryLabel))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)

                    if group.title != capabilityGroups.last?.title {
                        Divider().padding(.leading, 44)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    // MARK: - Data

    private struct CapabilityGroup: Hashable {
        let title: String
        let icon: String
        let granted: Bool
    }

    private var capabilityGroups: [CapabilityGroup] {
        let perms = selectedOrgRole.permissions
        return [
            CapabilityGroup(title: "Manage members", icon: "person.2.fill", granted: perms.contains(.orgManageMembers)),
            CapabilityGroup(title: "Manage teams", icon: "person.3.fill", granted: perms.contains(.orgManageTeams)),
            CapabilityGroup(title: "Manage projects", icon: "folder.fill", granted: perms.contains(.orgManageProjects)),
            CapabilityGroup(title: "Manage inventory", icon: "shippingbox.fill", granted: perms.contains(.orgManageInventory)),
            CapabilityGroup(title: "Add & edit inventory items", icon: "plus.rectangle.fill", granted: perms.contains(.inventoryAdd)),
            CapabilityGroup(title: "Check in / out", icon: "arrow.left.arrow.right", granted: perms.contains(.inventoryCheckInOut)),
            CapabilityGroup(title: "Manage tasks", icon: "checklist", granted: perms.contains(.projectManageTasks)),
            CapabilityGroup(title: "View analytics", icon: "chart.bar.fill", granted: perms.contains(.orgViewAnalytics)),
            CapabilityGroup(title: "Invite people", icon: "person.badge.plus", granted: perms.contains(.peopleInvite)),
            CapabilityGroup(title: "Organization settings", icon: "gearshape.fill", granted: perms.contains(.orgManageSettings)),
        ]
    }

    private var assignableRoles: [OrgRole] {
        guard let cid = companyId, let myRole = engine.orgRole(for: cid) else {
            if engine.isDeveloper { return OrgRole.allCases }
            return [.member, .viewer]
        }
        if engine.isDeveloper { return OrgRole.allCases }
        return [myRole] + myRole.assignableRoles
    }

    private func loadCurrent() {
        guard let cid = companyId, let role = engine.orgRole(for: cid) else { return }
        selectedOrgRole = role
    }

    private func save() async {
        guard let cid = companyId else { return }
        isSaving = true
        do {
            try await engine.setOrgRole(selectedOrgRole, for: user.id, in: cid)
            hasChanges = false
        } catch {
            debugLog("[PermissionSheet] save failed: \(error)")
        }
        isSaving = false
    }

    private func tint(for role: OrgRole) -> Color {
        switch role {
        case .owner:     return .orange
        case .admin:     return .purple
        case .member:    return .secondary
        case .fieldCrew: return .blue
        case .viewer:    return .gray
        }
    }
}

#Preview {
    PermissionSheet(
        user: User(id: UUID(), email: "demo@fezer.me", firstName: "Mike", lastName: "Torres", role: .user),
        companyId: UUID()
    )
}
