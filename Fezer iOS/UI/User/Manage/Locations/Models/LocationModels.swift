import Foundation
import SwiftUI

// MARK: - Location Type
enum LocationType: String, Codable, CaseIterable, Hashable {
    case site = "site"
    case building = "building"
    case level = "level"
    case unit = "unit"
    case room = "room"
    case asset = "asset"
    case zone = "zone"
    case area = "area"

    var displayName: String {
        switch self {
        case .site:     return "Site"
        case .building: return "Building"
        case .level:    return "Level"
        case .unit:     return "Unit"
        case .room:     return "Room"
        case .asset:    return "Asset"
        case .zone:     return "Zone"
        case .area:     return "Area"
        }
    }

    var icon: String {
        switch self {
        case .site:     return "map.fill"
        case .building: return "building.2.fill"
        case .level:    return "stairs"
        case .unit:     return "square.split.2x2.fill"
        case .room:     return "door.left.hand.open"
        case .asset:    return "wrench.and.screwdriver.fill"
        case .zone:     return "mappin.and.ellipse"
        case .area:     return "rectangle.dashed"
        }
    }

    var color: Color {
        switch self {
        case .site:     return .brown
        case .building: return .blue
        case .level:    return .indigo
        case .unit:     return .purple
        case .room:     return .teal
        case .asset:    return .orange
        case .zone:     return .green
        case .area:     return .gray
        }
    }

    var uiColor: UIColor {
        switch self {
        case .site:     return .brown
        case .building: return .systemBlue
        case .level:    return .systemIndigo
        case .unit:     return .systemPurple
        case .room:     return .systemTeal
        case .asset:    return .systemOrange
        case .zone:     return .systemGreen
        case .area:     return .systemGray
        }
    }

    var allowedChildTypes: [LocationType] {
        switch self {
        case .site:     return [.building, .zone, .area]
        case .building: return [.level, .zone, .area]
        case .level:    return [.unit, .room, .zone, .area]
        case .unit:     return [.room, .asset]
        case .room:     return [.asset]
        case .asset:    return []
        case .zone:     return [.building, .unit, .room, .asset, .area]
        case .area:     return [.unit, .room, .asset]
        }
    }

    var sortOrder: Int {
        switch self {
        case .site:     return 0
        case .building: return 1
        case .level:    return 2
        case .unit:     return 3
        case .room:     return 4
        case .asset:    return 5
        case .zone:     return 6
        case .area:     return 7
        }
    }
}

// MARK: - Child Numbering Style
enum ChildNumberingStyle: String, CaseIterable {
    case floorBased
    case restart
    case sequential

    var label: String {
        switch self {
        case .floorBased: return "Floor-based"
        case .restart:    return "Per parent"
        case .sequential: return "Sequential"
        }
    }

    var hint: String {
        switch self {
        case .floorBased: return "101, 201, 301…"
        case .restart:    return "1, 2, 3 each"
        case .sequential: return "1 through N"
        }
    }
}

// MARK: - Location Model
struct Location: Identifiable, Codable, Hashable {
    let id: UUID
    let projectId: UUID
    let companyId: UUID
    var parentLocationId: UUID?
    var name: String
    var code: String?
    var locationType: LocationType
    var sortOrder: Int
    var drawingId: UUID?
    var geometryX: Double?
    var geometryY: Double?
    var geometryType: String?
    var geometryData: String?
    var metadata: String?
    var isActive: Bool
    let createdBy: UUID
    let createdAt: Date
    var updatedAt: Date

    var displayCode: String {
        code ?? ""
    }

    var fullLabel: String {
        if let code = code, !code.isEmpty {
            return "\(code) — \(name)"
        }
        return name
    }

    var hasGeometry: Bool {
        geometryX != nil && geometryY != nil
    }

