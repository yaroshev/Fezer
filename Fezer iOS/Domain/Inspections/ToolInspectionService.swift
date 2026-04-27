import Foundation
import Supabase
import UIKit

// MARK: - Tool Inspection Service

final class ToolInspectionService {
    static let shared = ToolInspectionService()

    private let supabase = SupabaseService.shared.supabaseClient
    private var api: PostgrestClient { supabase.schema("api") }

    private init() {}

    private static let templateSelectQuery = "id, org_id, name, meta, created_by, created_at"

    // MARK: - Template (V2: api.object type='inspection_template' + relationship 'template_for')

    func fetchTemplate(forTool toolId: UUID) async throws -> ToolInspectionTemplate? {
        struct RelRow: Decodable { let subject_id: String }
        let relResponse = try await api.from("relationship")
            .select("subject_id")
            .eq("predicate", value: RelationshipRecord.templateFor)
            .eq("target_id", value: toolId.uuidString)
            .is("valid_until", value: nil)
            .limit(1)
            .execute()
        let rels = try JSONDecoder().decode([RelRow].self, from: relResponse.data)
        guard let templateId = rels.first?.subject_id else { return nil }

        let response = try await api.from("object")
            .select(Self.templateSelectQuery)
            .eq("id", value: templateId)
            .single()
            .execute()
        return try? decodeTemplate(from: response.data, toolId: toolId)
    }

    func createTemplate(_ template: ToolInspectionTemplate) async throws -> ToolInspectionTemplate {
        let orgId = try await resolveOrgIdForObject(template.toolId)
        struct TemplateInsert: Encodable {
            let id: String; let org_id: String; let type: String
            let name: String; let status: String
            let meta: TemplateMeta; let created_by: String; let created_at: String
        }
        struct TemplateMeta: Encodable {
            let fields: [InspectionFieldCodable]
            let default_reminder_days: Int
        }
        let insert = TemplateInsert(
            id: template.id.uuidString,
            org_id: orgId.uuidString,
            type: V2ObjectType.inspectionTemplate.rawValue,
            name: template.name,
            status: V2ObjectStatus.active.rawValue,
            meta: TemplateMeta(
                fields: template.fields.map { f in
                    InspectionFieldCodable(id: f.id.uuidString, type: f.type.rawValue, label: f.label, required: f.required, options: f.options)
                },
                default_reminder_days: template.defaultReminderDays
            ),
            created_by: template.createdBy.uuidString,
            created_at: Formatters.iso8601.string(from: template.createdAt)
        )
        let response = try await api.from("object")
            .insert(insert)
            .select(Self.templateSelectQuery)
            .single()
            .execute()

        struct RelInsert: Encodable {
            let org_id: String; let subject_id: String
            let predicate: String; let target_id: String
            let valid_from: String
        }
        _ = try await api.from("relationship").insert(RelInsert(
            org_id: orgId.uuidString,
            subject_id: template.id.uuidString,
            predicate: RelationshipRecord.templateFor,
            target_id: template.toolId.uuidString,
            valid_from: Formatters.iso8601.string(from: Date())
        )).execute()

        guard let created = try? decodeTemplate(from: response.data, toolId: template.toolId) else {
            throw ToolInspectionError.invalidData
        }
        return created
    }

    func updateTemplate(_ template: ToolInspectionTemplate) async throws -> ToolInspectionTemplate {
        struct TemplateUpdate: Encodable {
            let name: String
            let meta: TemplateMeta
        }
        struct TemplateMeta: Encodable {
            let fields: [InspectionFieldCodable]
            let default_reminder_days: Int
        }
        let payload = TemplateUpdate(
            name: template.name,
            meta: TemplateMeta(
                fields: template.fields.map { f in
                    InspectionFieldCodable(id: f.id.uuidString, type: f.type.rawValue, label: f.label, required: f.required, options: f.options)
                },
                default_reminder_days: template.defaultReminderDays
            )
        )
        let response = try await api.from("object")
            .update(payload)
            .eq("id", value: template.id.uuidString)
            .select(Self.templateSelectQuery)
            .single()
            .execute()
        guard let updated = try? decodeTemplate(from: response.data, toolId: template.toolId) else {
            throw ToolInspectionError.invalidData
        }
        return updated
    }

