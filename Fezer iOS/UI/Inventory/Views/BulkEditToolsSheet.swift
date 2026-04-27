import SwiftUI
import UIKit

struct BulkEditToolsSheet: View {
    let selectedIds: Set<UUID>
    let tools: [Tool]
    var onDone: () -> Void

    private static let catNoChange = "__no_change__"
    private static let catClear = "__clear__"
    private static let companyNoChange = "__company_no_change__"

    @State private var selectedImage: UIImage?
    @State private var categoryPickerValue: String = catNoChange
    @State private var statusChoice: ItemStatus?
    @State private var companyPickerValue: String = companyNoChange

    @State private var isApplying = false
    @State private var progressCurrent = 0
    @State private var progressTotal = 0
    @State private var errorMessage: String?

    @State private var showPhotoSourceDialog = false
    @State private var showPhotoPicker = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary

    @StateObject private var categoryService = ToolCategoryService.shared
    @State private var myCompanies: [Company] = []
    @Environment(\.dismiss) private var dismiss

    private var selectedTools: [Tool] {
        tools.filter { selectedIds.contains($0.id) }
    }

    private var hasPersonalToolsSelected: Bool {
        selectedTools.contains { $0.companyId == nil }
    }

    private var hasChanges: Bool {
        selectedImage != nil || categoryPickerValue != Self.catNoChange || statusChoice != nil || companyPickerValue != Self.companyNoChange
    }

    var body: some View {
        NavigationStack {
            List {
                photoSection
                categorySection
                statusSection
                if hasPersonalToolsSelected {
                    companySection
                }
            }
            .navigationTitle("Edit \(selectedIds.count) Tools")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) { applyBar }
            .confirmationDialog("Add Photo", isPresented: $showPhotoSourceDialog, titleVisibility: .hidden) {
                Button("Photo Library") {
                    imagePickerSourceType = .photoLibrary
                    showPhotoPicker = true
                }
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button("Camera") {
                        imagePickerSourceType = .camera
                        showPhotoPicker = true
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .fullScreenCover(isPresented: $showPhotoPicker) {
                MultiImagePicker(sourceType: imagePickerSourceType) { images in
                    if let img = images.first { selectedImage = img }
                    showPhotoPicker = false
                }
                .ignoresSafeArea()
            }
            .alert("Error", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .task {
                if categoryService.categories.isEmpty {
                    await categoryService.refresh()
                }
                myCompanies = (try? await CompanySupabaseService.shared.fetchMyCompanies()) ?? []
            }
        }
    }

    // MARK: - Photo

    private var photoSection: some View {
        Section("Photo") {
            Button { showPhotoSourceDialog = true } label: {
                HStack(spacing: 14) {
                    ZStack {
                        if let image = selectedImage {
                            Image(uiImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } else {
                            Color.accentColor.opacity(0.1)
                            Image(systemName: "camera.fill")
                                .font(.title3)
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(selectedImage != nil ? "Photo Selected" : "Set Photo")
                            .font(.body.weight(.medium))
                        Text("Apply to all \(selectedIds.count) tools")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
            .foregroundStyle(.primary)

            if selectedImage != nil {
                Button("Clear Selection", role: .destructive) {
                    selectedImage = nil
                }
            }
        }
    }

    // MARK: - Category

    private var categorySection: some View {
        Section("Category") {
            Picker("Category", selection: $categoryPickerValue) {
                Text("No Change").tag(Self.catNoChange)
                Text("None").tag(Self.catClear)
                ForEach(categoryService.categories) { cat in
                    Text(cat.name).tag(cat.id.uuidString)
                }
            }
        }
    }

    // MARK: - Status

    private var statusSection: some View {
        Section("Status") {
            Picker("Status", selection: $statusChoice) {
                Text("No Change").tag(ItemStatus?.none)
                ForEach(ItemStatus.toolRelevant, id: \.self) { status in
                    Text(status.displayName).tag(Optional(status))
                }
            }
        }
    }

    // MARK: - Company (Transfer to Company)

    private var companySection: some View {
        Section("Ownership") {
            Picker("Transfer to", selection: $companyPickerValue) {
                Text("No Change").tag(Self.companyNoChange)
                ForEach(myCompanies) { company in
                    Text(company.name).tag(company.id.uuidString)
                }
            }
        }
    }

    // MARK: - Apply Bar

    private var applyBar: some View {
        VStack(spacing: 0) {
            Divider()
            VStack(spacing: 8) {
                if isApplying {
                    ProgressView(value: Double(progressCurrent), total: Double(max(progressTotal, 1)))
                        .tint(Color.accentColor)
                    Text("Updating \(progressCurrent) of \(progressTotal)…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button {
                    Task { await applyChanges() }
                } label: {
                    Group {
                        if isApplying {
                            ProgressView().tint(.white)
                        } else {
                            Text("Apply Changes")
                                .font(.body.weight(.semibold))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isApplying || !hasChanges)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
        .background(.ultraThinMaterial)
    }

    // MARK: - Apply Logic

    private func applyChanges() async {
        let targets = selectedTools
        isApplying = true
        progressTotal = targets.count
        progressCurrent = 0

        let service = ToolService.shared

        let changingCategory = categoryPickerValue != Self.catNoChange
        let clearCategory = categoryPickerValue == Self.catClear
        let categoryId = UUID(uuidString: categoryPickerValue)
        let categoryName = categoryId.flatMap { id in categoryService.categories.first { $0.id == id }?.name }

        let changingCompany = companyPickerValue != Self.companyNoChange
        let targetCompanyId = UUID(uuidString: companyPickerValue)
        let targetCompanyName = targetCompanyId.flatMap { id in myCompanies.first { $0.id == id }?.name }

        do {
            for tool in targets {
                var updated = tool

                if changingCategory {
                    if clearCategory {
                        updated.categoryId = nil
                        updated.category = nil
                    } else {
                        updated.categoryId = categoryId
                        updated.category = categoryName
                    }
                }

                if let status = statusChoice {
                    updated.itemStatus = status
                }

                if changingCompany, let companyId = targetCompanyId, let companyName = targetCompanyName, tool.companyId == nil {
                    updated = updated.replacingOrg(id: companyId, org: .init(name: companyName, slug: nil))
                }

                if changingCategory || statusChoice != nil || (changingCompany && updated.companyId != tool.companyId) {
                    _ = try await service.update(updated)
                }

                if let image = selectedImage {
                    _ = try await service.uploadToolImage(image, for: tool.id)
                }

                await MainActor.run { progressCurrent += 1 }
            }

            NotificationCenter.default.post(name: NotificationNames.toolsInventoryChanged, object: nil)
            onDone()
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
                isApplying = false
            }
        }
    }
}
