import Foundation

// ============================================================================
// META ACCESSORS — Typed read-write into ObjectRecord.meta JSONB.
// ============================================================================

extension ObjectRecord {

    // -- Shared --

    var qrCode: String? {
        get { meta.string("qr_code") }
        set { meta.put("qr_code", .from(newValue)) }
    }
    var imageUrl: String? {
        get { meta.string("image_url") }
        set { meta.put("image_url", .from(newValue)) }
    }
    var assignedTo: UUID? {
        get { meta.uuid("assigned_to") }
        set { meta.put("assigned_to", .from(newValue)) }
    }
    var projectId: UUID? {
        get { meta.uuid("project_id") }
        set { meta.put("project_id", .from(newValue)) }
    }
    var projectName: String? {
        get { meta.string("project_name") }
        set { meta.put("project_name", .from(newValue)) }
    }
    var projectLocation: String? {
        get { meta.string("project_location") }
        set { meta.put("project_location", .from(newValue)) }
    }
    var categoryName: String? {
        get { meta.string("category_name") ?? meta.string("category") }
        set { meta.put("category_name", .from(newValue)) }
    }
    var category: String? {
        get { categoryName }
        set { categoryName = newValue }
    }
    var categoryId: UUID? {
        get { meta.uuid("category_id") }
        set { meta.put("category_id", .from(newValue)) }
    }
    var serialNumber: String? {
        get { meta.string("serial_number") }
        set { meta.put("serial_number", .from(newValue)) }
    }
    var purchasePrice: Double? {
        get { meta.double("purchase_price") }
        set { meta.put("purchase_price", .from(newValue)) }
    }
    var notes: String? {
        get { meta.string("notes") }
        set { meta.put("notes", .from(newValue)) }
    }

    // -- Tool-specific --

    var tagNames: [String] {
        get { meta.strings("tag_names") }
        set { meta.put("tag_names", newValue.isEmpty ? .null : .from(newValue)) }
    }
    var bundleId: UUID? {
        get { meta.uuid("bundle_id") }
        set { meta.put("bundle_id", .from(newValue)) }
    }
    var bundleName: String? {
        get { meta.string("bundle_name") }
        set { meta.put("bundle_name", .from(newValue)) }
    }
    var archivedAt: Date? {
        get { meta.date("archived_at") }
        set { meta.put("archived_at", .from(newValue)) }
    }
    var archiveReason: String? {
        get { meta.string("archived_reason") ?? meta.string("archive_reason") }
        set { meta.put("archived_reason", .from(newValue)) }
    }

    // -- Supply-specific --

    var quantity: Int {
        get { meta.int("quantity") ?? 0 }
        set { meta["quantity"] = .number(Double(newValue)) }
    }
    var maxQuantity: Int? {
        get { meta.int("max_quantity") }
        set { meta.put("max_quantity", .from(newValue)) }
    }
    var unit: String? {
        get { meta.string("unit") }
        set { meta.put("unit", .from(newValue)) }
    }
    var unitCount: Int? {
        get { meta.int("unit_count") }
        set { meta.put("unit_count", .from(newValue)) }
    }
    var unitCapacity: Int? {
        get { meta.int("unit_capacity") }
        set { meta.put("unit_capacity", .from(newValue)) }
    }
    var unitQuantities: [Int]? {
        get { meta.intsOpt("unit_quantities") }
        set { meta.put("unit_quantities", .from(newValue)) }
    }
    var unitQrCodes: [String]? {
        get { meta.stringsOpt("unit_qr_codes") }
        set { meta.put("unit_qr_codes", .from(newValue)) }
    }
    var containerUnit: String? {
        get { meta.string("container_unit") }
        set { meta.put("container_unit", .from(newValue)) }
    }

    // -- Bundle / Category --

    var icon: String? {
        get { meta.string("icon") }
        set { meta.put("icon", .from(newValue)) }
    }
    var color: String? {
        get { meta.string("color") }
        set { meta.put("color", .from(newValue)) }
    }
    var sortOrder: Int? {
        get { meta.int("sort_order") }
        set { meta.put("sort_order", .from(newValue)) }
    }

    // -- Note (scratchpad) --

    /// Array of `ScratchpadLine` stored in `meta.lines` (JSONB).
    var noteLines: [ScratchpadLine] {
        get {
            guard let arr = meta["lines"]?.arrayValue else { return [] }
            return arr.compactMap { ScratchpadLine.from(jsonValue: $0) }
        }
        set {
            if newValue.isEmpty {
                meta.removeValue(forKey: "lines")
            } else {
                meta["lines"] = .array(newValue.map { $0.asJSONValue() })
            }
        }
    }

    // -- Task-specific --