    func deleteTemplate(_ template: ToolInspectionTemplate) async throws {
        _ = try await api.from("object")
            .delete()
            .eq("id", value: template.id.uuidString)
            .execute()
    }

    func fetchOrCreateDefaultTemplate(forTool toolId: UUID, toolName: String) async throws -> ToolInspectionTemplate {
        if let existing = try await fetchTemplate(forTool: toolId) {
            return existing
        }
        guard let userId = await MainActor.run(body: { AuthManager.shared.currentUser?.id }) else {
            throw ToolInspectionError.invalidData
        }
        let defaultFields: [InspectionFieldDefinition] = [
            InspectionFieldDefinition(type: .dropdown, label: "Condition", required: true, options: ["Good", "Fair", "Poor", "Needs Repair"]),
            InspectionFieldDefinition(type: .text, label: "Notes", required: false)
        ]
        let template = ToolInspectionTemplate(
            toolId: toolId,
            createdBy: userId,
            name: "\(toolName) Inspection",
            fields: defaultFields,
            defaultReminderDays: 30
        )
        return try await createTemplate(template)
    }

    // MARK: - Inspections (V2: api.event type='inspection')

    func fetchLatestInspection(forTool toolId: UUID) async throws -> ToolInspection? {
        let response = try await api.from("event")
            .select("id, object_id, type, actor_id, payload, occurred_at")
            .eq("object_id", value: toolId.uuidString)
            .eq("type", value: EventRecord.inspection)
            .order("occurred_at", ascending: false)
            .limit(1)
            .execute()
        let decoded = try JSONDecoder().decode([InspectionEventResponse].self, from: response.data)
        return decoded.first?.toInspection()
    }

    func fetchInspections(forTool toolId: UUID, limit: Int = 50) async throws -> [ToolInspection] {
        let response = try await api.from("event")
            .select("id, object_id, type, actor_id, payload, occurred_at")
            .eq("object_id", value: toolId.uuidString)
            .eq("type", value: EventRecord.inspection)
            .order("occurred_at", ascending: false)
            .limit(limit)
            .execute()
        let decoded = try JSONDecoder().decode([InspectionEventResponse].self, from: response.data)
        return decoded.compactMap { $0.toInspection() }
    }

    func submitInspection(_ inspection: ToolInspection) async throws -> ToolInspection {
        let orgId = try await resolveOrgIdForObject(inspection.toolId)
        let insert = InspectionEventInsert(from: inspection, orgId: orgId)
        _ = try await api.from("event").insert(insert).execute()

        let toolId = inspection.toolId
        let inspectionId = inspection.id
        await MainActor.run {
            GamificationManager.shared.recordInspectionCompleted(
                toolId: toolId,
                inspectionId: inspectionId
            )
        }
        return inspection
    }

    // MARK: - Photo Upload

    func uploadInspectionPhoto(toolId: UUID, image: UIImage, index: Int = 0) async throws -> String {
        guard let imageData = image.jpegData(compressionQuality: 0.85) else {
            throw ToolInspectionError.invalidImage
        }
        let path = "tool_inspections/\(toolId.uuidString)/\(UUID().uuidString)_\(index).jpg"
        _ = try await supabase.storage
            .from("photos")
            .upload(path, data: imageData, options: FileOptions(
                cacheControl: StorageCacheControl.immutableOneYear,
                contentType: "image/jpeg",
                upsert: false
            ))
        let publicURL = try supabase.storage
            .from("photos")
            .getPublicURL(path: path)
        return publicURL.absoluteString
    }

    // MARK: - Helpers

    private func resolveOrgIdForObject(_ objectId: UUID) async throws -> UUID {
        struct OrgRow: Decodable { let org_id: String }
        let response = try await api.from("object")
            .select("org_id")
            .eq("id", value: objectId.uuidString)
            .single()
            .execute()
        let row = try JSONDecoder().decode(OrgRow.self, from: response.data)
        guard let id = UUID(uuidString: row.org_id) else { throw ToolInspectionError.invalidData }
        return id
    }

