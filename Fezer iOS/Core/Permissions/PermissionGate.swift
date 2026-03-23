import SwiftUI

// MARK: - View Modifier

/// Hides or disables content based on a required permission.
///
/// ```swift
/// Button("Add Tool") { … }
///     .requiresPermission(.inventoryAdd)
///
/// Button("Delete Org") { … }
///     .requiresPermission(.orgDelete, in: .organization(id: orgId), behavior: .disable)
/// ```
private struct PermissionGateModifier: ViewModifier {
    @ObservedObject private var engine = PermissionEngine.shared

    let permission: Permission
    let scope: PermissionScope
    let behavior: PermissionGateBehavior

    func body(content: Content) -> some View {
        let allowed = engine.can(permission, in: scope)

        switch behavior {
        case .hide:
            if allowed { content }

        case .disable:
            content
                .disabled(!allowed)
                .opacity(allowed ? 1 : 0.35)

        case .blur:
            content
                .blur(radius: allowed ? 0 : 6)
                .allowsHitTesting(allowed)
        }
    }
}

enum PermissionGateBehavior {
    case hide
    case disable
    case blur
}

extension View {

    /// Gates this view behind a permission check.
    /// - Parameters:
    ///   - permission: The capability required.
    ///   - scope: Scope to check against (defaults to `.global`).
    ///   - behavior: How to handle insufficient permissions.
    func requiresPermission(
        _ permission: Permission,
        in scope: PermissionScope = .global,
        behavior: PermissionGateBehavior = .hide
    ) -> some View {
        modifier(PermissionGateModifier(permission: permission, scope: scope, behavior: behavior))
    }
}

// MARK: - Conditional Container

/// Shows one of two views depending on a permission.
///
/// ```swift
/// PermissionGate(.orgManageMembers) {
///     Button("Add Member") { … }
/// } denied: {
///     Text("Ask your admin to add members")
///         .foregroundStyle(.secondary)
/// }
/// ```
struct PermissionGate<Allowed: View, Denied: View>: View {
    @ObservedObject private var engine = PermissionEngine.shared

    let permission: Permission
    let scope: PermissionScope
    let allowed: () -> Allowed
    let denied: () -> Denied

    init(
        _ permission: Permission,
        in scope: PermissionScope = .global,
        @ViewBuilder allowed: @escaping () -> Allowed,
        @ViewBuilder denied: @escaping () -> Denied
    ) {
        self.permission = permission
        self.scope = scope
        self.allowed = allowed
        self.denied = denied
    }

    var body: some View {
        if engine.can(permission, in: scope) {
            allowed()
        } else {
            denied()
        }
    }
}

extension PermissionGate where Denied == EmptyView {
    init(
        _ permission: Permission,
        in scope: PermissionScope = .global,
        @ViewBuilder allowed: @escaping () -> Allowed
    ) {
        self.permission = permission
        self.scope = scope
        self.allowed = allowed
        self.denied = { EmptyView() }
    }
}
