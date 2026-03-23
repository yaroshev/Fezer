import Foundation

#if canImport(UIKit)
import UIKit
#endif

// MARK: - Tool Model

/// Reason for archiving a tool (soft delete).
enum ToolArchiveReason: String, CaseIterable, Identifiable {
    case lost
    case damaged
    case other

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .lost: return "Lost"
        case .damaged: return "Damaged"
        case .other: return "Other"
        }
    }
}

struct Tool: InventoryItem {
    let id: UUID
    var name: String
    var qrCode: String?
    var status: ItemStatus
    var assignedTo: UUID?
    var category: String?
    var categoryId: UUID?
    var tagNames: [String]
    var purchasePrice: Double?
    var serialNumber: String?
    var projectId: UUID?
    let createdAt: Date
    var projectName: String?
    var projectLocation: String?
    var imageUrl: String?
    var bundleId: UUID?
    var bundleName: String?
    var companyId: UUID?
    var companyName: String?
    var createdBy: UUID?
    var archivedAt: Date?
    var archiveReason: String?

    var isArchived: Bool { archivedAt != nil }

    init(
        id: UUID = UUID(),
        name: String,
        qrCode: String? = nil,
        status: ItemStatus = .available,
        assignedTo: UUID? = nil,
        category: String? = nil,
        categoryId: UUID? = nil,
        tagNames: [String] = [],
        purchasePrice: Double? = nil,
        serialNumber: String? = nil,
        projectId: UUID? = nil,
        createdAt: Date = Date(),
        projectName: String? = nil,
        projectLocation: String? = nil,
        imageUrl: String? = nil,
        bundleId: UUID? = nil,
        bundleName: String? = nil,
        companyId: UUID? = nil,
        companyName: String? = nil,
        createdBy: UUID? = nil,
        archivedAt: Date? = nil,
        archiveReason: String? = nil
    ) {
        self.id = id
        self.name = name
        self.qrCode = qrCode
        self.status = status
        self.assignedTo = assignedTo
        self.category = category
        self.categoryId = categoryId
        self.tagNames = tagNames
        self.purchasePrice = purchasePrice
        self.serialNumber = serialNumber
        self.projectId = projectId
        self.createdAt = createdAt
        self.projectName = projectName
        self.projectLocation = projectLocation
        self.imageUrl = imageUrl
        self.bundleId = bundleId
        self.bundleName = bundleName
        self.companyId = companyId
        self.companyName = companyName
        self.createdBy = createdBy
        self.archivedAt = archivedAt
        self.archiveReason = archiveReason
    }

    var isPersonal: Bool { companyId == nil }
}

// MARK: - Icon Resolution

extension Tool {
    var iconSystemName: String {
        Self.resolveIcon(from: iconCandidates)
    }

    static func resolveIcon(from candidates: [String]) -> String {
        let fallback = "wrench.and.screwdriver"
        for name in candidates where !name.isEmpty {
            #if canImport(UIKit)
            if UIImage(systemName: name) != nil { return name }
            #else
            return name
            #endif
        }
        return fallback
    }

    private var iconCandidates: [String] {
        let haystack = "\(name) \(category ?? "") \(tagNames.joined(separator: " "))".lowercased()
        var candidates: [String] = []

        if haystack.contains("hammer") || haystack.contains("mallet") || haystack.contains("sledge") {
            candidates += ["hammer.fill", "hammer"]
        } else if haystack.contains("saw") || haystack.contains("sawzall") || haystack.contains("recip") || haystack.contains("blade") {
            let isPower = haystack.contains("power") || haystack.contains("cordless") || haystack.contains("battery")
            candidates += isPower ? ["sawblade.fill", "sawblade", "bolt.fill"] : ["sawblade.fill", "sawblade"]
        } else if haystack.contains("drill") {
            candidates += ["drill.fill", "drill", "screwdriver"]
        } else if haystack.contains("impact") || haystack.contains("driver") {
            candidates += ["bolt.fill", "bolt", "screwdriver"]
        } else if haystack.contains("screwdriver") {
            candidates += ["screwdriver", "wrench.and.screwdriver"]
        } else if haystack.contains("wrench") || haystack.contains("spanner") {
            candidates += ["wrench.adjustable.fill", "wrench.adjustable", "wrench"]
        } else if haystack.contains("pliers") {
            candidates += ["pliers", "wrench"]
        } else if haystack.contains("tape") || haystack.contains("measure") {
            candidates += ["tape.measure", "ruler"]
        } else if haystack.contains("level") {
            candidates += ["level", "ruler"]
        } else if haystack.contains("paint") || haystack.contains("brush") || haystack.contains("roller") {
            candidates += ["paintbrush.fill", "paintbrush"]
        } else if haystack.contains("safety") || haystack.contains("ppe") || haystack.contains("helmet") {
            candidates += ["shield.fill", "shield"]
        } else if haystack.contains("light") || haystack.contains("flash") {
            candidates += ["flashlight.on.fill", "flashlight.on", "lightbulb.fill"]
        } else if haystack.contains("ladder") || haystack.contains("scaffold") {
            candidates += ["ladder", "rectangle.split.3x1"]
        }

        if haystack.contains("power") { candidates += ["bolt.fill", "bolt"] }
        if haystack.contains("hand") { candidates += ["hammer.fill", "hammer"] }
        if haystack.contains("measuring") { candidates += ["tape.measure", "ruler"] }
        if haystack.contains("electric") || haystack.contains("wire") { candidates += ["bolt.circle.fill", "bolt.circle"] }
        if haystack.contains("plumb") || haystack.contains("pipe") { candidates += ["pipe.and.wrench", "wrench"] }
        if haystack.contains("clean") { candidates += ["sparkles"] }

        candidates += ["wrench.and.screwdriver"]
        return candidates
    }
}

