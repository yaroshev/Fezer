import Foundation

// MARK: - Supply Model

struct Supply: InventoryItem {
    let id: UUID
    var name: String
    var qrCode: String?
    var status: ItemStatus
    var assignedTo: UUID?
    var category: String?
    var purchasePrice: Double?
    var serialNumber: String?
    var projectId: UUID?
    let createdAt: Date
    var projectName: String?
    var projectLocation: String?
    var quantity: Int
    var unit: String?
    /// Optional capacity for progress bar; when set, progress = quantity / maxQuantity
    var maxQuantity: Int?
    /// Total containers (e.g. 10 boxes). With unitCapacity, enables compartment display.
    var unitCount: Int?
    /// Pieces per container when full (e.g. 50 nails per box).
    var unitCapacity: Int?
    /// Per-container remaining [37, 16, 25]. When set, each box tracked independently. quantity = sum.
    var unitQuantities: [Int]?
    /// Per-box QR codes. Same count as unitQuantities. Scan to use from specific box.
    var unitQrCodes: [String]?
    /// Container type for display: "boxes", "bundles", "pallets", etc. Default "boxes".
    var containerUnit: String?
    var companyId: UUID?
    var createdBy: UUID?
    var imageUrl: String?

    init(
        id: UUID = UUID(),
        name: String,
        qrCode: String? = nil,
        status: ItemStatus = .available,
        assignedTo: UUID? = nil,
        category: String? = nil,
        purchasePrice: Double? = nil,
        serialNumber: String? = nil,
        projectId: UUID? = nil,
        createdAt: Date = Date(),
        projectName: String? = nil,
        projectLocation: String? = nil,
        quantity: Int = 0,
        unit: String? = nil,
        maxQuantity: Int? = nil,
        unitCount: Int? = nil,
        unitCapacity: Int? = nil,
        unitQuantities: [Int]? = nil,
        unitQrCodes: [String]? = nil,
        containerUnit: String? = nil,
        companyId: UUID? = nil,
        createdBy: UUID? = nil,
        imageUrl: String? = nil
    ) {
        self.id = id
        self.name = name
        self.qrCode = qrCode
        self.status = status
        self.assignedTo = assignedTo
        self.category = category
        self.purchasePrice = purchasePrice
        self.serialNumber = serialNumber
        self.projectId = projectId
        self.createdAt = createdAt
        self.projectName = projectName
        self.projectLocation = projectLocation
        self.quantity = quantity
        self.unit = unit
        self.maxQuantity = maxQuantity
        self.unitCount = unitCount
        self.unitCapacity = unitCapacity
        self.unitQuantities = unitQuantities
        self.unitQrCodes = unitQrCodes
        self.containerUnit = containerUnit
        self.companyId = companyId
        self.createdBy = createdBy
        self.imageUrl = imageUrl
    }

    var isPersonal: Bool { companyId == nil }
}

// MARK: - Progress (for consumable display)

extension Supply {
    /// Total capacity: compartment mode (unitCount × unitCapacity) or flat maxQuantity.
    var effectiveTotalCapacity: Int? {
        if let uc = unitCount, let cap = unitCapacity, uc > 0, cap > 0 {
            return uc * cap
        }
        return maxQuantity
    }

    /// Progress as fraction 0...1 when capacity is set.
    var progressFraction: Double? {
        guard let cap = effectiveTotalCapacity, cap > 0 else { return nil }
        return min(1, Swift.max(0, Double(quantity) / Double(cap)))
    }

    /// Whether to show progress bar.
    var showsProgressBar: Bool {
        effectiveTotalCapacity != nil && (effectiveTotalCapacity ?? 0) > 0
    }

    var quantityDisplay: String {
        let unitStr = unit.map { " \($0)" } ?? ""
        return "\(quantity)\(unitStr)"
    }

    /// True when both unitCount and unitCapacity are set—enables compartment-style display.
    var hasCompartments: Bool {
        guard let uc = unitCount, let cap = unitCapacity, uc > 0, cap > 0 else { return false }
        return true
    }
}

