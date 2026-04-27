import Foundation
import UIKit
import Supabase

final class SupplyService {
    static let shared = SupplyService()

    private let supabase = SupabaseService.shared.supabaseClient
    private let store = Store.shared

    private init() {}
    static let pageSize = 50

    // MARK: - Fetch

    func fetchPage(limit: Int = pageSize, offset: Int = 0) async throws -> [Obj] {
        try await store.objects(type: .supply, limit: limit, offset: offset)
    }

    func fetchAll() async throws -> [Obj] { try await fetchPage(limit: 1000) }

    func fetch(for projectId: UUID) async throws -> [Obj] {
        try await store.objectsVia(predicate: .belongsToProject, targetId: projectId, type: .supply)
    }

    func fetch(byId supplyId: UUID) async throws -> Obj? {
        guard let obj = try await store.object(id: supplyId), obj.isSupply else { return nil }
        return obj
    }

    func fetch(byQRCode qrCode: String) async throws -> Obj? {
        try await store.object(qrCode: qrCode, type: .supply)
    }

    func fetch(byBoxQRCode scanned: String) async throws -> (Obj, Int)? {
        let supplies = try await fetchAll()
        for supply in supplies {
            guard let uc = supply.unitCount, uc > 0 else { continue }
            for i in 0..<uc { if supply.qrCode(forBoxIndex: i) == scanned { return (supply, i) } }
        }
        return nil
    }

    // MARK: - Mutate

    func add(_ obj: Obj) async throws -> Obj {
        var draft = obj
        if draft.createdBy == nil { draft = Obj(id: draft.id, orgId: draft.orgId, type: draft.type, name: draft.name, status: draft.status, meta: draft.meta, createdBy: await currentUserId(), createdAt: draft.createdAt) }
        if draft.maxQuantity == nil, draft.quantity > 0 { draft.maxQuantity = draft.quantity }
        try await store.insert(draft)
        guard let inserted = try await store.object(id: draft.id) else { throw SupplyServiceError.invalidData }
        try await logSupplyEvent(supplyId: inserted.id, orgId: inserted.orgId, userId: inserted.createdBy ?? UUID(), action: .created, notes: "Added to inventory")
        return inserted
    }

    func update(_ obj: Obj) async throws -> Obj {
        try await store.update(obj)
        guard let updated = try await store.object(id: obj.id) else { throw SupplyServiceError.invalidData }
        return updated
    }

    func delete(_ obj: Obj) async throws { try await store.delete(objectId: obj.id) }

    // MARK: - Consume / Restock

    func consume(_ obj: Obj, amount: Int, fromContainerIndex: Int? = nil, notes: String? = nil) async throws -> Obj {
        guard amount > 0 else { throw SupplyServiceError.invalidAmount }
        var updated = obj
        if let uq = obj.unitQuantities, let idx = fromContainerIndex, idx >= 0, idx < uq.count {
            var newUq = uq; newUq[idx] = max(0, newUq[idx] - amount)
            updated.unitQuantities = newUq; updated.quantity = newUq.reduce(0, +)
        } else if let uq = obj.unitQuantities, obj.unitCapacity != nil {
            var newUq = uq; var remaining = amount
            for i in 0..<newUq.count where remaining > 0 { let take = min(remaining, newUq[i]); newUq[i] -= take; remaining -= take }
            updated.unitQuantities = newUq; updated.quantity = newUq.reduce(0, +)
        } else { updated.quantity = max(0, obj.quantity - amount) }
        let result = try await self.update(updated)
        let project = await currentProject()
        try await logSupplyEvent(supplyId: obj.id, orgId: obj.orgId, userId: await currentUserId(), action: .consume, quantityDelta: -amount, notes: notes, projectId: project?.id)
        return result
    }

