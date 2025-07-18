import SwiftUI

/// Sheet for capturing metadata when creating a new report draft.
struct NewReportDraftSheet: View {
    // MARK: - Bindings & Callbacks
    @Binding var isPresented: Bool
    var availablePageIds: [UUID]
    var onCreate: (ReportDraft) -> Void

    // MARK: - Form State
    @State private var title: String = ""
    @State private var description: String = ""
    @State private var selectedIds: Set<UUID> = []
    @State private var selectedType: ReportType = .progress

    // Environment
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel

    var body: some View {
        NavigationView {
            Form {
                Section("Info") {
                    Picker("Type", selection: $selectedType) {
                        ForEach(ReportType.allCases) { type in
                            Text(type.displayName).tag(type)
                        }
                    }
                    TextField("Draft Title", text: $title)
                    TextEditor(text: $description)
                        .frame(height: 100)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.secondary.opacity(0.25))
                        )
                }

                Section("Pages") {
                    if detailsViewModel.blueprints.isEmpty {
                        Text("No pages available")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(detailsViewModel.blueprints) { bp in
                            Toggle(isOn: Binding(
                                get: { selectedIds.contains(bp.id) },
                                set: { newValue in
                                    if newValue { selectedIds.insert(bp.id) } else { selectedIds.remove(bp.id) }
                                }
                            )) {
                                Text(bp.displayName)
                            }
                        }
                    }
                }
            }
            .navigationTitle("New Draft")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") { createDraft() }
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func createDraft() {
        let draft = ReportDraft(title: title, description: description, type: selectedType, pages: selectedIds)
        onCreate(draft)
        isPresented = false
    }
}