// MARK: - Compartment Progress (shows REMAINING: "3/3 boxes" = all full)

struct SupplyCompartmentProgress {
    /// Full containers remaining (100% full).
    let fullContainersRemaining: Int
    /// Remaining equivalent as fraction of one container (0..<1). Sum of partial fills.
    let partialEquivalent: Double
    let totalContainers: Int
    let perContainerCapacity: Int
    let unitLabel: String

    /// Compact: "3/3 boxes" or "2½/3 boxes" or "1.1/3 boxes" (multiple partials)
    var compactDisplay: String {
        if partialEquivalent > 0.01, partialEquivalent < 0.99 {
            let frac = fractionChar(partialEquivalent)
            return "\(fullContainersRemaining)\(frac)/\(totalContainers) \(unitLabel)"
        }
        if partialEquivalent >= 0.99 {
            return "\(fullContainersRemaining + 1)/\(totalContainers) \(unitLabel)"
        }
        return "\(fullContainersRemaining)/\(totalContainers) \(unitLabel)"
    }

    /// Ultra-compact for list row.
    var ultraCompactDisplay: String { compactDisplay }

    private func fractionChar(_ f: Double) -> String {
        if f <= 0.15 { return "¼" }
        if f <= 0.35 { return "⅓" }
        if f <= 0.65 { return "½" }
        if f <= 0.85 { return "⅔" }
        return "¾"
    }
}

extension Supply {
    /// Resolved per-container quantities. Uses unitQuantities when set; otherwise derives from quantity (FIFO).
    var resolvedUnitQuantities: [Int]? {
        guard let uc = unitCount, let cap = unitCapacity, uc > 0, cap > 0 else { return nil }
        if let uq = unitQuantities, uq.count == uc {
            return uq
        }
        var remaining = quantity
        var result: [Int] = []
        for _ in 0..<uc {
            let inThis = min(remaining, cap)
            remaining -= inThis
            result.append(inThis)
        }
        return result
    }

    /// Per-box QR codes. Uses unitQrCodes when set; else generates SPLY-{id}-1, SPLY-{id}-2, etc.
    func qrCode(forBoxIndex index: Int) -> String {
        guard let codes = unitQrCodes, index < codes.count, !codes[index].isEmpty else {
            return "SPLY-\(id.uuidString.prefix(8))-\(index + 1)"
        }
        return codes[index]
    }

    /// Compartment progress when hasCompartments; nil otherwise.
    var compartmentProgress: SupplyCompartmentProgress? {
        guard let uq = resolvedUnitQuantities, let cap = unitCapacity, cap > 0 else { return nil }
        let uc = uq.count
        var fullRemaining = 0
        var partialSum: Double = 0
        for q in uq {
            if q >= cap {
                fullRemaining += 1
            } else if q > 0 {
                partialSum += Double(q) / Double(cap)
            }
        }
        return SupplyCompartmentProgress(
            fullContainersRemaining: fullRemaining,
            partialEquivalent: min(0.99, partialSum),
            totalContainers: uc,
            perContainerCapacity: cap,
            unitLabel: containerUnit ?? "boxes"
        )
    }
}

// MARK: - Icon Resolution

extension Supply {
    var iconSystemName: String {
        let haystack = "\(name) \(category ?? "")".lowercased()
        if haystack.contains("screw") || haystack.contains("nail") || haystack.contains("fastener") { return "bolt.fill" }
        if haystack.contains("paint") || haystack.contains("coating") { return "paintbrush.fill" }
        if haystack.contains("tape") || haystack.contains("adhesive") || haystack.contains("glue") { return "bandage.fill" }
        if haystack.contains("wire") || haystack.contains("cable") || haystack.contains("electric") { return "cable.connector" }
        if haystack.contains("pipe") || haystack.contains("plumb") { return "pipe.and.drop.fill" }
        if haystack.contains("sand") || haystack.contains("concrete") || haystack.contains("cement") { return "square.stack.3d.up.fill" }
        if haystack.contains("lumber") || haystack.contains("wood") || haystack.contains("board") { return "rectangle.split.3x1" }
        if haystack.contains("safety") || haystack.contains("ppe") || haystack.contains("mask") { return "shield.fill" }
        if haystack.contains("clean") || haystack.contains("solvent") { return "sparkles" }
        return "shippingbox.fill"
    }
}

