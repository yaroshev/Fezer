import Foundation

// ============================================================================
// OBJECT FACTORIES — Named constructors for each object type.
// ============================================================================

extension Obj {

    static func tool(
        id: UUID = UUID(), name: String, orgId: UUID,
        qrCode: String? = nil, status: ItemStatus = .available,
        assignedTo: UUID? = nil, category: String? = nil,
        categoryId: UUID? = nil, tagNames: [String] = [],
        purchasePrice: Double? = nil, serialNumber: String? = nil,
        projectId: UUID? = nil, imageUrl: String? = nil,
        bundleId: UUID? = nil, bundleName: String? = nil,
        createdBy: UUID? = nil, archivedAt: Date? = nil,
        archiveReason: String? = nil
    ) -> Obj {
        Obj(
            id: id, orgId: orgId, type: .tool, name: name,
            status: V2ObjectStatus(rawValue: status.rawValue) ?? .active,
            meta: .compact([
                "qr_code": .string(qrCode ?? "TOOL-\(id.shortUUID)"),
                "serial_number": .from(serialNumber),
                "purchase_price": .from(purchasePrice),
                "image_url": .from(imageUrl),
                "tag_names": .from(tagNames.isEmpty ? nil : tagNames),
                "category_name": .from(category),
                "assigned_to": .from(assignedTo),
                "project_id": .from(projectId),
                "bundle_id": .from(bundleId),
                "bundle_name": .from(bundleName),
                "archived_at": .from(archivedAt),
                "archived_reason": .from(archiveReason),
            ]),
            createdBy: createdBy
        )
    }

    static func supply(
        id: UUID = UUID(), name: String, orgId: UUID,
        qrCode: String? = nil, status: ItemStatus = .available,
        category: String? = nil, purchasePrice: Double? = nil,
        serialNumber: String? = nil, quantity: Int = 0,
        unit: String? = nil, maxQuantity: Int? = nil,
        unitCount: Int? = nil, unitCapacity: Int? = nil,
        unitQuantities: [Int]? = nil, unitQrCodes: [String]? = nil,
        containerUnit: String? = nil, imageUrl: String? = nil,
        createdBy: UUID? = nil
    ) -> Obj {
        Obj(
            id: id, orgId: orgId, type: .supply, name: name,
            status: V2ObjectStatus(rawValue: status.rawValue) ?? .active,
            meta: .compact([
                "qr_code": .string(qrCode ?? "SPLY-\(id.shortUUID)"),
                "category": .from(category),
                "serial_number": .from(serialNumber),
                "purchase_price": .from(purchasePrice),
                "image_url": .from(imageUrl),
                "quantity": .from(quantity),
                "max_quantity": .from(maxQuantity),
                "unit": .from(unit),
                "unit_count": .from(unitCount),
                "unit_capacity": .from(unitCapacity),
                "unit_quantities": .from(unitQuantities),
                "unit_qr_codes": .from(unitQrCodes),
                "container_unit": .from(containerUnit),
            ]),
            createdBy: createdBy
        )
    }

    static func bundle(
        id: UUID = UUID(), name: String, orgId: UUID,
        qrCode: String? = nil, icon: String? = nil, createdBy: UUID? = nil
    ) -> Obj {
        Obj(
            id: id, orgId: orgId, type: .bundle, name: name,
            meta: .compact(["qr_code": .string(qrCode ?? "BUNDLE-\(id.shortUUID)"), "icon": .from(icon)]),
            createdBy: createdBy
        )
    }

    static func category(
        id: UUID = UUID(), name: String, orgId: UUID,
        color: String? = nil, icon: String? = nil,
        sortOrder: Int = 0, createdBy: UUID? = nil
    ) -> Obj {
        Obj(
            id: id, orgId: orgId, type: .category, name: name,
            meta: .compact(["color": .from(color), "icon": .from(icon), "sort_order": .from(sortOrder)]),
            createdBy: createdBy
        )
    }

