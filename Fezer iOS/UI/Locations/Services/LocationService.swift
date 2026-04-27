import Combine
import Foundation
import Supabase

// MARK: - Location Service Errors
enum LocationError: LocalizedError {
    case fetchFailed(String)
    case createFailed(String)
    case updateFailed(String)
    case deleteFailed(String)
    case uploadFailed(String)
    case bulkCreateFailed(String)

    var errorDescription: String? {
        switch self {
        case .fetchFailed(let msg):     return "Fetch failed: \(msg)"
        case .createFailed(let msg):    return "Create failed: \(msg)"
        case .updateFailed(let msg):    return "Update failed: \(msg)"
        case .deleteFailed(let msg):    return "Delete failed: \(msg)"
        case .uploadFailed(let msg):    return "Upload failed: \(msg)"
        case .bulkCreateFailed(let msg): return "Bulk create failed: \(msg)"
        }
    }
}

// MARK: - Location Service (v2 sites + tasks via `Store`)

class LocationService: ObservableObject {
    static let shared = LocationService()

    private let store = Store.shared
    private let supabase = SupabaseService.shared.supabaseClient.schema("api")

    private init() {}

    private func orgId(forProject projectId: UUID) async throws -> UUID {
        guard let p = try await store.object(id: projectId) else {
            throw LocationError.fetchFailed("Project not found")
        }
        return p.orgId
    }

    private func mergeSiteUpdate(_ u: LocationUpdate, into obj: inout Obj) {
        if let name = u.name { obj.name = name }
        if let code = u.code { obj.code = code }
        if let p = u.parent_location_id, let pid = UUID(uuidString: p) {
            obj.parentSiteId = pid
        }
        if let lt = u.location_type { obj.locationType = lt }
        if let o = u.sort_order { obj.sortOrder = o }
        if let d = u.drawing_id, let did = UUID(uuidString: d) {
            obj.drawingId = did
        }
        if let gx = u.geometry_x { obj.geometryX = gx }
        if let gy = u.geometry_y { obj.geometryY = gy }
        if let gt = u.geometry_type { obj.geometryType = gt }
        if let gd = u.geometry_data { obj.geometryData = gd }
        if let m = u.metadata { obj.siteMetadata = m }
        if let ia = u.is_active {
            obj.status = ia ? V2ObjectStatus.active.rawValue : V2ObjectStatus.archived.rawValue
        }
        obj.updatedAt = Date()
    }

    // MARK: - Fetch Locations (flat list)

    func fetchLocations(projectId: UUID, activeOnly: Bool = true) async throws -> [Location] {
        do {
            let orgId = try await orgId(forProject: projectId)
            let sites = try await store.siteObjects(projectId: projectId, activeOnly: activeOnly)
            return sites.map { Location(obj: $0, projectId: projectId, companyId: orgId) }
        } catch {
            throw LocationError.fetchFailed(error.localizedDescription)
        }
    }

    // MARK: - Fetch Locations with Progress (view)

    func fetchLocationsWithProgress(projectId: UUID, activeOnly: Bool = true) async throws -> [LocationWithProgress] {
        do {
            let companyId = try await orgId(forProject: projectId)
            let sites = try await store.siteObjects(projectId: projectId, activeOnly: activeOnly, limit: 800)
            let tasks = try await store.objectsForProject(projectId, type: .task, limit: 8000)
            return LocationWithProgress.build(
                sites: sites,
                tasks: tasks,
                projectId: projectId,
                companyId: companyId
            )
        } catch {
            throw LocationError.fetchFailed(error.localizedDescription)
        }
    }

    // MARK: - Fetch Single Location

    func fetchLocation(id: UUID) async throws -> Location? {
        do {
            guard let obj = try await store.object(id: id), obj.isSite,
                  let projectId = obj.projectId else {
                return nil
            }
            let orgId = try await orgId(forProject: projectId)
            return Location(obj: obj, projectId: projectId, companyId: orgId)
        } catch {
            throw LocationError.fetchFailed(error.localizedDescription)
        }
    }

    // MARK: - Create Location

    func createLocation(_ location: Location) async throws -> Location {
        do {
            let orgId = try await orgId(forProject: location.projectId)
            let obj = Obj.site(
                id: location.id,
                name: location.name,
                orgId: orgId,
                locationType: location.locationType.rawValue,
                code: location.code,
                parentSiteId: location.parentLocationId,
                projectId: location.projectId,
                drawingId: location.drawingId,
                geometryX: location.geometryX,
                geometryY: location.geometryY,
                geometryType: location.geometryType,
                geometryData: location.geometryData,
                metadata: location.metadata,
                sortOrder: location.sortOrder,
                createdBy: location.createdBy,
                isActive: location.isActive
            )
            try await store.insertSite(obj)
            return Location(obj: obj, projectId: location.projectId, companyId: orgId)
        } catch let error as LocationError {
            throw error
        } catch {
            throw LocationError.createFailed(error.localizedDescription)
        }
    }

