import Foundation
import UIKit
import Supabase

// MARK: - Supply Service

class SupplyService: ObservableObject {
    static let shared = SupplyService()

    private let supabase = SupabaseService.shared.supabaseClient

    private static let selectQuery = """
        id, name, qr_code, status, assigned_to, category, purchase_price, serial_number, project_id, created_at, quantity, unit, max_quantity, unit_count, unit_capacity, unit_quantities, unit_qr_codes, container_unit, company_id, created_by, image_url,
        projects:project_id (name, location)
    """

    private static let logSelectQuery = """
        id, supply_id, user_id, action, quantity_delta, notes, timestamp, project_id,
        projects:project_id (name)
    """

    private init() {}

    /// Page size for paginated fetches.
    static let pageSize = 50

    // MARK: - Fetch

    /// Fetches a page of supplies. Use for inventory list with load-more.
    func fetchPage(limit: Int = pageSize, offset: Int = 0) async throws -> [Supply] {
        let to = offset + limit - 1
        let response = try await supabase.schema("api").from("supplies")
            .select(Self.selectQuery)
            .order("created_at", ascending: false)
            .range(from: offset, to: to)
            .execute()
        return try JSONDecoder().decode([SupplyResponse].self, from: response.data)
            .compactMap { $0.toSupply() }
    }

    /// Fetches up to 1000 supplies. Prefer fetchPage for main inventory.
    func fetchAll() async throws -> [Supply] {
        let response = try await supabase.schema("api").from("supplies")
            .select(Self.selectQuery)
            .order("created_at", ascending: false)
            .range(from: 0, to: 999)
            .execute()
        return try JSONDecoder().decode([SupplyResponse].self, from: response.data)
            .compactMap { $0.toSupply() }
    }

    func fetch(for projectId: UUID) async throws -> [Supply] {
        let response = try await supabase.schema("api").from("supplies")
            .select(Self.selectQuery)
            .eq("project_id", value: projectId.uuidString)
            .order("name", ascending: true)
            .execute()
        return try JSONDecoder().decode([SupplyResponse].self, from: response.data)
            .compactMap { $0.toSupply() }
    }

    func fetch(byId supplyId: UUID) async throws -> Supply? {
        let response = try await supabase.schema("api").from("supplies")
            .select(Self.selectQuery)
            .eq("id", value: supplyId.uuidString)
            .single()
            .execute()
        return try? JSONDecoder().decode(SupplyResponse.self, from: response.data).toSupply()
    }

    func fetch(byQRCode qrCode: String) async throws -> Supply? {
        let response = try await supabase.schema("api").from("supplies")
            .select(Self.selectQuery)
            .eq("qr_code", value: qrCode)
            .single()
            .execute()
        return try? JSONDecoder().decode(SupplyResponse.self, from: response.data).toSupply()
    }

    /// Fetches supply by per-box QR. Matches unitQrCodes or generated SPLY-{id}-N. Returns supply + box index.
    func fetch(byBoxQRCode scanned: String) async throws -> (Supply, Int)? {
        let supplies = try await fetchAll()
        for supply in supplies {
            guard let uc = supply.unitCount, uc > 0 else { continue }
            for i in 0..<uc {
                if supply.qrCode(forBoxIndex: i) == scanned {
                    return (supply, i)
                }
            }
        }
        return nil
    }

    // MARK: - Mutate

    func add(_ supply: Supply) async throws -> Supply {
        var supplyWithCreator = supply
        if supplyWithCreator.createdBy == nil {
            supplyWithCreator.createdBy = await currentUserId()
        }
        // Auto-set max capacity to initial quantity so progress bar reflects "full" on first add
        if supplyWithCreator.maxQuantity == nil, supplyWithCreator.quantity > 0 {
            supplyWithCreator.maxQuantity = supplyWithCreator.quantity
        }
        let response = try await supabase.schema("api").from("supplies")
            .insert(SupplyInsert(from: supplyWithCreator))
            .select()
            .single()
            .execute()
        guard let newSupply = try JSONDecoder().decode(SupplyResponse.self, from: response.data).toSupply() else {
            throw SupplyServiceError.invalidData
        }
        let userId = await currentUserId()
        try await log(SupplyLog(supplyId: newSupply.id, userId: userId, action: .created, notes: "Added to inventory"))
        return newSupply
    }