// MARK: - Samples

extension Supply {
    static func sample() -> Supply {
        Supply(name: "Sample Adhesive", qrCode: "SPLY-001", category: "Consumables", purchasePrice: 10.0, quantity: 24, unit: "tubes")
    }

    static func sampleSupplies() -> [Supply] {
        [
            sample(),
            Supply(name: "Drywall Screws", category: "Fasteners", purchasePrice: 5.0, quantity: 500, unit: "pcs"),
            Supply(name: "Joint Compound", category: "Consumables", purchasePrice: 18.0, quantity: 4, unit: "buckets"),
        ]
    }
}

// MARK: - Supabase Response

struct SupplyResponse: Codable {
    let id: String
    let name: String
    let qr_code: String?
    let status: String?
    let assigned_to: String?
    let category: String?
    let purchase_price: Double?
    let serial_number: String?
    let project_id: String?
    let created_at: String
    let quantity: Int?
    let unit: String?
    let max_quantity: Int?
    let unit_count: Int?
    let unit_capacity: Int?
    let unit_quantities: [Int]?
    let unit_qr_codes: [String]?
    let container_unit: String?
    let company_id: String?
    let created_by: String?
    let image_url: String?
    let projects: ProjectRef?

    struct ProjectRef: Codable {
        let name: String?
        let location: String?
    }

    /// Supplies only use available + low. Map maintenance/checkedOut/lost → available.
    private static func normalizeSupplyStatus(_ raw: String) -> ItemStatus {
        let s = ItemStatus(rawValue: raw) ?? .available
        switch s {
        case .available, .low: return s
        case .checkedOut, .maintenance, .lost: return .available
        }
    }

    func toSupply() -> Supply? {
        guard let supplyId = UUID(uuidString: id) else { return nil }
        return Supply(
            id: supplyId,
            name: name,
            qrCode: qr_code,
            status: Self.normalizeSupplyStatus(status ?? "available"),
            assignedTo: assigned_to.flatMap(UUID.init(uuidString:)),
            category: category,
            purchasePrice: purchase_price,
            serialNumber: serial_number,
            projectId: project_id.flatMap(UUID.init(uuidString:)),
            createdAt: Formatters.parseISO8601(created_at),
            projectName: projects?.name,
            projectLocation: projects?.location,
            quantity: quantity ?? 0,
            unit: unit,
            maxQuantity: max_quantity,
            unitCount: unit_count,
            unitCapacity: unit_capacity,
            unitQuantities: unit_quantities,
            unitQrCodes: unit_qr_codes,
            containerUnit: container_unit,
            companyId: company_id.flatMap(UUID.init(uuidString:)),
            createdBy: created_by.flatMap(UUID.init(uuidString:)),
            imageUrl: image_url
        )
    }
}

// MARK: - Supabase Insert

struct SupplyInsert: Codable {
    let id: String
    let name: String
    let qr_code: String?
    let status: String
    let assigned_to: String?
    let category: String?
    let purchase_price: Double?
    let serial_number: String?
    let project_id: String?
    let created_at: String
    let quantity: Int
    let unit: String?
    let max_quantity: Int?
    let unit_count: Int?
    let unit_capacity: Int?
    let unit_quantities: [Int]?
    let unit_qr_codes: [String]?
    let container_unit: String?
    let company_id: String?
    let created_by: String?
    let image_url: String?

