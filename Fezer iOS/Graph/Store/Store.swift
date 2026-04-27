import Foundation

// ============================================================================
// STORE — The single in/out boundary
// ============================================================================
//
// All data flows through here. No service, view, or use case
// touches the database directly. Store delegates to repositories
// which are the only code that knows about Supabase.
//
// Read  = reconstruct truth from the 5 tables
// Write = append truth (objects, events, locations, edges)
//
// Everything outside this boundary is a view.
// ============================================================================

final class Store {
    static let shared = Store()

    private let objectRepo = ObjectRepository()
    private let eventRepo = EventRepository()
    private let edgeRepo = RelationshipRepository()
    private let locationRepo = LocationRepository()
    private let orgRepo = OrganizationRepository()
    private let accessRepo = AccessRepository()

    private init() {}

    // MARK: - Object (WHAT)

    func object(id: UUID) async throws -> Obj? {
        try await objectRepo.get(id: id)
    }

    func object(qrCode: String, type: V2ObjectType? = nil) async throws -> Obj? {
        try await objectRepo.get(qrCode: qrCode, type: type)
    }

    func objects(
        type: V2ObjectType? = nil,
        excludeArchived: Bool = true,
        limit: Int = 50,
        offset: Int = 0
    ) async throws -> [Obj] {
        try await objectRepo.list(type: type, excludeArchived: excludeArchived, limit: limit, offset: offset)
    }

    func objectsVia(predicate: V2RelationshipType, targetId: UUID, type: V2ObjectType? = nil) async throws -> [Obj] {
        try await objectRepo.listVia(predicate: predicate, targetId: targetId, type: type)
    }

    func tools(limit: Int = 50, offset: Int = 0, archived: Bool = false) async throws -> [Obj] {
        try await objectRepo.list(type: .tool, excludeArchived: !archived, limit: limit, offset: offset)
    }

    func supplies(limit: Int = 50, offset: Int = 0) async throws -> [Obj] {
        try await objects(type: .supply, limit: limit, offset: offset)
    }

    func bundles() async throws -> [Obj] {
        try await objects(type: .bundle, limit: 500)
    }

    func categories() async throws -> [Obj] {
        try await objects(type: .category, limit: 500)
    }

    func teams() async throws -> [Obj] {
        try await objects(type: .team, limit: 500)
    }

    func insert(_ obj: Obj) async throws { try await objectRepo.insert(obj) }
    func update(_ obj: Obj) async throws { try await objectRepo.update(obj) }
    func delete(objectId id: UUID) async throws { try await objectRepo.delete(id: id) }

    func checkoutIfAvailable(_ obj: Obj) async throws -> Obj? {
        try await objectRepo.checkoutIfAvailable(obj)
    }

    // MARK: - Tasks (Objects with type=task)

    func tasks(limit: Int = 50, offset: Int = 0) async throws -> [Obj] {
        try await objects(type: .task, excludeArchived: true, limit: limit, offset: offset)
    }

    func sites(limit: Int = 500) async throws -> [Obj] {
        try await objects(type: .site, limit: limit)
    }

    func taskCategories() async throws -> [Obj] {
        try await objects(type: .taskCategory, limit: 500)
    }

    func checklists(taskId: UUID) async throws -> [Obj] {
        try await objectsVia(predicate: .childOf, targetId: taskId, type: .checklistItem)
    }

    // MARK: - Projects

    func projects(limit: Int = 500, includeArchived: Bool = false) async throws -> [Obj] {
        try await objects(type: .project, excludeArchived: !includeArchived, limit: limit)
    }

    /// Projects for one org (e.g. map + creates scoped to active company profile).
    func projects(orgId: UUID, includeArchived: Bool = false, limit: Int = 500) async throws -> [Obj] {
        try await objectRepo.list(
            orgId: orgId,
            type: .project,
            excludeArchived: !includeArchived,
            limit: limit
        )
    }

    /// Objects of one type in a single org (bundles, tools, supplies — plan/inventory pickers).
    func objects(inOrgId orgId: UUID, type: V2ObjectType, excludeArchived: Bool = true, limit: Int = 2000) async throws -> [Obj] {
        try await objectRepo.list(
            orgId: orgId,
            type: type,
            excludeArchived: excludeArchived,
            limit: limit
        )
    }

    /// Site objects (`type=site`) for one org — offices, yards, warehouses, etc.
    func sites(orgId: UUID, limit: Int = 500) async throws -> [Obj] {
        try await objectRepo.list(orgId: orgId, type: .site, excludeArchived: true, limit: limit)
    }

