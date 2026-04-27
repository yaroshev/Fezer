import Foundation
import Supabase

// MARK: - Project blueprints & site hierarchy (v2 `api.object`)

extension Store {

    private var db: SupabaseService { .shared }

    // MARK: Project phases (type `project_phase`, v2 `api.object`)

    func projectPhaseObjects(projectId: UUID, limit: Int = 200) async throws -> [Obj] {
        let data = try await db.supabaseClient.schema("api").from("object")
            .select(DB.objSelect)
            .eq("type", value: V2ObjectType.projectPhase.rawValue)
            .eq("meta->>project_id", value: projectId.uuidString)
            .neq("status", value: V2ObjectStatus.archived.rawValue)
            .order("created_at", ascending: true)
            .limit(limit)
            .execute()
            .data
        return try DB.decoder.decode([Obj].self, from: data)
    }

    @discardableResult
    func insertProjectPhase(_ phase: ProjectPhase, orgId: UUID, createdBy: UUID?) async throws -> Obj {
        let obj = Obj.projectPhase(
            id: phase.id,
            name: phase.name,
            orgId: orgId,
            projectId: phase.projectId,
            description: phase.description,
            startDate: phase.startDate,
            endDate: phase.endDate,
            createdBy: createdBy
        )
        try await insert(obj)
        return obj
    }

    @discardableResult
    func updateProjectPhase(_ phase: ProjectPhase) async throws -> Obj {
        guard var obj = try await object(id: phase.id), obj.isProjectPhase else {
            throw StoreProjectSpatialError.notFound
        }
        obj.name = phase.name
        obj.taskDescription = phase.description
        obj.startDate = phase.startDate
        obj.phaseEndDate = phase.endDate
        obj.updatedAt = phase.updatedAt ?? Date()
        try await update(obj)
        return obj
    }

    func archiveProjectPhase(id: UUID) async throws {
        guard var obj = try await object(id: id), obj.isProjectPhase else {
            throw StoreProjectSpatialError.notFound
        }
        obj.status = V2ObjectStatus.archived.rawValue
        obj.updatedAt = Date()
        try await update(obj)
    }

    // MARK: Project blueprints (type `drawing`, `project_id`, no `location_id`)

    /// Lists floor-plan / PDF objects attached to a project (excludes per-site markup files).
    func projectBlueprintObjects(
        projectId: UUID,
        phaseId: UUID? = nil,
        showUnassigned: Bool = false,
        limit: Int = 500
    ) async throws -> [Obj] {
        var q = db.supabaseClient.schema("api").from("object")
            .select(DB.objSelect)
            .eq("type", value: V2ObjectType.drawing.rawValue)
            .eq("meta->>project_id", value: projectId.uuidString)
            .is("meta->>location_id", value: nil)
            .neq("status", value: V2ObjectStatus.archived.rawValue)

        if showUnassigned {
            q = q.is("meta->>phase_id", value: nil)
        } else if let phaseId {
            q = q.eq("meta->>phase_id", value: phaseId.uuidString)
        }

        let data = try await q
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            .data
        return try DB.decoder.decode([Obj].self, from: data)
    }

    @discardableResult
    func uploadProjectBlueprint(
        projectId: UUID,
        orgId: UUID,
        name: String,
        description: String?,
        fileData: Data,
        fileName: String,
        fileType: String,
        phaseId: UUID?,
        uploadedBy: UUID
    ) async throws -> Obj {
        let id = UUID()
        let ext = (fileName as NSString).pathExtension
        let path = "\(projectId.uuidString.lowercased())/\(id.uuidString.lowercased()).\(ext)"
        try await db.supabaseClient.storage
            .from("project-drawings")
            .upload(path, data: fileData, options: FileOptions(
                cacheControl: StorageCacheControl.immutableOneYear,
                contentType: fileType
            ))

        let obj = Obj.projectBlueprint(
            id: id,
            name: name,
            orgId: orgId,
            projectId: projectId,
            description: description,
            filePath: path,
            fileName: fileName,
            fileType: fileType,
            fileSize: Int64(fileData.count),
            phaseId: phaseId,
            createdBy: uploadedBy
        )
        try await insert(obj)
        return obj
    }