// MARK: - Samples

extension Tool {
    static func sample() -> Tool {
        Tool(name: "Sample Drill", qrCode: "SAMPLE-001", category: "Power Tools", purchasePrice: 150.00, serialNumber: "SMP-2024-001")
    }

    static func sampleTools() -> [Tool] {
        [
            Tool(name: "Cordless Drill", qrCode: "DRILL-001", category: "Power Tools", purchasePrice: 150.00, serialNumber: "DRL-2024-001"),
            Tool(name: "Circular Saw", qrCode: "SAW-002", status: .checkedOut, category: "Power Tools", purchasePrice: 200.00, serialNumber: "SAW-2024-002"),
            Tool(name: "Hammer", qrCode: "HAMMER-003", category: "Hand Tools", purchasePrice: 25.00, serialNumber: "HAM-2024-003"),
        ]
    }
}

// MARK: - Supabase Response

struct ToolResponse: Codable {
    let id: String
    let name: String
    let qr_code: String?
    let status: String?
    let assigned_to: String?
    let category_id: String?
    let tag_names: [String]?
    let purchase_price: Double?
    let serial_number: String?
    let project_id: String?
    let created_at: String
    let image_url: String?
    let bundle_id: String?
    let company_id: String?
    let created_by: String?
    let archived_at: String?
    let archived_reason: String?
    let projects: ProjectRef?
    let tool_categories: CategoryRef?
    let tool_bundles: BundleRef?
    let companies: CompanyRef?

    struct ProjectRef: Codable {
        let name: String?
        let location: String?
    }

    struct CategoryRef: Codable {
        let name: String?
    }

    struct BundleRef: Codable {
        let name: String?
    }

    struct CompanyRef: Codable {
        let name: String?
    }

    /// Low stock is for supplies only; coerce legacy or mistaken API values for tools.
    private static func normalizeToolStatus(_ raw: String) -> ItemStatus {
        let s = ItemStatus(rawValue: raw) ?? .available
        switch s {
        case .available, .checkedOut, .maintenance, .lost: return s
        case .low: return .available
        }
    }

    func toTool() -> Tool? {
        guard let toolId = UUID(uuidString: id) else { return nil }
        return Tool(
            id: toolId,
            name: name,
            qrCode: qr_code,
            status: Self.normalizeToolStatus(status ?? "available"),
            assignedTo: assigned_to.flatMap(UUID.init(uuidString:)),
            category: tool_categories?.name,
            categoryId: category_id.flatMap(UUID.init(uuidString:)),
            tagNames: tag_names ?? [],
            purchasePrice: purchase_price,
            serialNumber: serial_number,
            projectId: project_id.flatMap(UUID.init(uuidString:)),
            createdAt: Formatters.parseISO8601(created_at),
            projectName: projects?.name,
            projectLocation: projects?.location,
            imageUrl: image_url,
            bundleId: bundle_id.flatMap(UUID.init(uuidString:)),
            bundleName: tool_bundles?.name,
            companyId: company_id.flatMap(UUID.init(uuidString:)),
            companyName: companies?.name,
            createdBy: created_by.flatMap(UUID.init(uuidString:)),
            archivedAt: archived_at.flatMap(Formatters.parseISO8601),
            archiveReason: archived_reason
        )
    }
}

// Keep old name available for any lingering references
typealias ToolWithProjectResponse = ToolResponse

// MARK: - Supabase Insert

struct ToolInsert: Codable {
    let id: String
    let name: String
    let qr_code: String?
    let status: String
    let assigned_to: String?
    let category_id: String?
    let tag_names: [String]?
    let purchase_price: Double?
    let serial_number: String?
    let project_id: String?
    let created_at: String
    let image_url: String?
    let bundle_id: String?
    let company_id: String?
    let created_by: String?

