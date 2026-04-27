import Foundation
#if canImport(UIKit)
import UIKit
#endif

// ============================================================================
// DISPLAY — Convenience computed props, formatting, event display, icons.
// ============================================================================

// MARK: - Object display

extension ObjectRecord {
    var isAvailable: Bool { itemStatus == .available }
    var isCheckedOut: Bool { itemStatus == .checkedOut }

    var displayProjectInfo: String {
        projectName?.trimmedIfNotEmpty ?? projectLocation?.trimmedIfNotEmpty ?? "No project"
    }

    var formattedPrice: String {
        guard let price = purchasePrice else { return "N/A" }
        return Formatters.currency.string(from: NSNumber(value: price)) ?? String(format: "$%.2f", price)
    }

    var quantityDisplay: String {
        "\(quantity)\(unit.map { " \($0)" } ?? "")"
    }

    var resolvedQRCode: String {
        if let qr = qrCode, !qr.isEmpty { return qr }
        let prefix: String
        switch type {
        case Self.typeTool: prefix = "TOOL"
        case Self.typeSupply: prefix = "SPLY"
        case Self.typeBundle: prefix = "BUNDLE"
        default: prefix = "OBJ"
        }
        return "\(prefix)-\(id.shortUUID)"
    }

    var iconSystemName: String {
        switch type {
        case Self.typeTool: return resolveToolIcon()
        case Self.typeSupply: return resolveSupplyIcon()
        case Self.typeBundle: return resolveBundleIcon()
        case Self.typeTask: return resolveTaskIcon()
        case Self.typeSite: return resolveSiteIcon()
        case Self.typeProject: return "building.2.fill"
        case Self.typeDrawing: return "doc.richtext"
        case Self.typeAttachment: return "paperclip"
        case Self.typeChecklistItem: return isCompleted ? "checkmark.circle.fill" : "circle"
        case Self.typeTaskCategory: return icon ?? "list.bullet"
        case Self.typeTeam: return "person.3.fill"
        case Self.typePosition: return "person.badge.shield.checkmark"
        default: return "square.grid.2x2"
        }
    }

    // -- Supply computed --

    var effectiveTotalCapacity: Int? {
        if let uc = unitCount, let cap = unitCapacity, uc > 0, cap > 0 { return uc * cap }
        return maxQuantity
    }
    var progressFraction: Double? {
        guard let cap = effectiveTotalCapacity, cap > 0 else { return nil }
        return min(1, Swift.max(0, Double(quantity) / Double(cap)))
    }
    var showsProgressBar: Bool { effectiveTotalCapacity != nil && (effectiveTotalCapacity ?? 0) > 0 }
    var hasCompartments: Bool {
        guard let uc = unitCount, let cap = unitCapacity, uc > 0, cap > 0 else { return false }
        return true
    }

    var resolvedUnitQuantities: [Int]? {
        guard let uc = unitCount, let cap = unitCapacity, uc > 0, cap > 0 else { return nil }
        if let uq = unitQuantities, uq.count == uc { return uq }
        var remaining = quantity
        var result: [Int] = []
        for _ in 0..<uc {
            let inThis = min(remaining, cap)
            remaining -= inThis
            result.append(inThis)
        }
        return result
    }

    func qrCode(forBoxIndex index: Int) -> String {
        guard let codes = unitQrCodes, index < codes.count, !codes[index].isEmpty else {
            return "SPLY-\(id.uuidString.prefix(8))-\(index + 1)"
        }
        return codes[index]
    }

    var compartmentProgress: SupplyCompartmentProgress? {
        guard let uq = resolvedUnitQuantities, let cap = unitCapacity, cap > 0 else { return nil }
        var fullRemaining = 0
        var partialSum: Double = 0
        for q in uq {
            if q >= cap { fullRemaining += 1 }
            else if q > 0 { partialSum += Double(q) / Double(cap) }
        }
        return SupplyCompartmentProgress(
            fullContainersRemaining: fullRemaining,
            partialEquivalent: min(0.99, partialSum),
            totalContainers: uq.count,
            perContainerCapacity: cap,
            unitLabel: containerUnit ?? "boxes"
        )
    }
}

// MARK: - Event display

extension EventRecord {
    var toolAction: ToolAction {
        if let raw = payload.string("action_raw"), let parsed = ToolAction(rawValue: raw) { return parsed }
        return ToolAction.fromEventType(type)
    }
    var supplyAction: SupplyAction {
        payload.string("action_raw").flatMap { SupplyAction(rawValue: $0) } ?? SupplyAction.fromEventType(type)
    }

    var toolId: UUID { objectId }
    var supplyId: UUID { objectId }
    var userId: UUID { actorId ?? UUID() }
    var notes: String? { payload.string("notes") }
    var eventLocation: String? { payload.string("location_label") ?? payload.string("location") }
    var eventProjectId: UUID? { payload.uuid("project_id") }
    var quantityDelta: Int? { payload.int("quantity_delta") }
    var timestamp: Date { occurredAt }

