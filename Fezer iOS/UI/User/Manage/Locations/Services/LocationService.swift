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

// MARK: - Location Service
class LocationService: ObservableObject {
    static let shared = LocationService()

    private let supabase = SupabaseService.shared.supabaseClient.schema("api")
    private let storage = SupabaseService.shared.supabaseClient.storage

    private init() {}

    // MARK: - Fetch Locations (flat list)

    func fetchLocations(projectId: UUID, activeOnly: Bool = true) async throws -> [Location] {
        do {
            var query = supabase
                .from("locations")
                .select("*")
                .eq("project_id", value: projectId.uuidString)

            if activeOnly {
                query = query.eq("is_active", value: true)
            }

            let response = try await query
                .order("sort_order", ascending: true)
                .order("name", ascending: true)
                .execute()
            let rows = try JSONDecoder().decode([LocationResponse].self, from: response.data)
            return rows.compactMap { Location.fromResponse($0) }
        } catch {
            throw LocationError.fetchFailed(error.localizedDescription)
        }
    }

    // MARK: - Fetch Locations with Progress (view)

    func fetchLocationsWithProgress(projectId: UUID, activeOnly: Bool = true) async throws -> [LocationWithProgress] {
        do {
            var query = supabase
                .from("locations_with_progress")
                .select("*")
                .eq("project_id", value: projectId.uuidString)

            if activeOnly {
                query = query.eq("is_active", value: true)
            }

            let response = try await query
                .order("sort_order", ascending: true)
                .order("name", ascending: true)
                .execute()
            let rows = try JSONDecoder().decode([LocationWithProgressResponse].self, from: response.data)
            return rows.compactMap { LocationWithProgress.fromResponse($0) }
        } catch {
            throw LocationError.fetchFailed(error.localizedDescription)
        }
    }

    // MARK: - Fetch Single Location

    func fetchLocation(id: UUID) async throws -> Location? {
        do {
            let response = try await supabase
                .from("locations")
                .select("*")
                .eq("id", value: id.uuidString)
                .single()
                .execute()

            let row = try JSONDecoder().decode(LocationResponse.self, from: response.data)
            return Location.fromResponse(row)
        } catch {
            throw LocationError.fetchFailed(error.localizedDescription)
        }
    }

    // MARK: - Create Location

    func createLocation(_ location: Location) async throws -> Location {
        do {
            let insert = LocationInsert(from: location)
            let response = try await supabase
                .from("locations")
                .insert(insert)
                .select()
                .single()
                .execute()

            let row = try JSONDecoder().decode(LocationResponse.self, from: response.data)
            guard let created = Location.fromResponse(row) else {
                throw LocationError.createFailed("Failed to parse created location")
            }
            return created
        } catch let error as LocationError {
            throw error
        } catch {
            throw LocationError.createFailed(error.localizedDescription)
        }
    }

    // MARK: - Update Location

    func updateLocation(id: UUID, update: LocationUpdate) async throws -> Location {
        do {
            let response = try await supabase
                .from("locations")
                .update(update)
                .eq("id", value: id.uuidString)
                .select()
                .single()
                .execute()

            let row = try JSONDecoder().decode(LocationResponse.self, from: response.data)
            guard let updated = Location.fromResponse(row) else {
                throw LocationError.updateFailed("Failed to parse updated location")
            }
            return updated
        } catch let error as LocationError {
            throw error
        } catch {
            throw LocationError.updateFailed(error.localizedDescription)
        }
    }

    // MARK: - Delete Location

    func deleteLocation(id: UUID) async throws {
        do {
            try await supabase
                .from("locations")
                .delete()
                .eq("id", value: id.uuidString)
                .execute()
        } catch {
            throw LocationError.deleteFailed(error.localizedDescription)
        }
    }

    // MARK: - Reorder Locations

    func reorderLocations(_ orderedIds: [(UUID, Int)]) async throws {
        for (id, order) in orderedIds {
            let update = LocationUpdate(sortOrder: order)
            try await supabase
                .from("locations")
                .update(update)
                .eq("id", value: id.uuidString)
                .execute()
        }
    }

    // MARK: - Location Drawings

    func fetchDrawings(locationId: UUID) async throws -> [LocationDrawing] {
        do {
            let response = try await supabase
                .from("location_drawings")
                .select("*")
                .eq("location_id", value: locationId.uuidString)
                .order("sort_order", ascending: true)
                .execute()

            let rows = try JSONDecoder().decode([LocationDrawingResponse].self, from: response.data)
            return rows.compactMap { LocationDrawing.fromResponse($0) }
        } catch {
            throw LocationError.fetchFailed(error.localizedDescription)
        }
    }

    func uploadDrawing(locationId: UUID, imageData: Data, fileName: String, uploadedBy: UUID) async throws -> LocationDrawing {
        let fileExt = (fileName as NSString).pathExtension.lowercased()
        let mimeType = fileExt == "pdf" ? "application/pdf" : "image/\(fileExt)"
        let storagePath = "location-drawings/\(locationId.uuidString)/\(UUID().uuidString).\(fileExt)"

        do {
            try await storage
                .from("photos")
                .upload(storagePath, data: imageData, options: .init(contentType: mimeType))

            let drawing = LocationDrawing(
                locationId: locationId,
                name: fileName,
                filePath: storagePath,
                fileName: fileName,
                fileSize: Int64(imageData.count),
                fileType: mimeType,
                uploadedBy: uploadedBy
            )

            let insert = LocationDrawingInsert(from: drawing)
            let response = try await supabase
                .from("location_drawings")
                .insert(insert)
                .select()
                .single()
                .execute()

            let row = try JSONDecoder().decode(LocationDrawingResponse.self, from: response.data)
            guard let created = LocationDrawing.fromResponse(row) else {
                throw LocationError.uploadFailed("Failed to parse drawing record")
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
            try await supabase
                .from("location_drawings")
                .delete()
                .eq("id", value: id.uuidString)
                .execute()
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

    func fetchTasksForLocation(locationId: UUID, includeDescendants: Bool = true) async throws -> [TaskDetailed] {
        do {
            if includeDescendants {
                let locationsResponse = try await supabase
                    .from("locations")
                    .select("id")
                    .eq("id", value: locationId.uuidString)
                    .execute()

                var locationIds = [locationId.uuidString]

                let descendantsResponse = try await supabase
                    .rpc("location_descendant_ids", params: ["p_location_id": locationId.uuidString])
                    .execute()

                if let descIds = try? JSONDecoder().decode([String].self, from: descendantsResponse.data) {
                    locationIds.append(contentsOf: descIds)
                }

                let _ = locationsResponse

                let response = try await supabase
                    .from("tasks_detailed")
                    .select("*")
                    .in("location_id", values: locationIds)
                    .eq("is_active", value: true)
                    .order("priority", ascending: false)
                    .order("created_at", ascending: false)
                    .execute()

                let rows = try JSONDecoder().decode([TaskDetailedResponse].self, from: response.data)
                return rows.compactMap { TaskDetailed.fromResponse($0) }
            } else {
                let response = try await supabase
                    .from("tasks_detailed")
                    .select("*")
                    .eq("location_id", value: locationId.uuidString)
                    .eq("is_active", value: true)
                    .order("priority", ascending: false)
                    .order("created_at", ascending: false)
                    .execute()

                let rows = try JSONDecoder().decode([TaskDetailedResponse].self, from: response.data)
                return rows.compactMap { TaskDetailed.fromResponse($0) }
            }
        } catch {
            throw LocationError.fetchFailed(error.localizedDescription)
        }
    }
}
