import SwiftUI
import CoreImage.CIFilterBuiltins

struct BundleDetailView: View {
    let bundleId: UUID
    var onDelete: (() -> Void)?
    var onUpdate: (() -> Void)?

    @Environment(\.dismiss) private var dismiss

    @State private var bundle: ToolBundle?
    @State private var tools: [Tool] = []
    @State private var editedName = ""
    @State private var isLoading = true
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @State private var showQRViewer = false
    @State private var showAddTools = false

    private let bundleService = ToolBundleService.shared

    var body: some View {
        Group {
            if isLoading && bundle == nil {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let bundle {
                content(bundle)
            } else {
                ContentUnavailableView("Bundle Not Found", systemImage: "tray.2.fill")
            }
        }
        .navigationTitle(bundle?.name ?? "Bundle")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .alert("Error", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .confirmationDialog("Delete this bundle?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete Bundle", role: .destructive) {
                Task { await deleteBundle() }
            }
        } message: {
            Text("The tools inside will be unlinked but not deleted.")
        }
        .sheet(isPresented: $showQRViewer) {
            if let bundle {
                BundleQRCodeViewerView(bundle: bundle)
            }
        }
    }

    // MARK: - Content

    @ViewBuilder
    private func content(_ bundle: ToolBundle) -> some View {
        List {
            headerSection(bundle)
            toolsSection
            actionsSection
        }
        .listStyle(.insetGrouped)
    }

    // MARK: - Header

    private func headerSection(_ bundle: ToolBundle) -> some View {
        Section {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.accentColor.opacity(0.12))
                    Image(systemName: bundle.iconSystemName)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }
                .frame(width: 56, height: 56)

                VStack(alignment: .leading, spacing: 6) {
                    TextField("Bundle Name", text: $editedName, onCommit: {
                        Task { await saveName() }
                    })
                    .font(.title3.weight(.semibold))

                    Text("\(tools.count) tool\(tools.count == 1 ? "" : "s")")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)

            Button {
                showQRViewer = true
            } label: {
                Label("View QR Code", systemImage: "qrcode")
            }
        }
    }

    // MARK: - Tools

    private var toolsSection: some View {
        Section {
            if tools.isEmpty {
                HStack {
                    Spacer()
                    VStack(spacing: 8) {
                        Image(systemName: "tray")
                            .font(.title2)
                            .foregroundStyle(.tertiary)
                        Text("No tools in this bundle")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 20)
                    Spacer()
                }
            } else {
                ForEach(tools) { tool in
                    NavigationLink {
                        ToolDetailView(toolId: tool.id, initialTool: tool, onUpdate: {
                            Task { await load() }
                        })
                    } label: {
                        bundleToolRow(tool)
                    }
                    .swipeActions(edge: .trailing) {
                        Button {
                            Task { await removeTool(tool) }
                        } label: {
                            Label("Remove", systemImage: "tray.and.arrow.up")
                        }
                        .tint(.orange)
                    }
                }
            }
        } header: {
            HStack {
                Text("Contents")
                Spacer()
                Button {
                    showAddTools = true
                } label: {
                    Label("Add", systemImage: "plus")
                        .font(.subheadline.weight(.medium))
                }
                .sheet(isPresented: $showAddTools) {
                    AddToolsToBundleSheet(bundleId: bundleId, existingToolIds: Set(tools.map(\.id))) {
                        Task { await load() }
                        onUpdate?()
                    }
                }
            }
        }
    }

    private func bundleToolRow(_ tool: Tool) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tool.itemStatus.color.gradient)
                Image(systemName: tool.iconSystemName)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 4) {
                Text(tool.name)
                    .font(.body)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Circle()
                        .fill(tool.itemStatus.color)
                        .frame(width: 7, height: 7)
                    Text(tool.itemStatus.displayName)
                        .foregroundStyle(tool.itemStatus.color)
                    if let cat = tool.category {
                        Text("·").foregroundStyle(.quaternary)
                        Text(cat).foregroundStyle(.secondary)
                    }
                }
                .font(.subheadline)
            }

            Spacer(minLength: 8)

            if let price = tool.purchasePrice, price > 0 {
                Text(tool.formattedPrice)
                    .font(.callout)
                    .monospacedDigit()
                    .foregroundStyle(Color(.tertiaryLabel))
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Actions

    private var actionsSection: some View {
        Section {
            Button(role: .destructive) {
                showDeleteConfirm = true
            } label: {
                Label("Delete Bundle", systemImage: "trash")
            }
            .disabled(isDeleting)
        }
    }

    // MARK: - Data

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            async let bundleTask = bundleService.fetch(byId: bundleId)
            async let toolsTask = bundleService.fetchTools(inBundle: bundleId)
            let (b, t) = try await (bundleTask, toolsTask)
            bundle = b
            tools = t
            if let b { editedName = b.name }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveName() async {
        guard var b = bundle, !editedName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let trimmed = editedName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed != b.name else { return }
        isSaving = true
        defer { isSaving = false }
        b.name = trimmed
        do {
            bundle = try await bundleService.update(b)
            onUpdate?()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func removeTool(_ tool: Tool) async {
        do {
            try await bundleService.removeTools([tool.id], fromBundleId: bundleId)
            tools.removeAll { $0.id == tool.id }
            onUpdate?()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteBundle() async {
        guard let bundle else { return }
        isDeleting = true
        do {
            try await bundleService.delete(bundle)
            onDelete?()
            onUpdate?()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
        isDeleting = false
    }
}

// MARK: - Add Tools to Bundle Sheet

struct AddToolsToBundleSheet: View {
    let bundleId: UUID
    let existingToolIds: Set<UUID>
    var onDone: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var bundle: ToolBundle?
    @State private var allTools: [Tool] = []
    @State private var selected: Set<UUID> = []
    @State private var searchText = ""
    @State private var isLoading = true
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if availableTools.isEmpty {
                    ContentUnavailableView(
                        "No Compatible Tools",
                        systemImage: "wrench.and.screwdriver",
                        description: Text("Only tools from the same ownership scope can be added to this bundle.")
                    )
                } else {
                    List(filteredTools) { tool in
                        Button {
                            if selected.contains(tool.id) {
                                selected.remove(tool.id)
                            } else {
                                selected.insert(tool.id)
                            }
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: selected.contains(tool.id) ? "checkmark.circle.fill" : "circle")
                                    .font(.title2)
                                    .foregroundStyle(selected.contains(tool.id) ? Color.accentColor : Color(.tertiaryLabel))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tool.name)
                                        .font(.body)
                                        .foregroundStyle(.primary)
                                    if let cat = tool.category {
                                        Text(cat)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }

                                Spacer()

                                if let bn = tool.bundleName {
                                    Text(bn)
                                        .font(.caption2)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(Color(.tertiarySystemFill)))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                    .searchable(text: $searchText, prompt: "Search tools")
                }
            }
            .navigationTitle("Add Tools")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add \(selected.count)") {
                        Task { await addSelected() }
                    }
                    .disabled(selected.isEmpty || isSaving)
                    .fontWeight(.semibold)
                }
            }
            .task {
                do {
                    async let bundleTask = ToolBundleService.shared.fetch(byId: bundleId)
                    async let toolsTask = ToolService.shared.fetchAll()
                    let (fetchedBundle, fetchedTools) = try await (bundleTask, toolsTask)
                    bundle = fetchedBundle
                    allTools = fetchedTools
                } catch { }
                isLoading = false
            }
        }
    }

    private var availableTools: [Tool] {
        allTools.filter {
            !existingToolIds.contains($0.id)
            && $0.companyId == bundle?.companyId
        }
    }

    private var filteredTools: [Tool] {
        guard !searchText.isEmpty else { return availableTools }
        return availableTools.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
            || ($0.category?.localizedCaseInsensitiveContains(searchText) ?? false)
        }
    }

    private func addSelected() async {
        isSaving = true
        do {
            try await ToolBundleService.shared.assignTools(Array(selected), toBundleId: bundleId)
            onDone()
            dismiss()
        } catch { }
        isSaving = false
    }
}

