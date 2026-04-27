import SwiftUI

private struct SupplyBatchItem: Identifiable {
    let id = UUID()
    let name: String
    var quantity: Int
    var unit: String?
    var category: String?
}

struct BulkAddSuppliesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: BatchFocusField?

    @State private var baseName = ""
    @State private var quantity = 50
    @State private var quantityText = "50"
    @State private var isEditingQuantity = false
    @State private var unit = ""
    @State private var category = ""
    @State private var batchItems: [SupplyBatchItem] = []
    @State private var isCreating = false
    @State private var createdCount = 0
    @State private var totalToCreate = 0
    @State private var errorMessage: String?

    private let presets = [10, 25, 50, 100, 250, 500]
    private let suggestions = [
        "Drywall Screws", "Joint Compound", "Wood Screws", "Nails",
        "Tape", "Caulk", "Paint", "Sandpaper", "Gloves", "Masks"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if !batchItems.isEmpty { batchQueueSection }
                    BatchQuantityCard(
                        label: "Initial quantity",
                        quantity: $quantity,
                        quantityText: $quantityText,
                        isEditingQuantity: $isEditingQuantity,
                        focusBinding: $focusedField,
                        accentColor: .orange,
                        presets: presets,
                        range: 0...9999
                    )
                    BatchNameSection(
                        baseName: $baseName,
                        focusBinding: $focusedField,
                        placeholder: "e.g. Drywall Screws, Joint Compound",
                        suggestions: suggestions,
                        accentColor: .orange
                    )
                    unitCategorySection
                    if !trimmedBaseName.isEmpty { previewSection }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 140)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color(.systemGroupedBackground))
            .safeAreaInset(edge: .bottom) {
                BatchCTABar(
                    canCreate: canCreate,
                    isCreating: isCreating,
                    buttonTitle: createButtonTitle,
                    accentColor: .orange,
                    addToBatchTitle: trimmedBaseName.isEmpty ? nil : "Add to Batch",
                    onAddToBatch: trimmedBaseName.isEmpty ? nil : { addToBatch() },
                    onCreate: { Task { await bulkCreate() } }
                )
            }
            .navigationTitle("Batch Add Supplies")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(isCreating)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        if isEditingQuantity {
                            let digits = quantityText.filter(\.isNumber)
                            if let n = Int(digits), n >= 0 { quantity = min(9999, n) }
                            quantityText = "\(quantity)"
                            isEditingQuantity = false
                        }
                        focusedField = nil
                    }
                    .fontWeight(.semibold)
                }
            }
            .overlay { if isCreating { BatchProgressOverlay(current: createdCount, total: totalToCreate, accentColor: .orange) } }
            .alert("Couldn't add supplies", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "Unknown error")
            }
        }
        .interactiveDismissDisabled(isCreating)
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { focusedField = .name } }
    }

    // MARK: - Batch Queue

    private var batchQueueSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Label("Queue", systemImage: "tray.full")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(batchItems.count) suppl\(batchItems.count == 1 ? "y" : "ies")")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) { ForEach(batchItems) { batchChip($0) } }
                    .padding(.vertical, 1)
            }
        }
        .sectionCard()
    }

    private func batchChip(_ item: SupplyBatchItem) -> some View {
        HStack(spacing: 6) {
            Text("\(item.quantity)")
                .font(.caption.weight(.bold)).foregroundStyle(.white).monospacedDigit()
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Capsule().fill(Color.orange))
            Text(item.name)
                .font(.subheadline.weight(.medium)).foregroundStyle(.primary).lineLimit(1)
            if let u = item.unit, !u.isEmpty {
                Text(u).font(.caption2).foregroundStyle(.secondary)
            }
            Button {
                withAnimation(.snappy(duration: 0.22)) { batchItems.removeAll { $0.id == item.id } }
                lightImpact()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold)).foregroundStyle(.tertiary)
                    .padding(5).background(Color(.tertiarySystemGroupedBackground), in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(Capsule(style: .continuous).fill(Color(.tertiarySystemGroupedBackground)))
    }

    // MARK: - Unit & Category

    private var unitCategorySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Unit & Category", systemImage: "tag")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                TextField("Unit (pcs, boxes, etc.)", text: $unit)
                    .font(.body).padding(14)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                TextField("Category", text: $category)
                    .font(.body).padding(14)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    // MARK: - Preview

    private var previewSection: some View {
        HStack(spacing: 12) {
            Image(systemName: "shippingbox.fill").font(.title2).foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(trimmedBaseName).font(.subheadline.weight(.medium))
                Text("\(quantity) \(unit.isEmpty ? "" : unit) • \(category.isEmpty ? "Uncategorized" : category)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Computed

    private var trimmedBaseName: String { baseName.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var allItemsForCreation: [SupplyBatchItem] {
        var result = batchItems
        let current = trimmedBaseName
        guard !current.isEmpty else { return result }
        let alreadyInBatch = batchItems.contains { $0.name.lowercased() == current.lowercased() }
        if !alreadyInBatch {
            result.append(SupplyBatchItem(name: current, quantity: quantity, unit: unit.isEmpty ? nil : unit, category: category.isEmpty ? nil : category))
        }
        return result
    }

    private var canCreate: Bool { !allItemsForCreation.isEmpty }

    private var createButtonTitle: String {
        let items = allItemsForCreation
        guard !items.isEmpty else { return "Add Supplies" }
        return items.count == 1 ? "Add 1 \(items[0].name)" : "Create \(items.count) Supplies"
    }

    // MARK: - Actions

    private func addToBatch() {
        let name = trimmedBaseName
        guard !name.isEmpty else { return }
        withAnimation(.snappy(duration: 0.25)) {
            if let idx = batchItems.firstIndex(where: { $0.name.lowercased() == name.lowercased() }) {
                batchItems[idx].quantity = quantity
                batchItems[idx].unit = unit.isEmpty ? nil : unit
                batchItems[idx].category = category.isEmpty ? nil : category
            } else {
                batchItems.append(SupplyBatchItem(name: name, quantity: quantity, unit: unit.isEmpty ? nil : unit, category: category.isEmpty ? nil : category))
            }
            baseName = ""; quantity = 50; quantityText = "50"; unit = ""; category = ""
        }
        isEditingQuantity = false
        focusedField = .name
        lightImpact()
    }

    private func bulkCreate() async {
        let items = allItemsForCreation
        guard !items.isEmpty else { return }

        await MainActor.run {
            isCreating = true; createdCount = 0; totalToCreate = items.count; errorMessage = nil
        }

        do {
            let orgId = try await ProfileContextStore.shared.resolvedWorkspaceOrgId()
            for (i, item) in items.enumerated() {
                let supply = Obj.supply(name: item.name, orgId: orgId, category: item.category, quantity: item.quantity, unit: item.unit)
                _ = try await SupplyService.shared.add(supply)
                await MainActor.run { createdCount = i + 1 }
            }
            NotificationCenter.default.post(name: NotificationNames.suppliesInventoryChanged, object: nil)
            await MainActor.run { isCreating = false; dismiss() }
        } catch is CancellationError {
            await MainActor.run { isCreating = false }
        } catch {
            await MainActor.run { isCreating = false; errorMessage = error.localizedDescription }
        }
    }
}
