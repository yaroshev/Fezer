import Foundation

// ============================================================================
// AGENT CONTEXT — Deterministic state assembled before AI sees anything.
// ============================================================================
//
// Built from: AuthManager.currentUser + active org + device sensors.
// Contains zero AI output — only facts the app already knows.
// ============================================================================

struct AgentContext: Sendable {
    let userId: UUID
    let userName: String
    let orgId: UUID
    let orgName: String
    let orgRole: OrgRole
    let timestamp: Date
    let deviceLocation: DeviceLocation?

    struct DeviceLocation: Sendable {
        let latitude: Double
        let longitude: Double
        let label: String?
    }
}

extension AgentContext {
    var locationSnapshot: EventLocationSnapshot? {
        guard let loc = deviceLocation else { return nil }
        return EventLocationSnapshot(
            label: loc.label,
            latitude: loc.latitude,
            longitude: loc.longitude,
            source: V2LocationSource.gps.rawValue,
            recordedAt: timestamp
        )
    }
}