    /// Full-text-ish search on project name and common meta fields (`location`, `description`).
    func searchProjects(query: String, includeArchived: Bool = false, limit: Int = 200) async throws -> [Obj] {
        try await objectRepo.searchProjects(query: query, includeArchived: includeArchived, limit: limit)
    }

    @discardableResult
    func createProject(
        id: UUID? = nil,
        name: String, orgId: UUID,
        description: String? = nil,
        location: String? = nil,
        managerId: UUID? = nil,
        createdBy: UUID,
        isActive: Bool = true
    ) async throws -> Obj {
        let status: V2ObjectStatus = isActive ? .active : .archived
        let obj = Obj(
            id: id ?? UUID(), orgId: orgId, type: .project, name: name,
            status: status,
            meta: [String: JSONValue].compact([
                "description": .from(description),
                "location": .from(location),
                "manager_id": .from(managerId),
            ]),
            createdBy: createdBy
        )
        try await insert(obj)
        return obj
    }

    /// Updates the display label for the “unassigned” drawings bucket (`meta.unassigned_phase_label` on the project object).
    func updateProjectUnassignedPhaseLabel(projectId: UUID, label: String?) async throws {
        guard var obj = try await object(id: projectId), obj.isProject else {
            throw StoreProjectSpatialError.notFound
        }
        if let label, !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            obj.unassignedPhaseLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            obj.meta.put("unassigned_phase_label", .null)
        }
        obj.updatedAt = Date()
        try await update(obj)
    }

    // MARK: - Event (WHEN)

    func events(objectId: UUID, type: V2EventType? = nil, limit: Int = 50, offset: Int = 0) async throws -> [Evt] {
        try await eventRepo.list(objectId: objectId, type: type, limit: limit, offset: offset)
    }

    func events(orgId: UUID, type: V2EventType? = nil, limit: Int = 50) async throws -> [Evt] {
        try await eventRepo.list(orgId: orgId, type: type, limit: limit)
    }

    /// Events in a time window (e.g. one calendar day).
    func events(
        orgId: UUID,
        type: V2EventType,
        objectId: UUID? = nil,
        occurredAfter: Date?,
        occurredBefore: Date?,
        limit: Int = 500
    ) async throws -> [Evt] {
        try await eventRepo.list(
            orgId: orgId, type: type, objectId: objectId,
            occurredAfter: occurredAfter, occurredBefore: occurredBefore, limit: limit
        )
    }

    func events(type: V2EventType, actorId: UUID? = nil, limit: Int = 200) async throws -> [Evt] {
        try await eventRepo.list(type: type, actorId: actorId, limit: limit)
    }

    func events(actorId: UUID, excludingTypes: [String], limit: Int = 100) async throws -> [Evt] {
        try await eventRepo.list(actorId: actorId, excludingTypes: excludingTypes, limit: limit)
    }

    func insert(_ evt: Evt) async throws { try await eventRepo.insert(evt) }

    func updateEventPayload(eventId: UUID, payload: [String: JSONValue]) async throws {
        try await eventRepo.updatePayload(id: eventId, payload: payload)
    }

    // MARK: - Relationship (CONNECTIONS)

    func edges(
        subjectId: UUID? = nil, targetId: UUID? = nil, orgId: UUID? = nil,
        predicate: V2RelationshipType? = nil, activeOnly: Bool = true
    ) async throws -> [Edge] {
        try await edgeRepo.list(
            subjectId: subjectId, targetId: targetId, orgId: orgId,
            predicate: predicate, activeOnly: activeOnly
        )
    }

    func insert(_ edge: Edge) async throws { try await edgeRepo.insert(edge) }
    func close(_ edgeId: UUID) async throws { try await edgeRepo.close(id: edgeId) }

    func closeActiveEdges(subjectId: UUID, predicate: V2RelationshipType) async throws {
        try await edgeRepo.closeActive(subjectId: subjectId, predicate: predicate)
    }

    func updateEdgeMeta(_ edgeId: UUID, meta: [String: JSONValue]) async throws {
        try await edgeRepo.updateMeta(id: edgeId, meta: meta)
    }

    // MARK: - Location (WHERE)

    func locations(objectId: UUID, limit: Int = 50) async throws -> [Loc] {
        try await locationRepo.list(objectId: objectId, limit: limit)
    }

    func currentLocation(objectId: UUID) async throws -> Loc? {
        try await locationRepo.current(objectId: objectId)
    }

    /// Latest `planned` location row (intended placement), if any.
    func plannedLocation(objectId: UUID) async throws -> Loc? {
        try await locationRepo.latestPlanned(objectId: objectId)
    }

    func insert(_ loc: Loc) async throws { try await locationRepo.insert(loc) }

    // MARK: - Org (TENANCY)

    func ensurePersonalOrgId() async throws -> UUID {
        try await orgRepo.ensurePersonalOrgId()
    }

    func orgs() async throws -> [Org] { try await orgRepo.list() }
    func org(id: UUID) async throws -> Org? { try await orgRepo.get(id: id) }
    func insert(_ org: Org) async throws { try await orgRepo.insert(org) }
    func update(_ org: Org) async throws { try await orgRepo.update(org) }
    func delete(orgId id: UUID) async throws { try await orgRepo.delete(id: id) }

    func members(orgId: UUID) async throws -> [OrgMember] { try await orgRepo.members(orgId: orgId) }
    func memberships(userId: UUID) async throws -> [OrgMember] { try await orgRepo.memberships(userId: userId) }
    func insertMember(orgId: UUID, userId: UUID, role: OrgRole = .member) async throws {
        try await orgRepo.insertMember(orgId: orgId, userId: userId, role: role)
    }
    func hasMembership(orgId: UUID, userId: UUID) async throws -> Bool {
        try await orgRepo.hasMembership(orgId: orgId, userId: userId)
    }
    func updateMemberRole(orgId: UUID, userId: UUID, role: OrgRole) async throws {
        try await orgRepo.updateMemberRole(orgId: orgId, userId: userId, role: role)
    }
    func removeMember(orgId: UUID, userId: UUID) async throws {
        try await orgRepo.removeMember(orgId: orgId, userId: userId)
    }
    func removeMemberships(userId: UUID) async throws {
        try await orgRepo.removeMemberships(userId: userId)
    }

    // MARK: - Cross-org RPCs

    struct ResolvedQR: Decodable {
        let object_id: UUID
        let object_name: String
        let object_type: String
        let object_status: String
        let image_url: String?
        let org_id: UUID
        let org_name: String
        let org_slug: String
        let is_member: Bool
        let has_pending: Bool
    }

    func resolveQR(_ qrCode: String) async throws -> ResolvedQR? {
        guard let row = try await accessRepo.resolveQR(qrCode) else { return nil }
        return ResolvedQR(
            object_id: row.object_id, object_name: row.object_name,
            object_type: row.object_type, object_status: row.object_status,
            image_url: row.image_url, org_id: row.org_id,
            org_name: row.org_name, org_slug: row.org_slug,
            is_member: row.is_member, has_pending: row.has_pending
        )
    }

    func requestAccess(objectId: UUID, message: String? = nil) async throws -> UUID? {
        try await accessRepo.requestAccess(objectId: objectId, message: message)
    }

    /// Ask to join an org (company profile / search). Delegates to `api.request_org_membership`.
    func requestOrgMembership(orgId: UUID, message: String? = nil) async throws -> UUID? {
        try await accessRepo.requestOrgMembership(orgId: orgId, message: message)
    }

    // MARK: - Access Request Admin

    struct AccessRequest: Decodable, Identifiable {
        let id: UUID
        let object_id: UUID
        let org_id: UUID
        let actor_id: UUID
        let payload: AccessRequestPayload
        let occurred_at: Date

        struct AccessRequestPayload: Decodable {
            let status: String?
            let message: String?
        }

        var isPending: Bool { payload.status == "pending" }
    }

    func fetchAccessRequests(orgId: UUID) async throws -> [AccessRequest] {
        try await accessRepo.fetchPendingAccessRequests(orgId: orgId).map { row in
            AccessRequest(
                id: row.id, object_id: row.object_id, org_id: row.org_id,
                actor_id: row.actor_id,
                payload: .init(status: row.payload.status, message: row.payload.message),
                occurred_at: row.occurred_at
            )
        }
    }

    func respondAccessRequest(eventId: UUID, approved: Bool, role: OrgRole = .member) async throws -> Bool {
        try await accessRepo.respondAccessRequest(eventId: eventId, approved: approved, role: role)
    }

    // MARK: - User lookup

    func lookupUser(_ userId: UUID) async throws -> User? {
        try await orgRepo.lookupUser(id: userId)
    }

    func lookupUserByEmail(_ email: String) async throws -> User? {
        try await orgRepo.lookupUser(email: email)
    }

    // MARK: - Search (Agent)

    func searchObjects(query: String, type: V2ObjectType? = nil, limit: Int = 10) async throws -> [Obj] {
        try await objectRepo.searchByName(query, type: type, limit: limit)
    }

    func searchPeople(query: String, limit: Int = 10) async -> [User] {
        await orgRepo.searchPeople(query: query, limit: limit)
    }

    func objectsForProject(_ projectId: UUID, type: V2ObjectType? = nil, limit: Int = 200) async throws -> [Obj] {
        try await objectRepo.listByProject(projectId: projectId, type: type, limit: limit)
    }
}
