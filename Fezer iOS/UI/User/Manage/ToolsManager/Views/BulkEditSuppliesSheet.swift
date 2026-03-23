import SwiftUI

struct BulkEditSuppliesSheet: View {
    let selectedIds: Set<UUID>
    let supplies: [Supply]
    var onDone: () -> Void

    private static let projectNoChange = "__no_change__"
    private static let projectClear = "__clear__"

    @State private var categoryText: String = ""
    @State private var applyCategory = false
    @State private var projectPickerValue: String = projectNoChange

    @State private var isApplying = false
    @State private var progressCurrent = 0
    @State private var progressTotal = 0
    @State private var errorMessage: String?

    @StateObject private var projectManager = ProjectManager.shared
    @Environment(\.dismiss) private var dismiss

    private var selectedSupplies: [Supply] {
        supplies.filter { selectedIds.contains($0.id) }
    }

    private var hasChanges: Bool {
        (applyCategory && !categoryText.trimmingCharacters(in: .whitespaces).isEmpty) || projectPickerValue != Self.projectNoChange
    }

    var body: some View {
        NavigationStack {
            List {
                categorySection
                projectSection
            }
            .navigationTitle("Edit \(selectedIds.count) Supplies")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) { applyBar }
            .alert("Error", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .task {
                if projectManager.projects.isEmpty {
                    await projectManager.loadProjects()
                }
            }
        }
    }

    private var categorySection: some View {
        Section("Category") {
            Toggle("Change category", isOn: $applyCategory)
            if applyCategory {
                TextField("e.g. Fasteners, Consumables", text: $categoryText)
                    .textInputAutocapitalization(.words)
            }
        }
    }

    private var projectSection: some View {
        Section("Project") {
            Picker("Assign to project", selection: $projectPickerValue) {
                Text("No Change").tag(Self.projectNoChange)
                Text("Unassigned").tag(Self.projectClear)
                ForEach(projectManager.projects.filter(\.isActive)) { project in
                    Text(project.name).tag(project.id.uuidString)
                }
            }
        }
    }

    private var applyBar: some View {
        VStack(spacing: 0) {
            Divider()
            VStack(spacing: 8) {
                if isApplying {
                    ProgressView(value: Double(progressCurrent), total: Double(max(progressTotal, 1)))
                        .tint(Color.orange)
                    Text("Updating \(progressCurrent) of \(progressTotal)…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button {
                    Task { await applyChanges() }
                } label: {
                    Group {
                        if isApplying {
                            ProgressView().tint(.white)
                        } else {
                            Text("Apply Changes")
                                .font(.body.weight(.semibold))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .disabled(isApplying || !hasChanges)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
        .background(.ultraThinMaterial)
    }

    private func applyChanges() async {
        let targets = selectedSupplies
        isApplying = true
        progressTotal = targets.count
        progressCurrent = 0

        let service = SupplyService.shared
        let changingCategory = applyCategory && !categoryText.trimmingCharacters(in: .whitespaces).isEmpty
        let newCategory = changingCategory ? categoryText.trimmingCharacters(in: .whitespaces) : nil

        let changingProject = projectPickerValue != Self.projectNoChange
        let clearProject = projectPickerValue == Self.projectClear
        let targetProjectId = clearProject ? nil : UUID(uuidString: projectPickerValue)
        var targetProject: Project?
        if let pid = targetProjectId {
            targetProject = await projectManager.getProject(by: pid)
        }

        do {
            for supply in targets {
                var updated = supply

                if changingCategory {
                    updated.category = newCategory
                }

                if changingProject {
                    updated.projectId = targetProjectId
                    updated.projectName = targetProject?.name
                    updated.projectLocation = targetProject?.location
                }

                if changingCategory || changingProject {
                    _ = try await service.update(updated)
                }

                await MainActor.run { progressCurrent += 1 }
            }

            NotificationCenter.default.post(name: NotificationNames.suppliesInventoryChanged, object: nil)
            onDone()
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
                isApplying = false
            }
        }
    }
}
