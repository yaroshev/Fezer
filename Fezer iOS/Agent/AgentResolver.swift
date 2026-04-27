import Foundation

// ============================================================================
// AGENT RESOLVER — Turns fuzzy names into concrete UUIDs.
// ============================================================================
//
// Resolution order per ref:
//   1. Check if hint is already a UUID → use directly
//   2. Search cached schema data (members, recentObjects) → no DB hit
//   3. Fallback: org-scoped search via Store → single DB query
//
// All refs resolve in PARALLEL via TaskGroup. No sequential bottleneck.
// User fallback is org-scoped (never resolves users outside the org).
// Errors are reported, not swallowed.
// ============================================================================

enum AgentResolver {

    static func resolve(
        _ intent: AgentIntent,
        context: AgentContext,
        schema: AgentSchema
    ) async -> ResolvedIntent {
        guard let refs = intent.resolve, !refs.isEmpty else {
            return ResolvedIntent(action: intent.action, params: intent.params, resolved: [:])
        }

        let resolved = await withTaskGroup(of: (String, ResolvedValue).self) { group in
            for (key, ref) in refs {
                group.addTask {
                    await (key, resolveRef(ref, context: context, schema: schema))
                }
            }
            var result: [String: ResolvedValue] = [:]
            for await (key, value) in group {
                result[key] = value
            }
            return result
        }

        return ResolvedIntent(action: intent.action, params: intent.params, resolved: resolved)
    }

    static func resolveDisambiguation(
        _ original: ResolvedIntent,
        picks: [String: UUID]
    ) -> ResolvedIntent {
        var updated = original.resolved
        for (key, pickedId) in picks {
            if case .ambiguous(let candidates) = updated[key],
               let chosen = candidates.first(where: { $0.id == pickedId }) {
                updated[key] = .id(chosen.id, displayName: chosen.name)
            }
        }
        return ResolvedIntent(action: original.action, params: original.params, resolved: updated)
    }

    // MARK: - Single ref resolution

    private static func resolveRef(
        _ ref: AgentRef,
        context: AgentContext,
        schema: AgentSchema
    ) async -> ResolvedValue {
        if let uuid = UUID(uuidString: ref.hint) {
            return resolveKnownUUID(uuid, domain: ref.domain, schema: schema)
        }

        switch ref.domain {
        case .user:
            return await resolveUser(hint: ref.hint, context: context, schema: schema)
        case .object:
            let objType = ref.objectType.flatMap(V2ObjectType.init(rawValue:))
            return await resolveObject(hint: ref.hint, type: objType, schema: schema)
        case .org:
            return .notFound(query: ref.hint)
        }
    }

    private static func resolveKnownUUID(
        _ uuid: UUID,
        domain: RefDomain,
        schema: AgentSchema
    ) -> ResolvedValue {
        switch domain {
        case .user:
            if let m = schema.members.first(where: { $0.userId == uuid }) {
                return .id(uuid, displayName: m.user?.displayName ?? "User")
            }
            return .id(uuid, displayName: "User")
        case .object:
            if let obj = schema.recentObjects.first(where: { $0.id == uuid }) {
                return .id(uuid, displayName: obj.name)
            }
            return .id(uuid, displayName: "Object")
        case .org:
            return .id(uuid, displayName: "Organization")
        }
    }

    // MARK: - User resolution (org-scoped)

    private static func resolveUser(
        hint: String,
        context: AgentContext,
        schema: AgentSchema
    ) async -> ResolvedValue {
        let lower = hint.lowercased()

        let cached = schema.members.filter { m in
            guard let u = m.user else { return false }
            let full = u.displayName.lowercased()
            let first = u.firstName?.lowercased() ?? ""
            let last = u.lastName?.lowercased() ?? ""
            return full.contains(lower) || first.contains(lower) || last.contains(lower)
        }

        if cached.count == 1, let m = cached.first {
            return .id(m.userId, displayName: m.user?.displayName ?? "User")
        }
        if cached.count > 1 {
            return .ambiguous(cached.map {
                AgentCandidate(id: $0.userId, name: $0.user?.displayName ?? "User",
                               type: "user", detail: $0.role.rawValue)
            })
        }

        do {
            let fresh = try await Store.shared.members(orgId: context.orgId)
            let matched = fresh.filter { m in
                guard let u = m.user else { return false }
                let full = u.displayName.lowercased()
                let first = u.firstName?.lowercased() ?? ""
                let last = u.lastName?.lowercased() ?? ""
                return full.contains(lower) || first.contains(lower) || last.contains(lower)
            }

            if matched.count == 1, let m = matched.first {
                return .id(m.userId, displayName: m.user?.displayName ?? "User")
            }
            if matched.count > 1 {
                return .ambiguous(matched.map {
                    AgentCandidate(id: $0.userId, name: $0.user?.displayName ?? "User",
                                   type: "user", detail: $0.role.rawValue)
                })
            }
        } catch {
            return .notFound(query: "\(hint) (lookup failed: \(error.localizedDescription))")
        }

        return .notFound(query: hint)
    }

    // MARK: - Object resolution

    private static func resolveObject(
        hint: String,
        type: V2ObjectType?,
        schema: AgentSchema
    ) async -> ResolvedValue {
        let lower = hint.lowercased()

        let cached = schema.recentObjects.filter { obj in
            let nameMatch = obj.name.lowercased().contains(lower)
            if let type { return nameMatch && obj.type == type.rawValue }
            return nameMatch
        }

        if cached.count == 1 {
            return .id(cached[0].id, displayName: cached[0].name)
        }
        if cached.count > 1 {
            return .ambiguous(cached.prefix(5).map {
                AgentCandidate(id: $0.id, name: $0.name, type: $0.type, detail: $0.status)
            })
        }

        do {
            let db = try await Store.shared.searchObjects(query: hint, type: type, limit: 5)
            if db.count == 1 {
                return .id(db[0].id, displayName: db[0].name)
            }
            if db.count > 1 {
                return .ambiguous(db.map {
                    AgentCandidate(id: $0.id, name: $0.name, type: $0.type, detail: $0.status)
                })
            }
        } catch {
            return .notFound(query: "\(hint) (search failed: \(error.localizedDescription))")
        }

        return .notFound(query: hint)
    }
}
