import SwiftUI

struct BundlesListSheet: View {
    var onUpdate: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    private let bundleService = ToolBundleService.shared
    @State private var bundles: [ToolBundle] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var showCreateAlert = false
    @State private var newBundleName = ""
    @State private var navigateToBundleId: UUID?

    var body: some View {
        NavigationStack {
            Group {
                if isLoading && bundles.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if bundles.isEmpty {
                    emptyState
                } else {
                    bundlesList
                }
            }
            .navigationTitle("Bundles")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showCreateAlert = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .task { await load() }
            .refreshable { await load() }
            .alert("New Bundle", isPresented: $showCreateAlert) {
                TextField("Name (e.g. Tool Pouch, Sea Can #1)", text: $newBundleName)
                Button("Create") {
                    Task { await createBundle() }
                }
                Button("Cancel", role: .cancel) {
                    newBundleName = ""
                }
            } message: {
                Text("A QR code will be generated automatically.")
            }
            .alert("Error", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .navigationDestination(item: $navigateToBundleId) { bundleId in
                BundleDetailView(bundleId: bundleId, onDelete: {
                    Task { await load() }
                    onUpdate?()
                }, onUpdate: {
                    Task { await load() }
                    onUpdate?()
                })
            }
        }
    }

    // MARK: - Empty

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "tray.2.fill")
                .font(.system(size: 48))
                .foregroundStyle(.tertiary)

            Text("No Bundles")
                .font(.title3.weight(.semibold))

            Text("Group tools into bundles like pouches, sea cans, or trucks. Each bundle gets its own QR code.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Button {
                showCreateAlert = true
            } label: {
                Label("Create Bundle", systemImage: "plus")
                    .font(.body.weight(.semibold))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(Color.accentColor)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - List

    private var bundlesList: some View {
        List {
            ForEach(bundles) { bundle in
                Button {
                    navigateToBundleId = bundle.id
                } label: {
                    bundleRow(bundle)
                }
                .buttonStyle(.plain)
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button(role: .destructive) {
                        Task { await deleteBundle(bundle) }
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func bundleRow(_ bundle: ToolBundle) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.orange.opacity(0.12))
                Image(systemName: bundle.iconSystemName)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.orange)
            }
            .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 4) {
                Text(bundle.name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    let toolCount = bundle.meta.int("tool_count") ?? 0
                    Text("\(toolCount) tool\(toolCount == 1 ? "" : "s")")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Text("·")
                        .foregroundStyle(.quaternary)

                    Text(bundle.resolvedQRCode)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 6)
    }

    // MARK: - Data

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            bundles = try await bundleService.fetchAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func createBundle() async {
        let name = newBundleName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            errorMessage = "Name cannot be empty"
            return
        }
        do {
            let created = try await bundleService.create(name: name)
            newBundleName = ""
            bundles.insert(created, at: 0)
            navigateToBundleId = created.id
            onUpdate?()
        } catch {
            errorMessage = "Failed to create: \(error.localizedDescription)"
        }
    }

    private func deleteBundle(_ bundle: ToolBundle) async {
        do {
            try await bundleService.delete(bundle)
            bundles.removeAll { $0.id == bundle.id }
            onUpdate?()
        } catch {
            errorMessage = "Failed to delete: \(error.localizedDescription)"
        }
    }
}
