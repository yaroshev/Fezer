import Foundation

extension Store {

    /// Active `reports_to` edge for this person in the org, if any.
    func activeReportsToEdge(subordinateId: UUID, orgId: UUID) async throws -> Edge? {
        let rows = try await edges(
            subjectId: subordinateId,
            orgId: orgId,
            predicate: .reportsTo,
            activeOnly: true
        )
        return rows.first
    }

    func managerUserId(subordinateId: UUID, orgId: UUID) async throws -> UUID? {
        try await activeReportsToEdge(subordinateId: subordinateId, orgId: orgId)?.targetId
    }

    func directReportUserIds(managerId: UUID, orgId: UUID) async throws -> [UUID] {
        let rows = try await edges(
            targetId: managerId,
            orgId: orgId,
            predicate: .reportsTo,
            activeOnly: true
        )
        return rows.map(\.subjectId)
    }

    /// Walks managers upward from `userId` until the chain ends. Order: top-most ancestor first → … → immediate manager.
    func managerChainAbove(userId: UUID, orgId: UUID, maxHops: Int = 32) async throws -> [UUID] {
        var chain: [UUID] = []
        var current = userId
        var hops = 0
        var seen = Set<UUID>()
        while hops < maxHops {
            guard let mgr = try await managerUserId(subordinateId: current, orgId: orgId) else { break }
            if !seen.insert(mgr).inserted { break }
            chain.append(mgr)
            current = mgr
            hops += 1
        }
        return chain.reversed()
    }

    /// True if setting `subordinateId` → reports to `managerId` would create a cycle.
    func wouldCreateReportingCycle(subordinateId: UUID, managerId: UUID, orgId: UUID) async throws -> Bool {
        var walk = managerId
        var seen = Set<UUID>()
        for _ in 0..<32 {
            if walk == subordinateId { return true }
            if !seen.insert(walk).inserted { return true }
            guard let next = try await managerUserId(subordinateId: walk, orgId: orgId) else { return false }
            walk = next
        }
        return true
    }

    /// Replaces the active reporting line for `subordinateId`. Pass `managerId: nil` to clear.
    func setReportsTo(subordinateId: UUID, managerId: UUID?, orgId: UUID, createdBy: UUID) async throws {
        if let managerId, subordinateId == managerId { return }
        if let managerId, try await wouldCreateReportingCycle(subordinateId: subordinateId, managerId: managerId, orgId: orgId) {
            throw ReportingLineError.wouldCycle
        }
        try await closeActiveEdges(subjectId: subordinateId, predicate: .reportsTo)
        if let managerId {
            let edge = Edge(
                subjectId: subordinateId,
                predicate: .reportsTo,
                targetId: managerId,
                orgId: orgId,
                createdBy: createdBy
            )
            try await insert(edge)
        }
    }
}

enum ReportingLineError: LocalizedError {
    case wouldCycle

    var errorDescription: String? {
        switch self {
        case .wouldCycle:
            return "That reporting line would loop. Clear a link first."
        }
    }
}