    func updateProjectBlueprint(
        id: UUID,
        name: String? = nil,
        description: String? = nil,
        phaseId: UUID? = nil,
        clearPhase: Bool = false
    ) async throws -> Obj {
        guard var obj = try await object(id: id), obj.isDrawing else {
            throw StoreProjectSpatialError.notFound
        }
        if let name { obj.name = name }
        if let description { obj.taskDescription = description }
        if clearPhase {
            obj.meta.put("phase_id", .null)
        } else if let phaseId {
            obj.phaseId = phaseId
        }
        obj.updatedAt = Date()
        try await update(obj)
        return obj
    }

    func deleteProjectBlueprint(id: UUID) async throws {
        guard let obj = try await object(id: id), obj.isDrawing else {
            throw StoreProjectSpatialError.notFound
        }
        if let path = obj.filePath {
            _ = try? await db.supabaseClient.storage
                .from("project-drawings")
                .remove(paths: [path])
        }
        var archived = obj
        archived.status = V2ObjectStatus.archived.rawValue
        archived.updatedAt = Date()
        try await update(archived)
    }

    // MARK: Sites (type `site`, `meta.project_id`)

    func siteObjects(projectId: UUID, activeOnly: Bool = true, limit: Int = 500) async throws -> [Obj] {
        var list = try await objectsForProject(projectId, type: .site, limit: limit)
        if activeOnly {
            list = list.filter { $0.status != V2ObjectStatus.archived.rawValue }
        }
        return list.sorted { ($0.sortOrder ?? 0) < ($1.sortOrder ?? 0) }
    }

    @discardableResult
    func insertSite(_ site: Obj) async throws -> Obj {
        try await insert(site)
        return site
    }

    func archiveSite(id: UUID) async throws {
        guard var obj = try await object(id: id), obj.isSite else {
            throw StoreProjectSpatialError.notFound
        }
        obj.status = V2ObjectStatus.archived.rawValue
        obj.updatedAt = Date()
        try await update(obj)
    }

    // MARK: Site drawings (type `drawing`, `location_id` + `project_id`)

    func siteDrawingObjects(locationId: UUID, limit: Int = 100) async throws -> [Obj] {
        let data = try await db.supabaseClient.schema("api").from("object")
            .select(DB.objSelect)
            .eq("type", value: V2ObjectType.drawing.rawValue)
            .eq("meta->>location_id", value: locationId.uuidString)
            .neq("status", value: V2ObjectStatus.archived.rawValue)
            .order("created_at", ascending: true)
            .limit(limit)
            .execute()
            .data
        let rows = try DB.decoder.decode([Obj].self, from: data)
        return rows.sorted { ($0.sortOrder ?? 0) < ($1.sortOrder ?? 0) }
    }

    @discardableResult
    func uploadSiteDrawing(
        locationId: UUID,
        projectId: UUID,
        orgId: UUID,
        imageData: Data,
        fileName: String,
        uploadedBy: UUID
    ) async throws -> Obj {
        let fileExt = (fileName as NSString).pathExtension.lowercased()
        let mimeType = fileExt == "pdf" ? "application/pdf" : "image/\(fileExt)"
        let storagePath = "location-drawings/\(locationId.uuidString)/\(UUID().uuidString).\(fileExt)"

        try await db.supabaseClient.storage
            .from("photos")
            .upload(storagePath, data: imageData, options: FileOptions(
                cacheControl: StorageCacheControl.immutableOneYear,
                contentType: mimeType
            ))

        let existing = try await siteDrawingObjects(locationId: locationId)
        let nextOrder = (existing.compactMap(\.sortOrder).max() ?? -1) + 1

        let obj = Obj.siteDrawing(
            name: fileName,
            orgId: orgId,
            locationId: locationId,
            projectId: projectId,
            filePath: storagePath,
            fileName: fileName,
            fileType: mimeType,
            fileSize: Int64(imageData.count),
            sortOrder: nextOrder,
            createdBy: uploadedBy
        )
        try await insert(obj)
        return obj
    }

    func deleteSiteDrawing(id: UUID) async throws {
        guard let obj = try await object(id: id), obj.isDrawing, obj.locationId != nil else {
            throw StoreProjectSpatialError.notFound
        }
        if let path = obj.filePath {
            _ = try? await db.supabaseClient.storage.from("photos").remove(paths: [path])
        }
        var archived = obj
        archived.status = V2ObjectStatus.archived.rawValue
        archived.updatedAt = Date()
        try await update(archived)
    }
}

enum StoreProjectSpatialError: LocalizedError {
    case notFound

    var errorDescription: String? {
        switch self {
        case .notFound: return "Record not found"
        }
    }
}