    var taskDescription: String? {
        get { meta.string("description") }
        set { meta.put("description", .from(newValue)) }
    }
    var priority: String? {
        get { meta.string("priority") }
        set { meta.put("priority", .from(newValue)) }
    }
    var startDate: Date? {
        get { meta.date("start_date") }
        set { meta.put("start_date", .from(newValue)) }
    }
    var dueDate: Date? {
        get { meta.date("due_date") }
        set { meta.put("due_date", .from(newValue)) }
    }
    var completedAt: Date? {
        get { meta.date("completed_at") }
        set { meta.put("completed_at", .from(newValue)) }
    }
    var estimatedHours: Double? {
        get { meta.double("estimated_hours") }
        set { meta.put("estimated_hours", .from(newValue)) }
    }
    var actualHours: Double? {
        get { meta.double("actual_hours") }
        set { meta.put("actual_hours", .from(newValue)) }
    }
    var progress: Double? {
        get { meta.double("progress") }
        set { meta.put("progress", .from(newValue)) }
    }
    /// Ordered work-area labels for field progress (e.g. floor codes). Drives the plan **Your progress** stepper when set.
    var workStepLabels: [String] {
        get { meta.strings("work_step_labels") }
        set {
            if newValue.isEmpty {
                meta.removeValue(forKey: "work_step_labels")
            } else {
                meta["work_step_labels"] = .array(newValue.map { .string($0) })
            }
        }
    }
    /// Index of the active step in ``workStepLabels`` (0…count−1). Optional; defaults to 0 in UI when steps exist.
    var workCurrentStepIndex: Int? {
        get { meta.int("work_current_step_index") }
        set {
            if let n = newValue { meta["work_current_step_index"] = .number(Double(n)) }
            else { meta.removeValue(forKey: "work_current_step_index") }
        }
    }
    var instructions: String? {
        get { meta.string("instructions") }
        set { meta.put("instructions", .from(newValue)) }
    }
    var safetyRequirements: String? {
        get { meta.string("safety_requirements") }
        set { meta.put("safety_requirements", .from(newValue)) }
    }
    var materialsNeeded: String? {
        get { meta.string("materials_needed") }
        set { meta.put("materials_needed", .from(newValue)) }
    }
    var dependencies: String? {
        get { meta.string("dependencies") }
        set { meta.put("dependencies", .from(newValue)) }
    }
    var parentTaskId: UUID? {
        get { meta.uuid("parent_task_id") }
        set { meta.put("parent_task_id", .from(newValue)) }
    }
    /// Crew / team attribution (`assigned_to_team` edge is preferred; this mirrors it for simple queries).
    var teamId: UUID? {
        get { meta.uuid("team_id") }
        set { meta.put("team_id", .from(newValue)) }
    }
    var locationId: UUID? {
        get { meta.uuid("location_id") }
        set { meta.put("location_id", .from(newValue)) }
    }
    var templateId: UUID? {
        get { meta.uuid("template_id") }
        set { meta.put("template_id", .from(newValue)) }
    }
    var assigneeCanEdit: Bool {
        get { meta.bool("assignee_can_edit") ?? false }
        set { meta["assignee_can_edit"] = .bool(newValue) }
    }
    var assigneeCanComplete: Bool {
        get { meta.bool("assignee_can_complete") ?? true }
        set { meta["assignee_can_complete"] = .bool(newValue) }
    }
    var assigneeCanLeave: Bool {
        get { meta.bool("assignee_can_leave") ?? false }
        set { meta["assignee_can_leave"] = .bool(newValue) }
    }
    /// Lead can invite/add people to the task (share access).
    var assigneeCanInvite: Bool {
        get { meta.bool("assignee_can_invite") ?? false }
        set { meta["assignee_can_invite"] = .bool(newValue) }
    }

    /// Creator notes for a specific participant (assignee / collaborator), keyed by user id in `participant_directions` object.
    func participantDirections(for userId: UUID) -> String? {
        meta["participant_directions"]?.objectValue?[userId.uuidString]?.stringValue
    }

    mutating func setParticipantDirections(for userId: UUID, text: String?) {
        var map = meta["participant_directions"]?.objectValue ?? [:]
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if trimmed.isEmpty {
            map.removeValue(forKey: userId.uuidString)
        } else {
            map[userId.uuidString] = .string(trimmed)
        }
        if map.isEmpty {
            meta.removeValue(forKey: "participant_directions")
        } else {
            meta["participant_directions"] = .object(map)
        }
    }

    // -- Work shift (`type` = `work_shift`) — roster day key matches `Store.workShift` filter `meta->>work_date` --

    var workDate: String? {
        get { meta.string("work_date") }
        set { meta.put("work_date", .from(newValue)) }
    }

    // -- Site-specific --

    var locationType: String? {
        get { meta.string("location_type") }
        set { meta.put("location_type", .from(newValue)) }
    }
    var code: String? {
        get { meta.string("code") }
        set { meta.put("code", .from(newValue)) }
    }
    var parentSiteId: UUID? {
        get { meta.uuid("parent_site_id") }
        set { meta.put("parent_site_id", .from(newValue)) }
    }
    var drawingId: UUID? {
        get { meta.uuid("drawing_id") }
        set { meta.put("drawing_id", .from(newValue)) }
    }
    var geometryX: Double? {
        get { meta.double("geometry_x") }
        set { meta.put("geometry_x", .from(newValue)) }
    }
    var geometryY: Double? {
        get { meta.double("geometry_y") }
        set { meta.put("geometry_y", .from(newValue)) }
    }
    var geometryType: String? {
        get { meta.string("geometry_type") }
        set { meta.put("geometry_type", .from(newValue)) }
    }
    /// Opaque JSON or text carried on site objects (legacy `locations.metadata`).
    var siteMetadata: String? {
        get { meta.string("metadata") }
        set { meta.put("metadata", .from(newValue)) }
    }
    var geometryData: String? {
        get { meta.string("geometry_data") }
        set { meta.put("geometry_data", .from(newValue)) }
    }