    // MARK: - Update Location

    func updateLocation(id: UUID, update: LocationUpdate) async throws -> Location {
        do {
            guard var obj = try await store.object(id: id), obj.isSite,
                  let projectId = obj.projectId else {
                throw LocationError.updateFailed("Location not found")
            }
            mergeSiteUpdate(update, into: &obj)
            try await store.update(obj)
            let orgId = try await orgId(forProject: projectId)
            return Location(obj: obj, projectId: projectId, companyId: orgId)
        } catch let error as LocationError {
            throw error
        } catch {
            throw LocationError.updateFailed(error.localizedDescription)
        }
    }

    // MARK: - Delete Location

    func deleteLocation(id: UUID) async throws {
        do {
            try await store.archiveSite(id: id)
        } catch {
            throw LocationError.deleteFailed(error.localizedDescription)
        }
    }

    // MARK: - Reorder Locations

    func reorderLocations(_ orderedIds: [(UUID, Int)]) async throws {
        for (id, order) in orderedIds {
            let u = LocationUpdate(sortOrder: order)
            _ = try await updateLocation(id: id, update: u)
        }
    }

    // MARK: - Location Drawings (per-site files)

    func fetchDrawings(locationId: UUID) async throws -> [LocationDrawing] {
        do {
            let rows = try await store.siteDrawingObjects(locationId: locationId)
            return rows.compactMap { LocationDrawing(obj: $0) }
        } catch {
            throw LocationError.fetchFailed(error.localizedDescription)
        }
    }

    func uploadDrawing(locationId: UUID, imageData: Data, fileName: String, uploadedBy: UUID) async throws -> LocationDrawing {
        do {
            guard let site = try await store.object(id: locationId), site.isSite,
                  let projectId = site.projectId else {
                throw LocationError.uploadFailed("Site not found")
            }
            let orgId = site.orgId
            let obj = try await store.uploadSiteDrawing(
                locationId: locationId,
                projectId: projectId,
                orgId: orgId,
                imageData: imageData,
                fileName: fileName,
                uploadedBy: uploadedBy
            )
            guard let created = LocationDrawing(obj: obj) else {
                throw LocationError.uploadFailed("Invalid drawing record")
            }
            return created
        } catch let error as LocationError {
            throw error
        } catch {
            throw LocationError.uploadFailed(error.localizedDescription)
        }
    }

    func deleteDrawing(id: UUID) async throws {
        do {
            try await store.deleteSiteDrawing(id: id)
        } catch {
            throw LocationError.deleteFailed(error.localizedDescription)
        }
    }

    // MARK: - Bulk Task Generation

    func bulkCreateTasksForLocations(
        locationIds: [UUID],
        title: String,
        description: String? = nil,
        categoryId: UUID? = nil,
        projectId: UUID? = nil,
        companyId: UUID? = nil,
        priority: FezerTaskPriority = .medium,
        status: FezerTaskStatus = .upcoming,
        assignedTo: UUID? = nil,
        dueDate: Date? = nil,
        templateId: UUID? = nil
    ) async throws -> [UUID] {
        let params = BulkTaskLocationParams(
            p_location_ids: locationIds.map { $0.uuidString },
            p_title: title,
            p_description: description,
            p_category_id: categoryId?.uuidString,
            p_project_id: projectId?.uuidString,
            p_company_id: companyId?.uuidString,
            p_priority: priority.rawValue,
            p_status: status.legacyValue,
            p_assigned_to: assignedTo?.uuidString,
            p_due_date: dueDate.map { ISO8601DateFormatter().string(from: $0) },
            p_template_id: templateId?.uuidString
        )

        do {
            let response = try await supabase
                .rpc("bulk_create_tasks_for_locations", params: params)
                .execute()

            let ids = try JSONDecoder().decode([String].self, from: response.data)
            return ids.compactMap { UUID(uuidString: $0) }
        } catch {
            throw LocationError.bulkCreateFailed(error.localizedDescription)
        }
    }

    // MARK: - Fetch Tasks for Location (including descendants)

    func fetchTasksForLocation(locationId: UUID, includeDescendants _: Bool = true) async throws -> [TaskDetailed] {
        let allTasks = try await store.objects(type: .task, excludeArchived: true, limit: 1000)
        let filtered = allTasks.filter { obj in
            guard obj.status != V2ObjectStatus.archived.rawValue else { return false }
            return obj.locationId == locationId
        }
        return filtered.map { $0.asTaskDetailed() }
    }
}