    // MARK: - Note (scratchpad / clipboard page)

    static func note(
        id: UUID = UUID(),
        title: String,
        orgId: UUID,
        lines: [ScratchpadLine],
        createdBy: UUID?
    ) -> Obj {
        Obj(
            id: id, orgId: orgId, type: .note, name: title,
            status: .active,
            meta: .compact([
                "lines": encodeLines(lines),
            ]),
            createdBy: createdBy
        )
    }

    private static func encodeLines(_ lines: [ScratchpadLine]) -> JSONValue {
        .array(lines.map { $0.asJSONValue() })
    }

    // MARK: - Task

    static func task(
        id: UUID = UUID(), title: String, orgId: UUID,
        description: String? = nil, priority: String = "medium",
        status: V2ObjectStatus = .upcoming,
        assignedTo: UUID? = nil, projectId: UUID? = nil,
        categoryId: UUID? = nil, parentTaskId: UUID? = nil,
        locationId: UUID? = nil, templateId: UUID? = nil,
        startDate: Date? = nil, dueDate: Date? = nil,
        estimatedHours: Double? = nil,
        safetyRequirements: String? = nil,
        materialsNeeded: String? = nil,
        instructions: String? = nil,
        dependencies: String? = nil,
        assigneeCanEdit: Bool = false,
        assigneeCanComplete: Bool = true,
        assigneeCanLeave: Bool = false,
        assigneeCanInvite: Bool = false,
        createdBy: UUID? = nil
    ) -> Obj {
        Obj(
            id: id, orgId: orgId, type: .task, name: title,
            status: status,
            meta: .compact([
                "description": .from(description),
                "priority": .string(priority),
                "assigned_to": .from(assignedTo),
                "project_id": .from(projectId),
                "category_id": .from(categoryId),
                "parent_task_id": .from(parentTaskId),
                "location_id": .from(locationId),
                "template_id": .from(templateId),
                "start_date": .from(startDate),
                "due_date": .from(dueDate),
                "estimated_hours": .from(estimatedHours),
                "safety_requirements": .from(safetyRequirements),
                "materials_needed": .from(materialsNeeded),
                "instructions": .from(instructions),
                "dependencies": .from(dependencies),
                "assignee_can_edit": .bool(assigneeCanEdit),
                "assignee_can_complete": .bool(assigneeCanComplete),
                "assignee_can_leave": .bool(assigneeCanLeave),
                "assignee_can_invite": .bool(assigneeCanInvite),
            ]),
            createdBy: createdBy
        )
    }

    // MARK: - Task Category

    static func taskCategory(
        id: UUID = UUID(), name: String, orgId: UUID,
        description: String? = nil, color: String = "blue",
        icon: String = "list.bullet", createdBy: UUID? = nil
    ) -> Obj {
        Obj(
            id: id, orgId: orgId, type: .taskCategory, name: name,
            meta: .compact([
                "description": .from(description),
                "color": .string(color),
                "icon": .string(icon),
            ]),
            createdBy: createdBy
        )
    }

    // MARK: - Site (physical location)

    static func site(
        id: UUID = UUID(), name: String, orgId: UUID,
        locationType: String = "zone", code: String? = nil,
        parentSiteId: UUID? = nil, projectId: UUID? = nil,
        drawingId: UUID? = nil,
        geometryX: Double? = nil, geometryY: Double? = nil,
        geometryType: String? = nil,
        geometryData: String? = nil,
        metadata: String? = nil,
        sortOrder: Int = 0, createdBy: UUID? = nil,
        isActive: Bool = true
    ) -> Obj {
        Obj(
            id: id, orgId: orgId, type: .site, name: name,
            status: isActive ? V2ObjectStatus.active : V2ObjectStatus.archived,
            meta: .compact([
                "location_type": .string(locationType),
                "code": .from(code),
                "parent_site_id": .from(parentSiteId),
                "project_id": .from(projectId),
                "drawing_id": .from(drawingId),
                "geometry_x": .from(geometryX),
                "geometry_y": .from(geometryY),
                "geometry_type": .from(geometryType),
                "geometry_data": .from(geometryData),
                "metadata": .from(metadata),
                "sort_order": .from(sortOrder),
            ]),
            createdBy: createdBy
        )
    }

