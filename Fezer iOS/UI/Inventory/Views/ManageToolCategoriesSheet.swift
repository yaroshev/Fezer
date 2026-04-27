import SwiftUI

/// Manage tool categories: list, delete, create.
struct ManageToolCategoriesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var categoryService = ToolCategoryService.shared

    @State private var showAdd = false
    @State private var newName = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if categoryService.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if categoryService.categories.isEmpty {
                    ContentUnavailableView(
                        "No Categories",
                        systemImage: "folder.badge.plus",
                        description: Text("Create categories to organize your tools.")
                    )
                } else {
                    List {
                        ForEach(categoryService.categories) { cat in
                            HStack {
                                Text(cat.name)
                                Spacer()
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    Task { await deleteCategory(cat) }
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Manage Categories")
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
                        TextField("Category name", text: $newName)
                            .textInputAutocapitalization(.words)
                    }
                    .navigationTitle("New Category")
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
                                Task { await createCategory() }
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
                await categoryService.refresh()
            }
        }
    }

    private func createCategory() async {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        do {
            _ = try await categoryService.create(name: name)
            showAdd = false
            newName = ""
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteCategory(_ cat: ToolCategory) async {
        do {
            try await categoryService.delete(cat)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
