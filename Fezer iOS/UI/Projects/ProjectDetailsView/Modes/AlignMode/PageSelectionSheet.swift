import SwiftUI

/// Sheet that lets the user pick which pages (blueprints) are part of the current alignment session.
struct PageSelectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel

    @Binding var selected: Set<UUID>

    public init(selected: Binding<Set<UUID>>) {
        _selected = selected
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(detailsViewModel.blueprints.sorted(by: { $0.displayName < $1.displayName })) { bp in
                    HStack {
                        Text(bp.displayName)
                        Spacer()
                        if selected.contains(bp.id) {
                            Image(systemName: "checkmark")
                                .foregroundColor(.accentColor)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if selected.contains(bp.id) {
                            selected.remove(bp.id)
                        } else {
                            selected.insert(bp.id)
                        }
                    }
                }
            }
            .navigationTitle("Select Pages")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .disabled(selected.isEmpty)
                }
            }
        }
    }
} 