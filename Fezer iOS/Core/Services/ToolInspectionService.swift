import Foundation
import Supabase
import UIKit

// MARK: - Tool Inspection Service

class ToolInspectionService: ObservableObject {
    static let shared = ToolInspectionService()

    private let supabase = SupabaseService.shared.supabaseClient
    private var api: PostgrestClient { supabase.schema("api") }

    private init() {}

    // MARK: - Template

    func fetchTemplate(forTool toolId: UUID) async throws -> ToolInspectionTemplate? {
        let response = try await api.from("tool_inspection_templates")
            .select()
            .eq("tool_id", value: toolId.uuidString)
            .limit(1)
            .execute()
        let decoded = try? JSONDecoder().decode([ToolInspectionTemplateResponse].self, from: response.data)
        return decoded?.first?.toTemplate()
    }

    func createTemplate(_ template: ToolInspectionTemplate) async throws -> ToolInspectionTemplate {
        let insert = ToolInspectionTemplateInsert(from: template)
        let response = try await api.from("tool_inspection_templates")
            .insert(insert)
            .select()
            .single()
            .execute()
        guard let decoded = try? JSONDecoder().decode(ToolInspectionTemplateResponse.self, from: response.data),
              let created = decoded.toTemplate() else {
            throw ToolInspectionError.invalidData
        }
        return created
    }

    func updateTemplate(_ template: ToolInspectionTemplate) async throws -> ToolInspectionTemplate {
        let payload = TemplateUpdatePayload(
            name: template.name,
            fields: template.fields.map { f in
                FieldPayload(id: f.id.uuidString, type: f.type.rawValue, label: f.label, required: f.required, options: f.options)
            },
            default_reminder_days: template.defaultReminderDays,
            updated_at: Formatters.iso8601.string(from: Date())
        )
        let response = try await api.from("tool_inspection_templates")
            .update(payload)
            .eq("id", value: template.id.uuidString)
            .select()
            .single()
            .execute()
        guard let decoded = try? JSONDecoder().decode(ToolInspectionTemplateResponse.self, from: response.data),
              let updated = decoded.toTemplate() else {
            throw ToolInspectionError.invalidData
        }
        return updated
    }

    func deleteTemplate(_ template: ToolInspectionTemplate) async throws {
        _ = try await api.from("tool_inspection_templates")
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

    func fetchLatestInspection(forTool toolId: UUID) async throws -> ToolInspection? {
        let response = try await api.from("tool_inspections")
            .select()
            .eq("tool_id", value: toolId.uuidString)
            .order("performed_at", ascending: false)
            .limit(1)
            .execute()
        let decoded = try JSONDecoder().decode([ToolInspectionResponse].self, from: response.data)
        return decoded.first?.toInspection()
    }

    // MARK: - Inspections

    func fetchInspections(forTool toolId: UUID, limit: Int = 50) async throws -> [ToolInspection] {
        let response = try await api.from("tool_inspections")
            .select()
            .eq("tool_id", value: toolId.uuidString)
            .order("performed_at", ascending: false)
            .limit(limit)
            .execute()
        let decoded = try JSONDecoder().decode([ToolInspectionResponse].self, from: response.data)
        return decoded.compactMap { $0.toInspection() }
    }

    func submitInspection(_ inspection: ToolInspection) async throws -> ToolInspection {
        let insert = ToolInspectionInsert(from: inspection)
        let response = try await api.from("tool_inspections")
            .insert(insert)
            .select()
            .single()
            .execute()
        guard let decoded = try? JSONDecoder().decode(ToolInspectionResponse.self, from: response.data),
              let created = decoded.toInspection() else {
            throw ToolInspectionError.invalidData
        }
        return created
    }

    // MARK: - Photo Upload

    func uploadInspectionPhoto(toolId: UUID, image: UIImage, index: Int = 0) async throws -> String {
        guard let imageData = image.jpegData(compressionQuality: 0.85) else {
            throw ToolInspectionError.invalidImage
        }
        let path = "tool_inspections/\(toolId.uuidString)/\(UUID().uuidString)_\(index).jpg"
        _ = try await supabase.storage
            .from("photos")
            .upload(path, data: imageData, options: FileOptions(contentType: "image/jpeg", upsert: false))
        let publicURL = try supabase.storage
            .from("photos")
            .getPublicURL(path: path)
        return publicURL.absoluteString
    }
}

// MARK: - Payloads

private struct TemplateUpdatePayload: Encodable {
    let name: String
    let fields: [FieldPayload]
    let default_reminder_days: Int
    let updated_at: String
}

private struct FieldPayload: Encodable {
    let id: String
    let type: String
    let label: String
    let required: Bool
    let options: [String]?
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