    /// Blueprint phase (project drawing objects).
    var phaseId: UUID? {
        get { meta.uuid("phase_id") }
        set { meta.put("phase_id", .from(newValue)) }
    }

    // -- Drawing/Attachment-specific --

    var filePath: String? {
        get { meta.string("file_path") }
        set { meta.put("file_path", .from(newValue)) }
    }
    var fileName: String? {
        get { meta.string("file_name") }
        set { meta.put("file_name", .from(newValue)) }
    }
    var fileType: String? {
        get { meta.string("file_type") }
        set { meta.put("file_type", .from(newValue)) }
    }
    var fileSize: Int? {
        get { meta.int("file_size") }
        set { meta.put("file_size", .from(newValue)) }
    }
    var displayFileSize: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useKB, .useBytes]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(fileSize ?? 0))
    }

    // -- Checklist-specific --

    var isCompleted: Bool {
        get { meta.bool("is_completed") ?? false }
        set { meta["is_completed"] = .bool(newValue) }
    }
    var completedBy: UUID? {
        get { meta.uuid("completed_by") }
        set { meta.put("completed_by", .from(newValue)) }
    }
    var itemText: String? {
        get { meta.string("item_text") }
        set { meta.put("item_text", .from(newValue)) }
    }
    var itemComment: String? {
        get { meta.string("item_comment") ?? notes }
        set { meta.put("item_comment", .from(newValue)) }
    }

    var spatialLabel: String? {
        get { meta.string("spatial_label") }
        set { meta.put("spatial_label", .from(newValue)) }
    }

    // -- Contact-specific --

    var contactPhone: String? {
        get { meta.string("phone") }
        set { meta.put("phone", .from(newValue)) }
    }
    var contactEmail: String? {
        get { meta.string("email") }
        set { meta.put("email", .from(newValue)) }
    }
    var contactRole: String? {
        get { meta.string("role") }
        set { meta.put("role", .from(newValue)) }
    }
    var contactCompanyName: String? {
        get { meta.string("company_name") }
        set { meta.put("company_name", .from(newValue)) }
    }
    /// When true, the contact appears under Company → Clients instead of Members.
    var isClientContact: Bool {
        get { meta.bool("is_client") ?? false }
        set { meta.put("is_client", newValue ? .bool(true) : .null) }
    }
    var linkedUserId: UUID? {
        get { meta.uuid("linked_user_id") }
        set { meta.put("linked_user_id", .from(newValue)) }
    }

    // -- Annotation (task pin on drawing) --

    var annotationX: Double? {
        get { meta.double("annotation_x") }
        set { meta.put("annotation_x", .from(newValue)) }
    }
    var annotationY: Double? {
        get { meta.double("annotation_y") }
        set { meta.put("annotation_y", .from(newValue)) }
    }
    var layerId: UUID? {
        get { meta.uuid("layer_id") }
        set { meta.put("layer_id", .from(newValue)) }
    }

    // -- Project-level display helpers --

    var displayLocation: String { meta.string("location") ?? "No location specified" }
    var statusText: String { status == V2ObjectStatus.active.rawValue ? "Active" : "Inactive" }
    var isProjectActive: Bool { status == V2ObjectStatus.active.rawValue }
    var managerId: UUID? {
        get { meta.uuid("manager_id") }
        set { meta.put("manager_id", .from(newValue)) }
    }

    /// Project bucket label for drawings with no `phase_id` (stored on the project object).
    var unassignedPhaseLabel: String? {
        get { meta.string("unassigned_phase_label") }
        set { meta.put("unassigned_phase_label", .from(newValue)) }
    }

    /// End date for `project_phase` objects (`start_date` uses `startDate`).
    var phaseEndDate: Date? {
        get { meta.date("end_date") }
        set { meta.put("end_date", .from(newValue)) }
    }

    // -- Derived --

    var itemStatus: ItemStatus {
        get { ItemStatus(rawValue: status) ?? .available }
        set { status = newValue.rawValue }
    }
    var companyId: UUID? { isPersonal ? nil : orgId }
    var companyName: String? { isPersonal ? nil : org?.name }
    var isArchived: Bool { archivedAt != nil }
    var isOverdue: Bool {
        guard let due = dueDate else { return false }
        return Date() > due && status != V2ObjectStatus.completed.rawValue
    }

    func replacingOrg(id newOrgId: UUID, org newOrg: OrgRef? = nil) -> ObjectRecord {
        ObjectRecord(
            id: id, orgId: newOrgId, type: type, name: name,
            status: status, meta: meta, createdBy: createdBy,
            createdAt: createdAt, updatedAt: updatedAt,
            org: newOrg
        )
    }
}
