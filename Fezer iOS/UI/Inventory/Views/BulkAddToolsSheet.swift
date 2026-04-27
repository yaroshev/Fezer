import SwiftUI

private struct BatchItem: Identifiable {
    let id = UUID()
    let name: String
    var quantity: Int
    var image: UIImage?
}

struct BulkAddToolsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: BatchFocusField?

    @StateObject private var categoryService = ToolCategoryService.shared
    @StateObject private var tagService = ToolTagService.shared

    @State private var baseName = ""
    @State private var defaultCategory: ToolCategory?
    @State private var defaultTags: Set<ToolTag> = []
    @State private var quantity = 10
    @State private var quantityText = "10"
    @State private var isEditingQuantity = false
    @State private var batchItems: [BatchItem] = []
    @State private var isCreating = false
    @State private var createdCount = 0
    @State private var totalToCreate = 0
    @State private var errorMessage: String?

    @State private var selectedImage: UIImage?
    @State private var showingImageSource = false
    @State private var showingImagePicker = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary

    private let presets = [5, 10, 20, 50]
    private let suggestions = [
        "Saw", "Battery", "Drill", "Impact Driver",
        "Hammer", "Tape Measure", "Extension Cord", "Ladder"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if !batchItems.isEmpty { batchQueueSection }
                    BatchQuantityCard(
                        label: "How many?",
                        quantity: $quantity,
                        quantityText: $quantityText,
                        isEditingQuantity: $isEditingQuantity,
                        focusBinding: $focusedField,
                        accentColor: .blue,
                        presets: presets,
                        range: 1...999
                    )
                    BatchNameSection(
                        baseName: $baseName,
                        focusBinding: $focusedField,
                        placeholder: "e.g. Saw, Battery, Drill",
                        suggestions: suggestions,
                        accentColor: .blue
                    )
                    imageSection
                    applyToAllSection
                    if !trimmedBaseName.isEmpty && quantity > 1 { previewSection }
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
                    accentColor: .blue,
                    addToBatchTitle: trimmedBaseName.isEmpty ? nil : "Add to Batch",
                    onAddToBatch: trimmedBaseName.isEmpty ? nil : { addToBatch() },
                    onCreate: { Task { await bulkCreate() } }
                )
            }
            .navigationTitle("Batch Add")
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
                            if let n = Int(digits), n >= 1 { quantity = min(999, n) }
                            quantityText = "\(quantity)"
                            isEditingQuantity = false
                        }
                        focusedField = nil
                    }
                    .fontWeight(.semibold)
                }
            }
            .overlay { if isCreating { BatchProgressOverlay(current: createdCount, total: totalToCreate, accentColor: .blue) } }
            .alert("Couldn't add tools", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "Unknown error")
            }
        }
        .interactiveDismissDisabled(isCreating)
        .task { await categoryService.refresh(); await tagService.refresh() }
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { focusedField = .name } }
        .sheet(isPresented: $showingImagePicker) {
            ProfileImagePicker(selectedImage: $selectedImage, sourceType: imagePickerSourceType)
        }
        .confirmationDialog("Tool Photo", isPresented: $showingImageSource) {
            Button("Take Photo") { imagePickerSourceType = .camera; showingImagePicker = true }
            Button("Choose from Library") { imagePickerSourceType = .photoLibrary; showingImagePicker = true }
            if selectedImage != nil {
                Button("Remove Photo", role: .destructive) { withAnimation { selectedImage = nil } }
            }
        }
    }

    // MARK: - Batch Queue

    private var batchQueueSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Label("Queue", systemImage: "tray.full")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(totalBatchCount) total")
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

    private func batchChip(_ item: BatchItem) -> some View {
        HStack(spacing: 6) {
            if let img = item.image {
                Image(uiImage: img)
                    .resizable().scaledToFill()
                    .frame(width: 24, height: 24)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            Text("\(item.quantity)")
                .font(.caption.weight(.bold)).foregroundStyle(.white).monospacedDigit()
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Capsule().fill(Color.blue))
            Text(item.name)
                .font(.subheadline.weight(.medium)).foregroundStyle(.primary).lineLimit(1)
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
        .padding(.leading, item.image != nil ? 4 : 12)
        .padding(.trailing, 8).padding(.vertical, 6)
        .background(Capsule(style: .continuous).fill(Color(.tertiarySystemGroupedBackground)))
    }

    // MARK: - Image

    private var imageSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Photo", systemImage: "camera")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            Button { showingImageSource = true; lightImpact() } label: {
                HStack(spacing: 14) {
                    if let selectedImage {
                        Image(uiImage: selectedImage)
                            .resizable().scaledToFill()
                            .frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Photo selected").font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                            Text("Applied to all tools in this batch").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "pencil.circle.fill").font(.title3).foregroundStyle(.blue)
                    } else {
                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 22)).foregroundStyle(.blue)
                            .frame(width: 44, height: 44)
                            .background(Color.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Add a photo").font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                            Text("Same image for all tools in this batch").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                }
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Apply to All

    private var applyToAllSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Details", systemImage: "tag")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            CategoryPickerView(selectedCategory: $defaultCategory, categoryService: categoryService)
            TagsPickerView(selectedTags: $defaultTags, tagService: tagService)
        }
        .sectionCard()
    }

    // MARK: - Preview

    private var previewSection: some View {
        let names = generatedNames()
        return VStack(alignment: .leading, spacing: 8) {
            Label("Naming preview", systemImage: "list.number")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            VStack(spacing: 0) {
                previewRow(number: 1, name: names.first ?? "")
                if quantity > 2 {
                    HStack { Spacer(); Text("···").font(.title3).foregroundStyle(.quaternary); Spacer() }
                        .padding(.vertical, 4)
                }
                if quantity > 1 { previewRow(number: quantity, name: names.last ?? "") }
            }
            .padding(4)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text("Each tool is numbered automatically").font(.caption).foregroundStyle(.tertiary)
        }
    }

    private func previewRow(number: Int, name: String) -> some View {
        HStack(spacing: 12) {
            Text("#\(number)")
                .font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(.blue)
                .frame(width: 36, height: 28)
                .background(Color.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            if let selectedImage {
                Image(uiImage: selectedImage)
                    .resizable().scaledToFill()
                    .frame(width: 28, height: 28)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            Text(name).font(.subheadline.weight(.medium)).lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
    }

    // MARK: - Computed

    private var trimmedBaseName: String { baseName.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var totalBatchCount: Int { batchItems.reduce(0) { $0 + $1.quantity } }

    private var allItemsForCreation: [BatchItem] {
        var result = batchItems
        let current = trimmedBaseName
        guard !current.isEmpty, quantity >= 1 else { return result }
        let alreadyInBatch = batchItems.contains { $0.name.lowercased() == current.lowercased() && $0.quantity == quantity }
        if !alreadyInBatch { result.append(BatchItem(name: current, quantity: quantity, image: selectedImage)) }
        return result
    }

    private var canCreate: Bool { !allItemsForCreation.isEmpty }

    private var createButtonTitle: String {
        let items = allItemsForCreation
        let total = items.reduce(0) { $0 + $1.quantity }
        guard total > 0 else { return "Add Tools" }
        if items.count == 1 {
            return total == 1 ? "Add 1 \(items[0].name)" : "Add \(total) \(items[0].name)s"
        }
        return "Create \(total) Tools"
    }

    private func generatedNames() -> [String] {
        let base = trimmedBaseName
        guard quantity > 1 else { return [base] }
        return (0..<quantity).map { "\($0 + 1). \(base)" }
    }

    // MARK: - Actions

    private func addToBatch() {
        let name = trimmedBaseName
        guard !name.isEmpty else { return }
        withAnimation(.snappy(duration: 0.25)) {
            if let idx = batchItems.firstIndex(where: { $0.name.lowercased() == name.lowercased() }) {
                batchItems[idx].quantity = quantity
                batchItems[idx].image = selectedImage
            } else {
                batchItems.append(BatchItem(name: name, quantity: quantity, image: selectedImage))
            }
            baseName = ""
            quantity = 10; quantityText = "10"
        }
        isEditingQuantity = false
        selectedImage = nil
        focusedField = .name
        lightImpact()
    }

    private func bulkCreate() async {
        let items = allItemsForCreation
        guard !items.isEmpty else { return }

        let allNames: [String] = items.flatMap { item in
            (0..<item.quantity).map { i in item.quantity == 1 ? item.name : "\(i + 1). \(item.name)" }
        }
        let imagePerName: [UIImage?] = items.flatMap { item in
            Array(repeating: item.image ?? selectedImage, count: item.quantity)
        }

        let tagIds = Array(defaultTags).map(\.id)

        await MainActor.run {
            isCreating = true; createdCount = 0; totalToCreate = allNames.count; errorMessage = nil
        }

        do {
            let orgId = try await ProfileContextStore.shared.resolvedWorkspaceOrgId()
            let tools: [Tool] = allNames.map { name in
                Obj.tool(name: name, orgId: orgId, category: defaultCategory?.name, tagNames: defaultTags.map(\.name).sorted())
            }
            let tagIdsPerIndex = allNames.map { _ in tagIds }
            let newTools = try await ToolService.shared.addBatch(tools, tagIdsPerIndex: tagIdsPerIndex)
            await MainActor.run { createdCount = newTools.count }

            let uploads = newTools.enumerated().compactMap { i, tool -> (UIImage, UUID)? in
                guard i < imagePerName.count, let img = imagePerName[i] else { return nil }
                return (img, tool.id)
            }
            for chunk in stride(from: 0, to: uploads.count, by: 4) {
                let slice = uploads[chunk..<min(chunk + 4, uploads.count)]
                await withTaskGroup(of: Void.self) { group in
                    for (img, id) in slice { group.addTask { _ = try? await ToolService.shared.uploadToolImage(img, for: id) } }
                }
            }

            NotificationCenter.default.post(name: NotificationNames.toolsInventoryChanged, object: nil)
            await MainActor.run { isCreating = false; dismiss() }
        } catch is CancellationError {
            await MainActor.run { isCreating = false }
        } catch {
            await MainActor.run { isCreating = false; errorMessage = error.localizedDescription }
        }
    }
}