    func update(_ supply: Supply) async throws -> Supply {
        let update = SupplyUpdate(
            name: supply.name,
            qrCode: supply.qrCode,
            status: supply.status,
            assignedTo: supply.assignedTo,
            category: supply.category,
            purchasePrice: supply.purchasePrice,
            serialNumber: supply.serialNumber,
            projectId: supply.projectId,
            quantity: supply.quantity,
            unit: supply.unit,
            maxQuantity: supply.maxQuantity,
            unitCount: supply.unitCount,
            unitCapacity: supply.unitCapacity,
            unitQuantities: supply.unitQuantities,
            unitQrCodes: supply.unitQrCodes,
            containerUnit: supply.containerUnit,
            encodeProjectIdAsNull: supply.projectId == nil
        )
        let response = try await supabase.schema("api").from("supplies")
            .update(update)
            .eq("id", value: supply.id.uuidString)
            .select()
            .single()
            .execute()
        guard let updated = try JSONDecoder().decode(SupplyResponse.self, from: response.data).toSupply() else {
            throw SupplyServiceError.invalidData
        }
        return updated
    }

    func delete(_ supply: Supply) async throws {
        try await supabase.schema("api").from("supplies")
            .delete()
            .eq("id", value: supply.id.uuidString)
            .execute()
    }

    // MARK: - Consume / Restock

    func consume(_ supply: Supply, amount: Int, fromContainerIndex: Int? = nil, notes: String? = nil) async throws -> Supply {
        guard amount > 0 else { throw SupplyServiceError.invalidAmount }
        var updated = supply
        if let uq = supply.unitQuantities, let idx = fromContainerIndex, idx >= 0, idx < uq.count {
            var newUq = uq
            newUq[idx] = max(0, newUq[idx] - amount)
            updated.unitQuantities = newUq
            updated.quantity = newUq.reduce(0, +)
        } else if let uq = supply.unitQuantities, let cap = supply.unitCapacity {
            var newUq = uq
            var remaining = amount
            for i in 0..<newUq.count where remaining > 0 {
                let take = min(remaining, newUq[i])
                newUq[i] -= take
                remaining -= take
            }
            updated.unitQuantities = newUq
            updated.quantity = newUq.reduce(0, +)
        } else {
            updated.quantity = max(0, supply.quantity - amount)
        }
        let result = try await update(updated)
        let userId = await currentUserId()
        let project = await currentProject()
        try await log(SupplyLog(
            supplyId: supply.id,
            userId: userId,
            action: .consume,
            quantityDelta: -amount,
            notes: notes,
            projectId: project?.id,
            projectName: project?.name
        ))
        return result
    }

    func restock(_ supply: Supply, amount: Int, toContainerIndex: Int? = nil, notes: String? = nil) async throws -> Supply {
        guard amount > 0 else { throw SupplyServiceError.invalidAmount }
        var updated = supply
        if var uq = supply.unitQuantities, let cap = supply.unitCapacity, let idx = toContainerIndex, idx >= 0, idx < uq.count {
            uq[idx] = min(cap, uq[idx] + amount)
            updated.unitQuantities = uq
            updated.quantity = uq.reduce(0, +)
        } else if var uq = supply.unitQuantities, let cap = supply.unitCapacity {
            var remaining = amount
            for i in 0..<uq.count where remaining > 0 {
                let space = cap - uq[i]
                let add = min(remaining, max(0, space))
                uq[i] += add
                remaining -= add
            }
            if remaining > 0 {
                uq[uq.count - 1] += remaining
            }
            updated.unitQuantities = uq
            updated.quantity = uq.reduce(0, +)
        } else {
            updated.quantity = supply.quantity + amount
        }
        let currentMax = supply.maxQuantity ?? 0
        if updated.quantity > currentMax {
            updated.maxQuantity = updated.quantity
        }
        let result = try await update(updated)
        let userId = await currentUserId()
        let project = await currentProject()
        try await log(SupplyLog(
            supplyId: supply.id,
            userId: userId,
            action: .restock,
            quantityDelta: amount,
            notes: notes,
            projectId: project?.id,
            projectName: project?.name
        ))
        return result
    }