    private func decodeTemplate(from data: Data, toolId: UUID) throws -> ToolInspectionTemplate? {
        struct TemplateRow: Decodable {
            let id: String; let name: String
            let meta: TemplateMeta; let created_by: String?; let created_at: String
            struct TemplateMeta: Decodable {
                let fields: [InspectionFieldCodable]?
                let default_reminder_days: Int?
            }
        }
        let row = try JSONDecoder().decode(TemplateRow.self, from: data)
        guard let templateId = UUID(uuidString: row.id),
              let createdBy = row.created_by.flatMap(UUID.init(uuidString:)) else { return nil }
        return ToolInspectionTemplate(
            id: templateId,
            toolId: toolId,
            createdBy: createdBy,
            name: row.name,
            fields: (row.meta.fields ?? []).compactMap { $0.toDefinition() },
            defaultReminderDays: row.meta.default_reminder_days ?? 30,
            createdAt: Formatters.parseISO8601(row.created_at)
        )
    }
}

// MARK: - Inspection Event Response

private struct InspectionEventResponse: Codable {
    let id: String
    let object_id: String
    let actor_id: String?
    let payload: InspectionPayload
    let occurred_at: String

    struct InspectionPayload: Codable {
        let template_id: String?
        let state: [String: InspectionFieldValue]?
        let photo_urls: [String]?
        let next_inspection_due: String?
        let reminder_identifier: String?
    }

    func toInspection() -> ToolInspection? {
        guard let inspId = UUID(uuidString: id),
              let toolId = UUID(uuidString: object_id) else { return nil }
        return ToolInspection(
            id: inspId,
            toolId: toolId,
            templateId: payload.template_id.flatMap(UUID.init(uuidString:)) ?? UUID(),
            performedBy: actor_id.flatMap(UUID.init(uuidString:)) ?? UUID(),
            performedAt: Formatters.parseISO8601(occurred_at),
            state: payload.state ?? [:],
            photoUrls: payload.photo_urls ?? [],
            nextInspectionDue: payload.next_inspection_due.flatMap(Formatters.parseDateOnly),
            reminderIdentifier: payload.reminder_identifier,
            createdAt: Formatters.parseISO8601(occurred_at)
        )
    }
}

// MARK: - Inspection Event Insert

private struct InspectionEventInsert: Encodable {
    let id: String
    let object_id: String
    let org_id: String
    let type: String
    let actor_id: String
    let payload: InspectionPayloadInsert
    let occurred_at: String

    struct InspectionPayloadInsert: Encodable {
        let template_id: String?
        let state: [String: EncodableFieldValue]
        let photo_urls: [String]
        let next_inspection_due: String?
        let reminder_identifier: String?
    }

    init(from inspection: ToolInspection, orgId: UUID) {
        self.id = inspection.id.uuidString
        self.object_id = inspection.toolId.uuidString
        self.org_id = orgId.uuidString
        self.type = EventRecord.inspection
        self.actor_id = inspection.performedBy.uuidString
        self.payload = InspectionPayloadInsert(
            template_id: inspection.templateId.uuidString,
            state: inspection.state.mapValues { EncodableFieldValue.from($0) },
            photo_urls: inspection.photoUrls,
            next_inspection_due: inspection.nextInspectionDue.map { Formatters.dateOnly.string(from: $0) },
            reminder_identifier: inspection.reminderIdentifier
        )
        self.occurred_at = Formatters.iso8601.string(from: inspection.performedAt)
    }
}

private enum EncodableFieldValue: Encodable {
    case string(String)
    case number(Double)
    case array([String])
    static func from(_ v: InspectionFieldValue) -> EncodableFieldValue {
        switch v {
        case .text(let s): return .string(s)
        case .number(let d): return .number(d)
        case .photos(let a): return .array(a)
        }
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .number(let d): try c.encode(d)
        case .array(let a): try c.encode(a)
        }
    }
}

// MARK: - Errors

enum ToolInspectionError: LocalizedError {
    case invalidData
    case invalidImage

    var errorDescription: String? {
        switch self {
        case .invalidData: return "Invalid inspection data"
        case .invalidImage: return "Could not process image"
        }
    }
}
