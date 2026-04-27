import SwiftUI

struct BundlePickerSheet: View {
    let currentBundleId: UUID?
    let toolId: UUID
    let toolCompanyId: UUID?
    var onPick: (UUID) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var bundles: [ToolBundle] = []
    @State private var isLoading = true

    private var compatibleBundles: [ToolBundle] {
        bundles.filter { $0.companyId == toolCompanyId }
    }

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if compatibleBundles.isEmpty {
                    ContentUnavailableView("No Bundles", systemImage: "tray.2.fill",
                                           description: Text("Create a bundle with the same ownership scope as this tool first."))
                } else {
                    List(compatibleBundles) { bundle in
                        Button {
                            onPick(bundle.id)
                            dismiss()
                        } label: {
                            HStack(spacing: 14) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Color.orange.opacity(0.12))
                                    Image(systemName: bundle.iconSystemName)
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(.orange)
                                }
                                .frame(width: 44, height: 44)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(bundle.name)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(.primary)
                                    Text(bundleToolSubtitle(bundle))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                if bundle.id == currentBundleId {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.accentColor)
                                        .fontWeight(.semibold)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Choose Bundle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .task {
                do {
                    bundles = try await ToolBundleService.shared.fetchAll()
                } catch { }
                isLoading = false
            }
        }
    }

    private func bundleToolSubtitle(_ bundle: ToolBundle) -> String {
        let c = bundle.meta.int("tool_count") ?? 0
        return "\(c) tool\(c == 1 ? "" : "s")"
    }
}