    var formattedTimestamp: String { Formatters.dateTimeShort.string(from: occurredAt) }
    var actionDescription: String { type.hasPrefix("supply_") ? supplyAction.displayName : toolAction.displayName }
    var locationDisplay: String { eventLocation ?? "Unknown Location" }
}

// MARK: - Icon resolution (private)

private extension ObjectRecord {
    func resolveToolIcon() -> String {
        let fallback = "wrench.and.screwdriver"
        let haystack = "\(name) \(categoryName ?? "") \(tagNames.joined(separator: " "))".lowercased()
        let candidates: [String]
        if haystack.contains("hammer") || haystack.contains("mallet") { candidates = ["hammer.fill", "hammer"] }
        else if haystack.contains("saw") || haystack.contains("blade") { candidates = ["sawblade.fill", "sawblade"] }
        else if haystack.contains("drill") { candidates = ["drill.fill", "drill", "screwdriver"] }
        else if haystack.contains("screwdriver") { candidates = ["screwdriver", fallback] }
        else if haystack.contains("wrench") || haystack.contains("spanner") { candidates = ["wrench.adjustable.fill", "wrench.adjustable", "wrench"] }
        else if haystack.contains("pliers") { candidates = ["pliers", "wrench"] }
        else if haystack.contains("tape") || haystack.contains("measure") { candidates = ["tape.measure", "ruler"] }
        else if haystack.contains("level") { candidates = ["level", "ruler"] }
        else if haystack.contains("paint") || haystack.contains("brush") { candidates = ["paintbrush.fill", "paintbrush"] }
        else if haystack.contains("safety") || haystack.contains("ppe") { candidates = ["shield.fill", "shield"] }
        else if haystack.contains("light") || haystack.contains("flash") { candidates = ["flashlight.on.fill", "lightbulb.fill"] }
        else if haystack.contains("ladder") { candidates = ["ladder", "rectangle.split.3x1"] }
        else { candidates = [fallback] }
        #if canImport(UIKit)
        return candidates.first { UIImage(systemName: $0) != nil } ?? fallback
        #else
        return candidates.first ?? fallback
        #endif
    }

    func resolveSupplyIcon() -> String {
        let haystack = "\(name) \(categoryName ?? "")".lowercased()
        if haystack.contains("screw") || haystack.contains("nail") || haystack.contains("fastener") { return "bolt.fill" }
        if haystack.contains("paint") || haystack.contains("coating") { return "paintbrush.fill" }
        if haystack.contains("tape") || haystack.contains("adhesive") || haystack.contains("glue") { return "bandage.fill" }
        if haystack.contains("wire") || haystack.contains("cable") { return "cable.connector" }
        if haystack.contains("pipe") || haystack.contains("plumb") { return "pipe.and.drop.fill" }
        if haystack.contains("sand") || haystack.contains("concrete") { return "square.stack.3d.up.fill" }
        if haystack.contains("lumber") || haystack.contains("wood") { return "rectangle.split.3x1" }
        if haystack.contains("safety") || haystack.contains("ppe") { return "shield.fill" }
        if haystack.contains("clean") || haystack.contains("solvent") { return "sparkles" }
        return "shippingbox.fill"
    }

    func resolveTaskIcon() -> String {
        switch priority {
        case "extreme", "urgent": return "exclamationmark.circle.fill"
        case "high": return "arrow.up.circle.fill"
        default: return "checklist"
        }
    }

    func resolveSiteIcon() -> String {
        switch locationType {
        case "site": return "map.fill"
        case "building": return "building.2.fill"
        case "level": return "stairs"
        case "unit": return "square.split.2x2.fill"
        case "room": return "door.left.hand.open"
        case "asset": return "wrench.and.screwdriver.fill"
        case "zone": return "mappin.and.ellipse"
        case "area": return "rectangle.dashed"
        default: return "mappin.and.ellipse"
        }
    }

    func resolveBundleIcon() -> String {
        if let icon, !icon.isEmpty {
            #if canImport(UIKit)
            if UIImage(systemName: icon) != nil { return icon }
            #else
            return icon
            #endif
        }
        let hay = name.lowercased()
        if hay.contains("pouch") || hay.contains("bag") || hay.contains("belt") { return "bag.fill" }
        if hay.contains("sea can") || hay.contains("container") || hay.contains("shipping") { return "shippingbox.fill" }
        if hay.contains("truck") || hay.contains("vehicle") || hay.contains("van") { return "truck.box.fill" }
        if hay.contains("box") || hay.contains("crate") { return "archivebox.fill" }
        if hay.contains("toolbox") || hay.contains("kit") { return "wrench.and.screwdriver" }
        if hay.contains("cabinet") || hay.contains("locker") || hay.contains("shelf") { return "cabinet.fill" }
        if hay.contains("trailer") { return "truck.box.fill" }
        return "tray.2.fill"
    }
}
