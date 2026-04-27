import SwiftUI

/// Full history of inspections for a tool.
struct ToolInspectionHistoryView: View {
    let toolId: UUID
    var toolName: String?
    var onDismiss: () -> Void

    @State private var inspections: [ToolInspection] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView("Loading inspections…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if inspections.isEmpty {
                    ContentUnavailableView {
                        Label("No Inspections", systemImage: "clipboard")
                    } description: {
                        Text("Inspections for this tool will appear here.")
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(inspections) { inspection in
                            NavigationLink {
                                ToolInspectionDetailView(inspection: inspection, toolName: toolName)
                            } label: {
                                inspectionRow(inspection)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Inspection History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { onDismiss() }
                }
            }
            .task { await load() }
            .refreshable { await load() }
            .alert("Error", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "Unknown error")
            }
        }
    }

    private func inspectionRow(_ inspection: ToolInspection) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "clipboard.checklist")
                .font(.system(size: 18))
                .foregroundStyle(.blue)
                .frame(width: 36, height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.blue.opacity(0.12))
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(Formatters.dateTimeShort.string(from: inspection.performedAt))
                    .font(.subheadline.weight(.medium))
                if let due = inspection.nextInspectionDue {
                    Text("Next: \(Formatters.dateMedium.string(from: due))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
        }
        .padding(.vertical, 4)
    }

    private func load() async {
        isLoading = true
        do {
            inspections = try await ToolInspectionService.shared.fetchInspections(forTool: toolId)
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
