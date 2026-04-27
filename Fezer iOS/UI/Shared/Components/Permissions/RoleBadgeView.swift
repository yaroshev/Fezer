import SwiftUI

/// Compact, pill-shaped badge that displays a user's role.
/// Tappable variant calls `onTap` to open role editing.
///
/// ```swift
/// RoleBadgeView(role: .manager)
/// RoleBadgeView(role: .owner, style: .prominent)
/// RoleBadgeView(role: .member) { showRolePicker = true }
/// ```
struct RoleBadgeView: View {
    let role: OrgRole
    var style: BadgeStyle = .subtle
    var onTap: (() -> Void)? = nil

    enum BadgeStyle { case subtle, prominent }

    var body: some View {
        Button(action: { onTap?() }) {
            Label(role.displayName, systemImage: role.icon)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(tintColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(tintColor.opacity(style == .prominent ? 0.15 : 0.08))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(onTap == nil)
    }

    private var tintColor: Color {
        switch role {
        case .owner:     return .orange
        case .admin:     return .purple
        case .member:    return .secondary
        case .fieldCrew: return .blue
        case .viewer:    return .gray
        }
    }
}

/// Variant for team roles.
struct TeamRoleBadgeView: View {
    let role: TeamRole
    var onTap: (() -> Void)? = nil

    var body: some View {
        Button(action: { onTap?() }) {
            Label(role.displayName, systemImage: role.iconName)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(role == .leader ? Color.orange : Color.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background((role == .leader ? Color.orange : Color.secondary).opacity(0.08))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(onTap == nil)
    }
}

// MARK: - Previews

#Preview("Org Roles") {
    VStack(spacing: 12) {
        ForEach(OrgRole.allCases) { role in
            RoleBadgeView(role: role, style: .prominent)
        }
    }
    .padding()
}

#Preview("Team Roles") {
    VStack(spacing: 12) {
        TeamRoleBadgeView(role: .leader)
        TeamRoleBadgeView(role: .member)
    }
    .padding()
}