    init(from tool: Tool) {
        self.id = tool.id.uuidString
        self.name = tool.name
        self.qr_code = {
            if let code = tool.qrCode, !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return code
            }
            return "TOOL-\(String(tool.id.uuidString.prefix(8)).uppercased())"
        }()
        self.status = tool.status.rawValue
        self.assigned_to = tool.assignedTo?.uuidString
        self.category_id = tool.categoryId?.uuidString
        self.tag_names = tool.tagNames.isEmpty ? nil : tool.tagNames
        self.purchase_price = tool.purchasePrice
        self.serial_number = tool.serialNumber
        self.project_id = tool.projectId?.uuidString
        self.created_at = Formatters.iso8601.string(from: tool.createdAt)
        self.image_url = tool.imageUrl
        self.bundle_id = tool.bundleId?.uuidString
        self.company_id = tool.companyId?.uuidString
        self.created_by = tool.createdBy?.uuidString
    }
}

// MARK: - Supabase Update

struct ToolUpdate: Encodable {
    let name: String?
    let qr_code: String?
    let status: String?
    let assigned_to: String?
    let category: String?
    let category_id: String?
    let tag_names: [String]?
    let purchase_price: Double?
    let serial_number: String?
    let project_id: String?
    let image_url: String?
    let bundle_id: String?
    let company_id: String?
    let archived_at: String?
    let archived_reason: String?
    let encodeProjectIdAsNull: Bool
    let encodeCategoryIdAsNull: Bool
    let encodeImageUrlAsNull: Bool
    let encodeBundleIdAsNull: Bool
    let encodeCompanyIdAsNull: Bool
    let encodeArchivedAsNull: Bool

    private enum CodingKeys: String, CodingKey {
        case name, qr_code, status, assigned_to, category, category_id, tag_names, purchase_price, serial_number, project_id, image_url, bundle_id, company_id, archived_at, archived_reason
    }

    init(
        name: String? = nil,
        qrCode: String? = nil,
        status: ItemStatus? = nil,
        assignedTo: UUID? = nil,
        category: String? = nil,
        categoryId: UUID? = nil,
        tagNames: [String]? = nil,
        purchasePrice: Double? = nil,
        serialNumber: String? = nil,
        projectId: UUID? = nil,
        imageUrl: String? = nil,
        bundleId: UUID? = nil,
        companyId: UUID? = nil,
        archivedAt: String? = nil,
        archiveReason: String? = nil,
        encodeProjectIdAsNull: Bool = false,
        encodeCategoryIdAsNull: Bool = false,
        encodeImageUrlAsNull: Bool = false,
        encodeBundleIdAsNull: Bool = false,
        encodeCompanyIdAsNull: Bool = false,
        encodeArchivedAsNull: Bool = false
    ) {
        self.name = name
        self.qr_code = qrCode
        self.status = status?.rawValue
        self.assigned_to = assignedTo?.uuidString
        self.category = category
        self.category_id = categoryId?.uuidString
        self.tag_names = tagNames
        self.purchase_price = purchasePrice
        self.serial_number = serialNumber
        self.project_id = projectId?.uuidString
        self.image_url = imageUrl
        self.bundle_id = bundleId?.uuidString
        self.company_id = companyId?.uuidString
        self.archived_at = archivedAt
        self.archived_reason = archiveReason
        self.encodeProjectIdAsNull = encodeProjectIdAsNull
        self.encodeCategoryIdAsNull = encodeCategoryIdAsNull
        self.encodeImageUrlAsNull = encodeImageUrlAsNull
        self.encodeBundleIdAsNull = encodeBundleIdAsNull
        self.encodeCompanyIdAsNull = encodeCompanyIdAsNull
        self.encodeArchivedAsNull = encodeArchivedAsNull
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(qr_code, forKey: .qr_code)
        try container.encodeIfPresent(status, forKey: .status)
        try container.encodeIfPresent(assigned_to, forKey: .assigned_to)
        if encodeCategoryIdAsNull {
            try container.encodeNil(forKey: .category_id)
        } else {
            try container.encodeIfPresent(category_id, forKey: .category_id)
        }
        try container.encodeIfPresent(tag_names, forKey: .tag_names)
        try container.encodeIfPresent(purchase_price, forKey: .purchase_price)
        try container.encodeIfPresent(serial_number, forKey: .serial_number)
        if encodeProjectIdAsNull {
            try container.encodeNil(forKey: .project_id)
        } else {
            try container.encodeIfPresent(project_id, forKey: .project_id)
        }
        if encodeImageUrlAsNull {
            try container.encodeNil(forKey: .image_url)
        } else {
            try container.encodeIfPresent(image_url, forKey: .image_url)
        }
        if encodeBundleIdAsNull {
            try container.encodeNil(forKey: .bundle_id)
        } else {
            try container.encodeIfPresent(bundle_id, forKey: .bundle_id)
        }
        if encodeCompanyIdAsNull {
            try container.encodeNil(forKey: .company_id)
        } else {
            try container.encodeIfPresent(company_id, forKey: .company_id)
        }
        if encodeArchivedAsNull {
            try container.encodeNil(forKey: .archived_at)
            try container.encodeNil(forKey: .archived_reason)
        } else {
            try container.encodeIfPresent(archived_at, forKey: .archived_at)
            try container.encodeIfPresent(archived_reason, forKey: .archived_reason)
        }
    }
}
