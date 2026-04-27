import SwiftUI

/// Inline role picker that appears contextually when adding someone.
/// Designed to feel native—slides in, lets you pick, disappears.
///
/// ```swift
/// OrgRolePickerView(selected: $selectedRole)
/// OrgRolePickerView(selected: $selectedRole, assignerRole: .admin)
/// ```
struct OrgRolePickerView: View {
    @Binding var selected: OrgRole
    var assignerRole: OrgRole? = nil

    private var available: [OrgRole] {
        guard let assigner = assignerRole else { return OrgRole.allCases.filter { $0 != .owner } }
        return assigner.assignableRoles
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("ROLE")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(available) { role in
                    Button {
                        withAnimation(.snappy(duration: 0.2)) { selected = role }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: role.icon)
                                .font(.subheadline)
                                .foregroundStyle(tint(for: role))
                                .frame(width: 24)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(role.displayName)
                                    .font(.subheadline.weight(.medium))
                                Text(role.subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if selected == role {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(tint(for: role))
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if role != available.last {
                        Divider().padding(.leading, 46)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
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

// MARK: - Team Role Picker

struct TeamRolePickerView: View {
    @Binding var selected: TeamRole

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("TEAM ROLE")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(TeamRole.allCases, id: \.rawValue) { role in
                    Button {
                        withAnimation(.snappy(duration: 0.2)) { selected = role }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: role.iconName)
                                .font(.subheadline)
                                .foregroundStyle(role == .leader ? Color.orange : .secondary)
                                .frame(width: 24)

                            Text(role.displayName)
                                .font(.subheadline.weight(.medium))

                            Spacer()

                            if selected == role {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(role == .leader ? Color.orange : .blue)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if role != TeamRole.allCases.last {
                        Divider().padding(.leading, 46)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}

// MARK: - Inventory Role Picker

struct InventoryRolePickerView: View {
    @Binding var selected: InventoryRole

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("INVENTORY ACCESS")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(InventoryRole.allCases) { role in
                    Button {
                        withAnimation(.snappy(duration: 0.2)) { selected = role }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: role.icon)
                                .font(.subheadline)
                                .foregroundStyle(.blue)
                                .frame(width: 24)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(role.displayName)
                                    .font(.subheadline.weight(.medium))
                                Text(role.subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if selected == role {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.blue)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if role != InventoryRole.allCases.last {
                        Divider().padding(.leading, 46)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}

// MARK: - Previews

#Preview("Org Role Picker") {
    struct Preview: View {
        @State private var role: OrgRole = .member
        var body: some View {
            OrgRolePickerView(selected: $role)
                .padding()
                .background(Color(.systemGroupedBackground))
        }
    }
    return Preview()
}
