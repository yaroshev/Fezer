import SwiftUI

/// Manage tool tags: list, delete, create.
struct ManageToolTagsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var tagService = ToolTagService.shared

    @State private var showAdd = false
    @State private var newName = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if tagService.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if tagService.tags.isEmpty {
                    ContentUnavailableView(
                        "No Tags",
                        systemImage: "tag.badge.plus",
                        description: Text("Create tags to label your tools.")
                    )
                } else {
                    List {
                        ForEach(tagService.tags) { tag in
                            HStack {
                                Text(tag.name)
                                Spacer()
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    Task { await deleteTag(tag) }
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Manage Tags")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        newName = ""
                        showAdd = true
                    } label: {
                        Image(systemName: "plus.circle")
                    }
                }
            }
            .sheet(isPresented: $showAdd) {
                NavigationStack {
                    Form {
                        TextField("Tag name", text: $newName)
                            .textInputAutocapitalization(.words)
                    }
                    .navigationTitle("New Tag")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") {
                                showAdd = false
                                newName = ""
                            }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Add") {
                                Task { await createTag() }
                            }
                            .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                }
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
                await tagService.refresh()
            }
        }
    }

    private func createTag() async {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        do {
            _ = try await tagService.create(name: name)
            showAdd = false
            newName = ""
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteTag(_ tag: ToolTag) async {
        do {
            try await tagService.delete(tag)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