    func restock(_ obj: Obj, amount: Int, toContainerIndex: Int? = nil, notes: String? = nil) async throws -> Obj {
        guard amount > 0 else { throw SupplyServiceError.invalidAmount }
        var updated = obj
        if var uq = obj.unitQuantities, let cap = obj.unitCapacity, let idx = toContainerIndex, idx >= 0, idx < uq.count {
            uq[idx] = min(cap, uq[idx] + amount); updated.unitQuantities = uq; updated.quantity = uq.reduce(0, +)
        } else if var uq = obj.unitQuantities, let cap = obj.unitCapacity {
            var remaining = amount
            for i in 0..<uq.count where remaining > 0 { let space = cap - uq[i]; let add = min(remaining, max(0, space)); uq[i] += add; remaining -= add }
            if remaining > 0 { uq[uq.count - 1] += remaining }
            updated.unitQuantities = uq; updated.quantity = uq.reduce(0, +)
        } else { updated.quantity = obj.quantity + amount }
        if updated.quantity > (obj.maxQuantity ?? 0) { updated.maxQuantity = updated.quantity }
        let result = try await self.update(updated)
        let project = await currentProject()
        try await logSupplyEvent(supplyId: obj.id, orgId: obj.orgId, userId: await currentUserId(), action: .restock, quantityDelta: amount, notes: notes, projectId: project?.id)
        return result
    }

    func addBox(_ obj: Obj, capacity: Int) async throws -> Obj {
        guard capacity > 0 else { throw SupplyServiceError.invalidAmount }
        var updated = obj
        let cap = obj.unitCapacity ?? capacity
        var uq = obj.unitQuantities ?? []; let uc = (obj.unitCount ?? 0) + 1
        uq.append(capacity)
        updated.unitCount = uc; updated.unitCapacity = cap; updated.unitQuantities = uq
        updated.quantity = uq.reduce(0, +); updated.maxQuantity = uc * cap
        let result = try await self.update(updated)
        let project = await currentProject()
        try await logSupplyEvent(supplyId: obj.id, orgId: obj.orgId, userId: await currentUserId(), action: .restock, quantityDelta: capacity, notes: "Added new box", projectId: project?.id)
        return result
    }

    // MARK: - Logs

    func fetchLogs(forSupply supplyId: UUID) async throws -> [Evt] {
        try await store.events(objectId: supplyId, limit: 100)
    }

    func log(_ entry: Evt) async throws { try await store.insert(entry) }

    // MARK: - Image

    func uploadSupplyImage(_ image: UIImage, for supplyId: UUID) async throws -> String {
        guard let imageData = image.jpegData(compressionQuality: 0.8) else { throw SupplyServiceError.invalidData }
        let path = "supplies/\(supplyId.uuidString)/avatar.jpg"
        let bucket = supabase.storage.from("photos")
        _ = try? await bucket.remove(paths: [path])
        _ = try await bucket.upload(path, data: imageData, options: FileOptions(
            cacheControl: StorageCacheControl.revalidatedHourly,
            contentType: "image/jpeg",
            upsert: false
        ))
        let urlString = try bucket.getPublicURL(path: path).absoluteString
        if var supply = try await fetch(byId: supplyId) { supply.imageUrl = urlString; _ = try await update(supply) }
        return urlString
    }

    func loadSupplyImage(from urlString: String) async -> UIImage? {
        await ImageLoader.loadImage(from: urlString, supabase: supabase)
    }

    func deleteSupplyImage(for supplyId: UUID) async throws {
        _ = try await supabase.storage.from("photos").remove(paths: ["supplies/\(supplyId.uuidString)/avatar.jpg"])
        if var supply = try await fetch(byId: supplyId) { supply.imageUrl = nil; _ = try await update(supply) }
    }

    // MARK: - Helpers

    private func currentUserId() async -> UUID { await MainActor.run { AuthManager.shared.currentUser?.id ?? UUID() } }
    private func currentProject() async -> Obj? { nil }

    private func logSupplyEvent(supplyId: UUID, orgId: UUID, userId: UUID, action: SupplyAction, quantityDelta: Int? = nil, notes: String? = nil, projectId: UUID? = nil) async throws {
        try await store.insert(EventRecord(
            objectId: supplyId, orgId: orgId, type: action.eventType, actorId: userId,
            payload: .compact(["quantity_delta": .from(quantityDelta), "notes": .from(notes), "project_id": .from(projectId), "action_raw": .string(action.rawValue)])
        ))
    }
}

enum SupplyServiceError: LocalizedError {
    case invalidData, invalidAmount
    var errorDescription: String? {
        switch self { case .invalidData: return "Invalid supply data"; case .invalidAmount: return "Amount must be positive" }
    }
}