    init(from supply: Supply) {
        self.id = supply.id.uuidString
        self.name = supply.name
        self.qr_code = {
            if let code = supply.qrCode, !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return code
            }
            return "SPLY-\(String(supply.id.uuidString.prefix(8)).uppercased())"
        }()
        self.status = supply.status.rawValue
        self.assigned_to = supply.assignedTo?.uuidString
        self.category = supply.category
        self.purchase_price = supply.purchasePrice
        self.serial_number = supply.serialNumber
        self.project_id = supply.projectId?.uuidString
        self.created_at = Formatters.iso8601.string(from: supply.createdAt)
        self.quantity = supply.quantity
        self.unit = supply.unit
        self.max_quantity = supply.maxQuantity
        self.unit_count = supply.unitCount
        self.unit_capacity = supply.unitCapacity
        self.unit_quantities = supply.unitQuantities
        self.unit_qr_codes = supply.unitQrCodes
        self.container_unit = supply.containerUnit
        self.company_id = supply.companyId?.uuidString
        self.created_by = supply.createdBy?.uuidString
        self.image_url = supply.imageUrl
    }
}

// MARK: - Supabase Update

struct SupplyUpdate: Encodable {
    let name: String?
    let qr_code: String?
    let status: String?
    let assigned_to: String?
    let category: String?
    let purchase_price: Double?
    let serial_number: String?
    let project_id: String?
    let quantity: Int?
    let unit: String?
    let max_quantity: Int?
    let unit_count: Int?
    let unit_capacity: Int?
    let unit_quantities: [Int]?
    let unit_qr_codes: [String]?
    let container_unit: String?
    let image_url: String?
    let encodeProjectIdAsNull: Bool
    let encodeImageUrlAsNull: Bool

    private enum CodingKeys: String, CodingKey {
        case name, qr_code, status, assigned_to, category, purchase_price, serial_number, project_id, quantity, unit, max_quantity, unit_count, unit_capacity, unit_quantities, unit_qr_codes, container_unit, image_url
    }

    init(
        name: String? = nil,
        qrCode: String? = nil,
        status: ItemStatus? = nil,
        assignedTo: UUID? = nil,
        category: String? = nil,
        purchasePrice: Double? = nil,
        serialNumber: String? = nil,
        projectId: UUID? = nil,
        quantity: Int? = nil,
        unit: String? = nil,
        maxQuantity: Int? = nil,
        unitCount: Int? = nil,
        unitCapacity: Int? = nil,
        unitQuantities: [Int]? = nil,
        unitQrCodes: [String]? = nil,
        containerUnit: String? = nil,
        imageUrl: String? = nil,
        encodeProjectIdAsNull: Bool = false,
        encodeImageUrlAsNull: Bool = false
    ) {
        self.name = name
        self.qr_code = qrCode
        self.status = status?.rawValue
        self.assigned_to = assignedTo?.uuidString
        self.category = category
        self.purchase_price = purchasePrice
        self.serial_number = serialNumber
        self.project_id = projectId?.uuidString
        self.quantity = quantity
        self.unit = unit
        self.max_quantity = maxQuantity
        self.unit_count = unitCount
        self.unit_capacity = unitCapacity
        self.unit_quantities = unitQuantities
        self.unit_qr_codes = unitQrCodes
        self.container_unit = containerUnit
        self.image_url = imageUrl
        self.encodeProjectIdAsNull = encodeProjectIdAsNull
        self.encodeImageUrlAsNull = encodeImageUrlAsNull
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(qr_code, forKey: .qr_code)
        try container.encodeIfPresent(status, forKey: .status)
        try container.encodeIfPresent(assigned_to, forKey: .assigned_to)
        try container.encodeIfPresent(category, forKey: .category)
        try container.encodeIfPresent(purchase_price, forKey: .purchase_price)
        try container.encodeIfPresent(serial_number, forKey: .serial_number)
        try container.encodeIfPresent(quantity, forKey: .quantity)
        try container.encodeIfPresent(unit, forKey: .unit)
        try container.encodeIfPresent(max_quantity, forKey: .max_quantity)
        try container.encodeIfPresent(unit_count, forKey: .unit_count)
        try container.encodeIfPresent(unit_capacity, forKey: .unit_capacity)
        try container.encodeIfPresent(unit_quantities, forKey: .unit_quantities)
        try container.encodeIfPresent(unit_qr_codes, forKey: .unit_qr_codes)
        try container.encodeIfPresent(container_unit, forKey: .container_unit)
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
    }
}
