import SwiftUI

/// Reusable tags picker (dropdown multi-select) for tools.
struct TagsPickerView: View {
    @Binding var selectedTags: Set<ToolTag>
    @ObservedObject var tagService: ToolTagService
    var onError: ((String) -> Void)?

    @State private var showAddTag = false
    @State private var showManageTags = false
    @State private var newTagName = ""

    init(selectedTags: Binding<Set<ToolTag>>, tagService: ToolTagService, onError: ((String) -> Void)? = nil) {
        _selectedTags = selectedTags
        self.tagService = tagService
        self.onError = onError
    }

    private var labelText: String {
        if selectedTags.isEmpty { return "None" }
        if selectedTags.count == 1 { return selectedTags.first!.name }
        return "\(selectedTags.count) tags"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Tags").font(.caption).foregroundStyle(.secondary)
            Menu {
                ForEach(tagService.tags.sorted(by: { $0.name < $1.name })) { tag in
                    Button {
                        if selectedTags.contains(tag) {
                            selectedTags.remove(tag)
                        } else {
                            selectedTags.insert(tag)
                        }
                    } label: {
                        HStack {
                            Text(tag.name)
                            if selectedTags.contains(tag) { Image(systemName: "checkmark") }
                        }
                    }
                }
                if tagService.tags.isEmpty {
                    Text("No tags yet").foregroundStyle(.secondary)
                }
                Divider()
                Button {
                    newTagName = ""
                    showAddTag = true
                } label: {
                    Label("Create Tag…", systemImage: "plus.circle")
                }
                Button {
                    showManageTags = true
                } label: {
                    Label("Manage Tags…", systemImage: "gear")
                }
            } label: {
                HStack {
                    Text(labelText)
                        .foregroundStyle(selectedTags.isEmpty ? .secondary : .primary)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .sheet(isPresented: $showManageTags) {
            ManageToolTagsSheet()
                .onDisappear { Task { await tagService.refresh() } }
        }
        .sheet(isPresented: $showAddTag) {
            AddTagSheet(
                name: $newTagName,
                onAdd: {
                    Task { await createTag() }
                },
                onCancel: {
                    showAddTag = false
                    newTagName = ""
                }
            )
        }
    }

    private func createTag() async {
        let name = newTagName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        do {
            let tag = try await tagService.create(name: name)
            selectedTags.insert(tag)
            showAddTag = false
            newTagName = ""
        } catch {
            onError?(error.localizedDescription)
        }
    }
}

private struct AddTagSheet: View {
    @Binding var name: String
    let onAdd: () -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                TextField("Tag name", text: $name)
                    .textInputAutocapitalization(.words)
            }
            .navigationTitle("New Tag")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: onAdd)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
