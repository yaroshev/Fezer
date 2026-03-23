import SwiftUI

/// Reusable category picker (dropdown) for tools.
struct CategoryPickerView: View {
    @Binding var selectedCategory: ToolCategory?
    @ObservedObject var categoryService: ToolCategoryService
    var onError: ((String) -> Void)?

    @State private var showAddCategory = false
    @State private var showManageCategories = false
    @State private var newCategoryName = ""

    init(selectedCategory: Binding<ToolCategory?>, categoryService: ToolCategoryService, onError: ((String) -> Void)? = nil) {
        _selectedCategory = selectedCategory
        self.categoryService = categoryService
        self.onError = onError
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Category").font(.caption).foregroundStyle(.secondary)
            Menu {
                Button {
                    selectedCategory = nil
                } label: {
                    HStack {
                        Text("None")
                        if selectedCategory == nil { Image(systemName: "checkmark") }
                    }
                }
                ForEach(categoryService.categories) { cat in
                    Button {
                        selectedCategory = cat
                    } label: {
                        HStack {
                            Text(cat.name)
                            if selectedCategory?.id == cat.id { Image(systemName: "checkmark") }
                        }
                    }
                }
                Divider()
                Button {
                    newCategoryName = ""
                    showAddCategory = true
                } label: {
                    Label("Add Category…", systemImage: "plus.circle")
                }
                Button {
                    showManageCategories = true
                } label: {
                    Label("Manage Categories…", systemImage: "gear")
                }
            } label: {
                HStack {
                    Text(selectedCategory?.name ?? "None")
                        .foregroundStyle(selectedCategory != nil ? .primary : .secondary)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .sheet(isPresented: $showManageCategories) {
            ManageToolCategoriesSheet()
                .onDisappear { Task { await categoryService.refresh() } }
        }
        .sheet(isPresented: $showAddCategory) {
            AddCategorySheet(
                name: $newCategoryName,
                onAdd: {
                    Task { await createCategory() }
                },
                onCancel: {
                    showAddCategory = false
                    newCategoryName = ""
                }
            )
        }
    }

    private func createCategory() async {
        let name = newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        do {
            let cat = try await categoryService.create(name: name)
            selectedCategory = cat
            showAddCategory = false
            newCategoryName = ""
        } catch {
            onError?(error.localizedDescription)
        }
    }
}

private struct AddCategorySheet: View {
    @Binding var name: String
    let onAdd: () -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                TextField("Category name", text: $name)
                    .textInputAutocapitalization(.words)
            }
            .navigationTitle("New Category")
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