// MARK: - Bundle QR Code Viewer

struct BundleQRCodeViewerView: View {
    let bundle: ToolBundle
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    Image(systemName: bundle.iconSystemName)
                        .font(.system(size: 40))
                        .foregroundColor(.blue)

                    Text(bundle.name)
                        .font(.title2)
                        .fontWeight(.bold)

                    Text("Scan to load all tools in this bundle")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }

                QRCodeImageView(qrCode: bundle.resolvedQRCode)
                    .frame(width: 250, height: 250)
                    .background(Color.white)
                    .cornerRadius(20)
                    .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)

                Text(bundle.resolvedQRCode)
                    .font(.headline)
                    .fontWeight(.medium)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(8)

                Spacer()

                Button {
                    shareQRCode()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.title3)
                        Text("Share QR Code")
                            .font(.headline)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.blue)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(16)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.blue, lineWidth: 1)
                    )
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(20)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Bundle QR Code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func shareQRCode() {
        guard let qrImage = generateHighResQRCode(from: bundle.resolvedQRCode) else { return }
        let activityVC = UIActivityViewController(activityItems: [qrImage], applicationActivities: nil)
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController?.present(activityVC, animated: true)
        }
    }

    private func generateHighResQRCode(from string: String) -> UIImage? {
        guard let data = string.data(using: .ascii),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
