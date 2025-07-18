import SwiftUI

/// Sheet allowing user to edit an existing draft's metadata and associated pages.
struct EditReportDraftSheet: View {
    @Binding var isPresented: Bool
    @State var draft: ReportDraft
    var availablePageIds: [UUID]
    var onSave: (ReportDraft) -> Void

    // Local form state
    @State private var title: String = ""
    @State private var description: String = ""
    @State private var selectedIds: Set<UUID> = []

    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel

    var body: some View {
        NavigationView {
            Form {
                Section("Info") {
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
            .navigationTitle("Edit Draft")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveChanges()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .onAppear(perform: populateForm)
    }

    private func populateForm() {
        title = draft.title
        description = draft.description
        selectedIds = Set(draft.pageAnnotations.keys)
    }

    private func saveChanges() {
        draft.title = title
        draft.description = description
        // Rebuild pageAnnotations map (keep existing annotations where possible)
        var newMap: [UUID: [ReportAnnotation]] = [:]
        for id in selectedIds {
            newMap[id] = draft.pageAnnotations[id] ?? []
        }
        draft.pageAnnotations = newMap
        onSave(draft)
        isPresented = false
    }
} 