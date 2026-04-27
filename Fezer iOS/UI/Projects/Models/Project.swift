import Foundation

// MARK: - Project Model
struct Project: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var description: String?
    var location: String?
    var assignedManagerId: UUID?
    var companyId: UUID?
    var isActive: Bool
    let createdAt: Date
    var updatedAt: Date?
    
    var managerName: String?

    /// Custom title for the unassigned-drawings phase pill (v2 `meta.unassigned_phase_label` on project object).
    var unassignedPhaseLabel: String?
    
    var isPersonal: Bool { companyId == nil }

    /// Label for drawings with no phase; defaults to “Unassigned”.
    var displayUnassignedPhaseTitle: String {
        let s = unassignedPhaseLabel?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return s.isEmpty ? "Unassigned" : s
    }
    
    init(id: UUID = UUID(), name: String, description: String? = nil, location: String? = nil, assignedManagerId: UUID? = nil, companyId: UUID? = nil, isActive: Bool = true, createdAt: Date = Date(), updatedAt: Date? = nil, managerName: String? = nil, unassignedPhaseLabel: String? = nil) {
        self.id = id
        self.name = name
        self.description = description
        self.location = location
        self.assignedManagerId = assignedManagerId
        self.companyId = companyId
        self.isActive = isActive
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.managerName = managerName
        self.unassignedPhaseLabel = unassignedPhaseLabel
    }
}

// MARK: - V2 bridge (ObjectRecord / api.object)

extension Project {
    /// Builds the UI model from a project `Obj`. Optional `managerName` comes from `Store.lookupUser` (or similar).
    init?(obj: Obj, managerName: String? = nil) {
        guard obj.isProject else { return nil }
        self.id = obj.id
        self.name = obj.name
        self.description = obj.taskDescription
        self.location = obj.meta.string("location")
        self.assignedManagerId = obj.managerId
        self.companyId = obj.companyId
        self.isActive = obj.isProjectActive
        self.createdAt = obj.createdAt
        self.updatedAt = obj.updatedAt
        self.managerName = managerName
        self.unassignedPhaseLabel = obj.unassignedPhaseLabel
    }

    /// Applies editable fields and tenancy onto an existing project object for `Store.update`.
    func applying(to obj: Obj, orgId: UUID) -> Obj {
        var next = obj.replacingOrg(id: orgId)
        next.name = name
        next.status = isActive ? V2ObjectStatus.active.rawValue : V2ObjectStatus.archived.rawValue
        next.taskDescription = description
        if let location, !location.isEmpty {
            next.meta.put("location", .from(location))
        } else {
            next.meta.put("location", .null)
        }
        next.managerId = assignedManagerId
        if let u = unassignedPhaseLabel?.trimmingCharacters(in: .whitespacesAndNewlines), !u.isEmpty {
            next.unassignedPhaseLabel = u
        } else {
            next.meta.put("unassigned_phase_label", .null)
        }
        next.updatedAt = Date()
        return next
    }
}

// MARK: - Project Extensions
extension Project {
    var displayName: String {
        return name
    }
    
    var displayLocation: String {
        return location ?? "No location specified"
    }
    
    var formattedCreatedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: createdAt)
    }
    
    var statusText: String {
        isActive ? "Active" : "Inactive"
    }
    
    var statusColor: String {
        isActive ? "green" : "gray"
    }
} 