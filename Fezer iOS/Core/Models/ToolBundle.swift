import Foundation

#if canImport(UIKit)
import UIKit
#endif

// MARK: - Tool Bundle Model

struct ToolBundle: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var qrCode: String?
    var icon: String?
    let createdBy: UUID
    var companyId: UUID?
    let createdAt: Date
    var updatedAt: Date

    var toolCount: Int = 0

    init(
        id: UUID = UUID(),
        name: String,
        qrCode: String? = nil,
        icon: String? = nil,
        createdBy: UUID,
        companyId: UUID? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        toolCount: Int = 0
    ) {
        self.id = id
        self.name = name
        self.qrCode = qrCode
        self.icon = icon
        self.createdBy = createdBy
        self.companyId = companyId
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.toolCount = toolCount
    }
}

// MARK: - Icon Resolution

extension ToolBundle {
    var iconSystemName: String {
        if let icon, !icon.isEmpty {
            #if canImport(UIKit)
            if UIImage(systemName: icon) != nil { return icon }
            #else
            return icon
            #endif
        }
        return Self.resolveIcon(from: name)
    }

    static func resolveIcon(from name: String) -> String {
        let hay = name.lowercased()
        if hay.contains("pouch") || hay.contains("bag") || hay.contains("belt") {
            return "bag.fill"
        } else if hay.contains("sea can") || hay.contains("seacan") || hay.contains("container") || hay.contains("shipping") {
            return "shippingbox.fill"
        } else if hay.contains("truck") || hay.contains("vehicle") || hay.contains("van") {
            return "truck.box.fill"
        } else if hay.contains("box") || hay.contains("crate") {
            return "archivebox.fill"
        } else if hay.contains("toolbox") || hay.contains("tool box") || hay.contains("kit") {
            return "wrench.and.screwdriver"
        } else if hay.contains("cabinet") || hay.contains("locker") || hay.contains("shelf") {
            return "cabinet.fill"
        } else if hay.contains("trailer") {
            return "truck.box.fill"
        }
        return "tray.2.fill"
    }
}

// MARK: - QR Code

extension ToolBundle {
    var resolvedQRCode: String {
        qrCode ?? "BUNDLE-\(id.uuidString.prefix(8).uppercased())"
    }
}

// MARK: - Supabase Response

struct ToolBundleResponse: Codable {
    let id: String
    let created_by: String
    let company_id: String?
    let name: String
    let qr_code: String?
    let icon: String?
    let created_at: String
    let updated_at: String

    func toToolBundle() -> ToolBundle? {
        guard let bundleId = UUID(uuidString: id),
              let userId = UUID(uuidString: created_by) else { return nil }
        return ToolBundle(
            id: bundleId,
            name: name,
            qrCode: qr_code,
            icon: icon,
            createdBy: userId,
            companyId: company_id.flatMap(UUID.init(uuidString:)),
            createdAt: Formatters.parseISO8601(created_at),
            updatedAt: Formatters.parseISO8601(updated_at),
            toolCount: 0
        )
    }
}

// MARK: - Supabase Insert

struct ToolBundleInsert: Codable {
    let id: String
    let created_by: String
    let company_id: String?
    let name: String
    let qr_code: String
    let icon: String?
    let created_at: String
    let updated_at: String

    init(from bundle: ToolBundle) {
        self.id = bundle.id.uuidString
        self.created_by = bundle.createdBy.uuidString
        self.company_id = bundle.companyId?.uuidString
        self.name = bundle.name
        self.qr_code = bundle.resolvedQRCode
        self.icon = bundle.icon
        self.created_at = Formatters.iso8601.string(from: bundle.createdAt)
        self.updated_at = Formatters.iso8601.string(from: bundle.updatedAt)
    }
}

// MARK: - Supabase Update

struct ToolBundleUpdate: Encodable {
    let name: String?
    let icon: String?
    let company_id: String?

    init(name: String? = nil, icon: String? = nil, companyId: UUID? = nil) {
        self.name = name
        self.icon = icon
        self.company_id = companyId?.uuidString
    }
}