    // MARK: - Drawing

    static func drawing(
        id: UUID = UUID(), name: String, orgId: UUID,
        filePath: String, fileName: String, fileType: String,
        fileSize: Int, createdBy: UUID? = nil
    ) -> Obj {
        Obj(
            id: id, orgId: orgId, type: .drawing, name: name,
            meta: .compact([
                "file_path": .string(filePath),
                "file_name": .string(fileName),
                "file_type": .string(fileType),
                "file_size": .number(Double(fileSize)),
            ]),
            createdBy: createdBy
        )
    }

    /// Schedule / lifecycle phase for a project (type `project_phase`, `meta.project_id`).
    static func projectPhase(
        id: UUID = UUID(),
        name: String,
        orgId: UUID,
        projectId: UUID,
        description: String? = nil,
        startDate: Date? = nil,
        endDate: Date? = nil,
        createdBy: UUID? = nil
    ) -> Obj {
        Obj(
            id: id, orgId: orgId, type: .projectPhase, name: name,
            status: .active,
            meta: .compact([
                "project_id": .from(projectId),
                "description": .from(description),
                "start_date": .from(startDate),
                "end_date": .from(endDate),
            ]),
            createdBy: createdBy
        )
    }

    /// Project-level blueprint file (`api.object` type `drawing`, `meta.project_id` set, no `location_id`).
    static func projectBlueprint(
        id: UUID = UUID(),
        name: String,
        orgId: UUID,
        projectId: UUID,
        description: String? = nil,
        filePath: String,
        fileName: String,
        fileType: String,
        fileSize: Int64,
        phaseId: UUID? = nil,
        createdBy: UUID? = nil
    ) -> Obj {
        Obj(
            id: id, orgId: orgId, type: .drawing, name: name,
            status: V2ObjectStatus.active,
            meta: .compact([
                "project_id": .from(projectId),
                "description": .from(description),
                "phase_id": .from(phaseId),
                "file_path": .string(filePath),
                "file_name": .string(fileName),
                "file_type": .string(fileType),
                "file_size": .number(Double(fileSize)),
            ]),
            createdBy: createdBy
        )
    }

    /// Floor-plan / markup file tied to a site (`location_id` + `project_id` in meta).
    static func siteDrawing(
        id: UUID = UUID(),
        name: String,
        orgId: UUID,
        locationId: UUID,
        projectId: UUID,
        filePath: String,
        fileName: String,
        fileType: String,
        fileSize: Int64,
        sortOrder: Int = 0,
        createdBy: UUID? = nil
    ) -> Obj {
        Obj(
            id: id, orgId: orgId, type: .drawing, name: name,
            status: V2ObjectStatus.active,
            meta: .compact([
                "project_id": .from(projectId),
                "location_id": .from(locationId),
                "file_path": .string(filePath),
                "file_name": .string(fileName),
                "file_type": .string(fileType),
                "file_size": .number(Double(fileSize)),
                "sort_order": .from(sortOrder),
            ]),
            createdBy: createdBy
        )
    }

    // MARK: - Checklist Item

    static func checklistItem(
        id: UUID = UUID(), text: String, orgId: UUID,
        sortOrder: Int = 0, assignedTo: UUID? = nil,
        createdBy: UUID? = nil
    ) -> Obj {
        Obj(
            id: id, orgId: orgId, type: .checklistItem, name: text,
            meta: .compact([
                "item_text": .string(text),
                "is_completed": .bool(false),
                "sort_order": .from(sortOrder),
                "assigned_to": .from(assignedTo),
            ]),
            createdBy: createdBy
        )
    }
}
