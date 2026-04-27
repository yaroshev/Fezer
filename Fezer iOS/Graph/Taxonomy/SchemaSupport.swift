import Foundation

// ============================================================================
// SCHEMA SUPPORT — Type aliases, bridge helpers, DB constants.
//
// Split files in this directory:
//   V2Taxonomy       – object/event/relationship/location/inventory-event enums
//   V2Actions        – InventoryEvent display, TaskAction, legacy compat
//   V2MetaAccessors  – ObjectRecord.meta typed read/write
//   V2Factories      – Obj.tool(), .supply(), .bundle(), .category()
//   V2Display        – display formatting, icons, event display
//   ItemStatus       – shared status enum + compartment progress
// ============================================================================

// MARK: - Type aliases: everything is an Object

typealias Tool = Obj
typealias Supply = Obj
typealias ToolBundle = Obj
typealias ToolCategory = Obj

typealias ToolLog = Evt
typealias SupplyLog = Evt
typealias TaskLog = Evt

typealias Site = Obj
typealias Note = Obj

// MARK: - Bridge helpers

extension Optional where Wrapped == String {
    var nonEmptyTrimmed: String? {
        guard let value = self, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return value
    }
}

extension UUID {
    var shortUUID: String { String(uuidString.prefix(8)).uppercased() }
}

extension Dictionary where Key == String, Value == JSONValue {
    mutating func put(_ key: String, _ value: JSONValue) {
        if value == .null { self.removeValue(forKey: key) }
        else { self[key] = value }
    }
}

// MARK: - DB constants

enum DB {
    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { inner in
            let value = try inner.singleValueContainer().decode(String.self)
            return Formatters.parseISO8601(value)
        }
        return d
    }()

    static let objSelect = "id, org_id, type, name, status, meta, created_by, created_at, updated_at, org:org_id(name, slug)"
    /// Same as `objSelect` without `meta` — use only for list endpoints where callers do not read `meta` (most inventory/task flows need full `meta`).
    static let objSelectList = "id, org_id, type, name, status, created_by, created_at, updated_at, org:org_id(name, slug)"
    static let evtSelect = "id, object_id, org_id, type, actor_id, payload, occurred_at"
    /// Timeline-style fetch without `payload` (smaller JSON). Requires `EventRecord` to tolerate empty payload.
    static let evtSelectList = "id, object_id, org_id, type, actor_id, occurred_at"
    static let edgeSelect = "id, subject_id, predicate, target_id, org_id, created_by, valid_from, valid_until, meta, created_at"
    static let locSelect = "id, object_id, org_id, lat, lng, label, site_id, source, recorded_by, recorded_at"
    static let orgSelect = "id, name, slug, image_url, parent_id, created_by, created_at, updated_at, meta"
    static let orgMemberSelect = "id, org_id, user_id, role, joined_at"
}