    init(
        id: UUID = UUID(),
        projectId: UUID,
        companyId: UUID,
        parentLocationId: UUID? = nil,
        name: String,
        code: String? = nil,
        locationType: LocationType = .zone,
        sortOrder: Int = 0,
        drawingId: UUID? = nil,
        geometryX: Double? = nil,
        geometryY: Double? = nil,
        geometryType: String? = nil,
        geometryData: String? = nil,
        metadata: String? = nil,
        isActive: Bool = true,
        createdBy: UUID,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.projectId = projectId
        self.companyId = companyId
        self.parentLocationId = parentLocationId
        self.name = name
        self.code = code
        self.locationType = locationType
        self.sortOrder = sortOrder
        self.drawingId = drawingId
        self.geometryX = geometryX
        self.geometryY = geometryY
        self.geometryType = geometryType
        self.geometryData = geometryData
        self.metadata = metadata
        self.isActive = isActive
        self.createdBy = createdBy
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

// MARK: - Location with Progress (from view)
struct LocationWithProgress: Identifiable, Codable, Hashable {
    let id: UUID
    var parentLocationId: UUID?
    let projectId: UUID
    let companyId: UUID
    var name: String
    var code: String?
    var locationType: String
    var sortOrder: Int
    var drawingId: UUID?
    var geometryX: Double?
    var geometryY: Double?
    var geometryType: String?
    var geometryData: String?
    var metadata: String?
    var isActive: Bool
    let createdBy: UUID
    let createdAt: Date
    var updatedAt: Date

    var totalTasks: Int
    var completedTasks: Int
    var activeTasks: Int
    var directTotalTasks: Int
    var directCompletedTasks: Int
    var childCount: Int
    var progressPercent: Double

    var locationTypeEnum: LocationType {
        LocationType(rawValue: locationType) ?? .zone
    }

    var hasChildren: Bool { childCount > 0 }

    var fullLabel: String {
        if let code = code, !code.isEmpty {
            return "\(code) — \(name)"
        }
        return name
    }
}

// MARK: - Location Drawing
struct LocationDrawing: Identifiable, Codable, Hashable {
    let id: UUID
    let locationId: UUID
    var name: String
    let filePath: String
    let fileName: String
    let fileSize: Int64
    let fileType: String
    var sortOrder: Int
    let uploadedBy: UUID
    let createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        locationId: UUID,
        name: String,
        filePath: String,
        fileName: String,
        fileSize: Int64,
        fileType: String,
        sortOrder: Int = 0,
        uploadedBy: UUID,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.locationId = locationId
        self.name = name
        self.filePath = filePath
        self.fileName = fileName
        self.fileSize = fileSize
        self.fileType = fileType
        self.sortOrder = sortOrder
        self.uploadedBy = uploadedBy
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

// MARK: - Location Tree Node (client-side computed)
class LocationTreeNode: Identifiable, ObservableObject {
    let location: LocationWithProgress
    var children: [LocationTreeNode]
    var depth: Int

    var id: UUID { location.id }

    init(location: LocationWithProgress, children: [LocationTreeNode] = [], depth: Int = 0) {
        self.location = location
        self.children = children
        self.depth = depth
    }
}

// MARK: - Database Response Models

/// PostgREST returns `jsonb` as JSON values, not strings; decode any JSON shape into optional text for the domain model.
fileprivate struct LocationJSONCodingKey: CodingKey {
    var stringValue: String
    init?(stringValue: String) { self.stringValue = stringValue }
    var intValue: Int? { nil }
    init?(intValue: Int) { nil }
}

fileprivate enum LocationJSONValue: Decodable {
    case null
    case string(String)
    case bool(Bool)
    case number(Double)
    case array([LocationJSONValue])
    case object([String: LocationJSONValue])

    init(from decoder: Decoder) throws {
        if var unkeyed = try? decoder.unkeyedContainer() {
            var items: [LocationJSONValue] = []
            while !unkeyed.isAtEnd {
                items.append(try unkeyed.decode(LocationJSONValue.self))
            }
            self = .array(items)
            return
        }
        if let keyed = try? decoder.container(keyedBy: LocationJSONCodingKey.self) {
            var dict: [String: LocationJSONValue] = [:]
            for key in keyed.allKeys {
                dict[key.stringValue] = try keyed.decode(LocationJSONValue.self, forKey: key)
            }
            self = .object(dict)
            return
        }
        let c = try decoder.singleValueContainer()
        if c.decodeNil() {
            self = .null
            return
        }
        if let s = try? c.decode(String.self) {
            self = .string(s)
            return
        }
        if let b = try? c.decode(Bool.self) {
            self = .bool(b)
            return
        }
        if let i = try? c.decode(Int.self) {
            self = .number(Double(i))
            return
        }
        if let d = try? c.decode(Double.self) {
            self = .number(d)
            return
        }
        throw DecodingError.dataCorruptedError(in: c, debugDescription: "Unsupported JSON value for jsonb field")
    }

    private var nsObjectForSerialization: Any {
        switch self {
        case .null: return NSNull()
        case .string(let s): return s
        case .bool(let b): return b
        case .number(let d): return d
        case .array(let a): return a.map { $0.nsObjectForSerialization }
        case .object(let o): return o.mapValues { $0.nsObjectForSerialization }
        }
    }

    /// String scalars as plain text; objects/arrays as canonical JSON text.
    var normalizedString: String? {
        switch self {
        case .null:
            return nil
        case .string(let s):
            return s
        case .bool(let b):
            return b ? "true" : "false"
        case .number(let d):
            return String(d)
        case .array, .object:
            let raw = nsObjectForSerialization
            guard JSONSerialization.isValidJSONObject(raw),
                  let data = try? JSONSerialization.data(withJSONObject: raw),
                  let str = String(data: data, encoding: .utf8) else { return nil }
            return str
        }
    }
}

fileprivate struct JSONBOptionalText: Codable, Hashable {
    let value: String?

    init(from decoder: Decoder) throws {
        let parsed = try LocationJSONValue(from: decoder)
        if case .null = parsed {
            value = nil
        } else {
            value = parsed.normalizedString
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        if let v = value {
            try c.encode(v)
        } else {
            try c.encodeNil()
        }
    }
}

struct LocationResponse: Codable {
    let id: String
    let project_id: String
    let company_id: String
    let parent_location_id: String?
    let name: String
    let code: String?
    let location_type: String
    let sort_order: Int
    let drawing_id: String?
    let geometry_x: Double?
    let geometry_y: Double?
    let geometry_type: String?
    fileprivate let geometry_data: JSONBOptionalText?
    fileprivate let metadata: JSONBOptionalText?
    let is_active: Bool
    let created_by: String
    let created_at: String
    let updated_at: String
}

struct LocationWithProgressResponse: Codable {
    let id: String
    let parent_location_id: String?
    let project_id: String
    let company_id: String
    let name: String
    let code: String?
    let location_type: String
    let sort_order: Int
    let drawing_id: String?
    let geometry_x: Double?
    let geometry_y: Double?
    let geometry_type: String?
    fileprivate let geometry_data: JSONBOptionalText?
    fileprivate let metadata: JSONBOptionalText?
    let is_active: Bool
    let created_by: String
    let created_at: String
    let updated_at: String
    let total_tasks: Int
    let completed_tasks: Int
    let active_tasks: Int
    let direct_total_tasks: Int
    let direct_completed_tasks: Int
    let child_count: Int
    let progress_percent: Double
}

struct LocationDrawingResponse: Codable {
    let id: String
    let location_id: String
    let name: String
    let file_path: String
    let file_name: String
    let file_size: Int64
    let file_type: String
    let sort_order: Int
    let uploaded_by: String
    let created_at: String
    let updated_at: String
}

// MARK: - Insert/Update Models

struct LocationInsert: Codable {
    let id: String
    let project_id: String
    let company_id: String
    let parent_location_id: String?
    let name: String
    let code: String?
    let location_type: String
    let sort_order: Int
    let drawing_id: String?
    let geometry_x: Double?
    let geometry_y: Double?
    let geometry_type: String?
    let geometry_data: String?
    let metadata: String?
    let is_active: Bool
    let created_by: String
    let created_at: String

    init(from location: Location) {
        self.id = location.id.uuidString
        self.project_id = location.projectId.uuidString
        self.company_id = location.companyId.uuidString
        self.parent_location_id = location.parentLocationId?.uuidString
        self.name = location.name
        self.code = location.code
        self.location_type = location.locationType.rawValue
        self.sort_order = location.sortOrder
        self.drawing_id = location.drawingId?.uuidString
        self.geometry_x = location.geometryX
        self.geometry_y = location.geometryY
        self.geometry_type = location.geometryType
        self.geometry_data = location.geometryData
        self.metadata = location.metadata
        self.is_active = location.isActive
        self.created_by = location.createdBy.uuidString
        self.created_at = ISO8601DateFormatter().string(from: location.createdAt)
    }
}

struct LocationUpdate: Codable {
    let name: String?
    let code: String?
    let parent_location_id: String?
    let location_type: String?
    let sort_order: Int?
    let drawing_id: String?
    let geometry_x: Double?
    let geometry_y: Double?
    let geometry_type: String?
    let geometry_data: String?
    let metadata: String?
    let is_active: Bool?
    let updated_at: String

    init(
        name: String? = nil,
        code: String? = nil,
        parentLocationId: UUID? = nil,
        locationType: LocationType? = nil,
        sortOrder: Int? = nil,
        drawingId: UUID? = nil,
        geometryX: Double? = nil,
        geometryY: Double? = nil,
        geometryType: String? = nil,
        geometryData: String? = nil,
        metadata: String? = nil,
        isActive: Bool? = nil
    ) {
        self.name = name
        self.code = code
        self.parent_location_id = parentLocationId?.uuidString
        self.location_type = locationType?.rawValue
        self.sort_order = sortOrder
        self.drawing_id = drawingId?.uuidString
        self.geometry_x = geometryX
        self.geometry_y = geometryY
        self.geometry_type = geometryType
        self.geometry_data = geometryData
        self.metadata = metadata
        self.is_active = isActive
        self.updated_at = ISO8601DateFormatter().string(from: Date())
    }
}

struct LocationDrawingInsert: Codable {
    let id: String
    let location_id: String
    let name: String
    let file_path: String
    let file_name: String
    let file_size: Int64
    let file_type: String
    let sort_order: Int
    let uploaded_by: String
    let created_at: String

    init(from drawing: LocationDrawing) {
        self.id = drawing.id.uuidString
        self.location_id = drawing.locationId.uuidString
        self.name = drawing.name
        self.file_path = drawing.filePath
        self.file_name = drawing.fileName
        self.file_size = drawing.fileSize
        self.file_type = drawing.fileType
        self.sort_order = drawing.sortOrder
        self.uploaded_by = drawing.uploadedBy.uuidString
        self.created_at = ISO8601DateFormatter().string(from: drawing.createdAt)
    }
}

// MARK: - Bulk Task Generation Parameters
struct BulkTaskLocationParams: Codable {
    let p_location_ids: [String]
    let p_title: String
    let p_description: String?
    let p_category_id: String?
    let p_project_id: String?
    let p_company_id: String?
    let p_priority: String
    let p_status: String
    let p_assigned_to: String?
    let p_due_date: String?
    let p_template_id: String?
}

// MARK: - Converters

extension Location {
    static func fromResponse(_ r: LocationResponse) -> Location? {
        guard let id = UUID(uuidString: r.id),
              let projectId = UUID(uuidString: r.project_id),
              let companyId = UUID(uuidString: r.company_id),
              let createdBy = UUID(uuidString: r.created_by),
              let locationType = LocationType(rawValue: r.location_type),
              let createdAt = Formatters.parseISO8601Optional(r.created_at),
              let updatedAt = Formatters.parseISO8601Optional(r.updated_at) else {
            return nil
        }

        return Location(
            id: id,
            projectId: projectId,
            companyId: companyId,
            parentLocationId: r.parent_location_id.flatMap { UUID(uuidString: $0) },
            name: r.name,
            code: r.code,
            locationType: locationType,
            sortOrder: r.sort_order,
            drawingId: r.drawing_id.flatMap { UUID(uuidString: $0) },
            geometryX: r.geometry_x,
            geometryY: r.geometry_y,
            geometryType: r.geometry_type,
            geometryData: r.geometry_data?.value,
            metadata: r.metadata?.value,
            isActive: r.is_active,
            createdBy: createdBy,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

extension LocationWithProgress {
    static func fromResponse(_ r: LocationWithProgressResponse) -> LocationWithProgress? {
        guard let id = UUID(uuidString: r.id),
              let projectId = UUID(uuidString: r.project_id),
              let companyId = UUID(uuidString: r.company_id),
              let createdBy = UUID(uuidString: r.created_by),
              let createdAt = Formatters.parseISO8601Optional(r.created_at),
              let updatedAt = Formatters.parseISO8601Optional(r.updated_at) else {
            return nil
        }

        return LocationWithProgress(
            id: id,
            parentLocationId: r.parent_location_id.flatMap { UUID(uuidString: $0) },
            projectId: projectId,
            companyId: companyId,
            name: r.name,
            code: r.code,
            locationType: r.location_type,
            sortOrder: r.sort_order,
            drawingId: r.drawing_id.flatMap { UUID(uuidString: $0) },
            geometryX: r.geometry_x,
            geometryY: r.geometry_y,
            geometryType: r.geometry_type,
            geometryData: r.geometry_data?.value,
            metadata: r.metadata?.value,
            isActive: r.is_active,
            createdBy: createdBy,
            createdAt: createdAt,
            updatedAt: updatedAt,
            totalTasks: r.total_tasks,
            completedTasks: r.completed_tasks,
            activeTasks: r.active_tasks,
            directTotalTasks: r.direct_total_tasks,
            directCompletedTasks: r.direct_completed_tasks,
            childCount: r.child_count,
            progressPercent: r.progress_percent
        )
    }
}

extension LocationDrawing {
    static func fromResponse(_ r: LocationDrawingResponse) -> LocationDrawing? {
        guard let id = UUID(uuidString: r.id),
              let locationId = UUID(uuidString: r.location_id),
              let uploadedBy = UUID(uuidString: r.uploaded_by),
              let createdAt = Formatters.parseISO8601Optional(r.created_at),
              let updatedAt = Formatters.parseISO8601Optional(r.updated_at) else {
            return nil
        }

        return LocationDrawing(
            id: id,
            locationId: locationId,
            name: r.name,
            filePath: r.file_path,
            fileName: r.file_name,
            fileSize: r.file_size,
            fileType: r.file_type,
            sortOrder: r.sort_order,
            uploadedBy: uploadedBy,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}