    /// Adds a new box with given capacity. Used when restocking with "Add box".
    func addBox(_ supply: Supply, capacity: Int) async throws -> Supply {
        guard capacity > 0 else { throw SupplyServiceError.invalidAmount }
        var updated = supply
        let cap = supply.unitCapacity ?? capacity
        var uq = supply.unitQuantities ?? []
        let uc = (supply.unitCount ?? 0) + 1
        uq.append(capacity)
        updated.unitCount = uc
        updated.unitCapacity = cap
        updated.unitQuantities = uq
        updated.quantity = uq.reduce(0, +)
        updated.maxQuantity = uc * cap
        let result = try await update(updated)
        let userId = await currentUserId()
        let project = await currentProject()
        try await log(SupplyLog(
            supplyId: supply.id,
            userId: userId,
            action: .restock,
            quantityDelta: capacity,
            notes: "Added new box",
            projectId: project?.id,
            projectName: project?.name
        ))
        return result
    }

    // MARK: - Logs

    func fetchLogs(forSupply supplyId: UUID) async throws -> [SupplyLog] {
        let response = try await supabase.schema("api").from("supply_logs")
            .select(Self.logSelectQuery)
            .eq("supply_id", value: supplyId.uuidString)
            .order("timestamp", ascending: false)
            .limit(100)
            .execute()
        return try JSONDecoder().decode([SupplyLogResponse].self, from: response.data)
            .compactMap { $0.toSupplyLog() }
    }

    func log(_ entry: SupplyLog) async throws {
        _ = try await supabase.schema("api").from("supply_logs").insert(SupplyLogInsert(from: entry)).execute()
    }

    // MARK: - Supply Image

    func uploadSupplyImage(_ image: UIImage, for supplyId: UUID) async throws -> String {
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            throw SupplyServiceError.invalidData
        }
        let path = "supplies/\(supplyId.uuidString)/avatar.jpg"
        let bucket = supabase.storage.from("photos")

        _ = try? await bucket.remove(paths: [path])
        _ = try await bucket.upload(path, data: imageData, options: FileOptions(contentType: "image/jpeg", upsert: false))

        let publicURL = try bucket.getPublicURL(path: path)
        let urlString = publicURL.absoluteString
        let update = SupplyUpdate(imageUrl: urlString)
        _ = try await supabase.schema("api").from("supplies")
            .update(update)
            .eq("id", value: supplyId.uuidString)
            .execute()
        return urlString
    }

    func loadSupplyImage(from urlString: String) async -> UIImage? {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed) else { return nil }

        if let (bucket, path) = Self.parseSupabaseStoragePath(from: url) {
            do {
                let data = try await supabase.storage
                    .from(bucket)
                    .download(path: path)
                if let image = UIImage(data: data) { return image }
            } catch {
                // Fall back to direct URL
            }
        }

        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) { return nil }
            return UIImage(data: data)
        } catch {
            return nil
        }
    }

    func deleteSupplyImage(for supplyId: UUID) async throws {
        let path = "supplies/\(supplyId.uuidString)/avatar.jpg"
        _ = try await supabase.storage
            .from("photos")
            .remove(paths: [path])
        let update = SupplyUpdate(encodeImageUrlAsNull: true)
        _ = try await supabase.schema("api").from("supplies")
            .update(update)
            .eq("id", value: supplyId.uuidString)
            .execute()
    }

    private static func parseSupabaseStoragePath(from url: URL) -> (bucket: String, path: String)? {
        let parts = url.pathComponents.filter { $0 != "/" }
        guard let objectIdx = parts.firstIndex(of: "object") else { return nil }
        var idx = objectIdx + 1
        if idx < parts.count, parts[idx] == "public" || parts[idx] == "authenticated" {
            idx += 1
        }
        guard idx < parts.count else { return nil }
        let bucket = parts[idx]
        let pathParts = parts.suffix(from: idx + 1)
        guard !pathParts.isEmpty else { return nil }
        return (bucket, pathParts.joined(separator: "/"))
    }

    // MARK: - Helpers

    private func currentUserId() async -> UUID {
        await MainActor.run { AuthManager.shared.currentUser?.id ?? UUID() }
    }

    private func currentProject() async -> Project? {
        await MainActor.run { ClockInOutManager.shared.currentProject }
    }
}

enum SupplyServiceError: LocalizedError {
    case invalidData
    case invalidAmount

    var errorDescription: String? {
        switch self {
        case .invalidData: return "Invalid supply data"
        case .invalidAmount: return "Amount must be positive"
        }
    }
}
