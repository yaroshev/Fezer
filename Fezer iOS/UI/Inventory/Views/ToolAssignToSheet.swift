import SwiftUI

/// Chooses where a tool is linked: project, bundle, task (planning), or physical placement.
struct ToolAssignToSheet: View {
    let tool: Tool
    let projects: [Obj]
    let onDismiss: () -> Void
    let onAssignmentsChanged: () -> Void

    @State private var showBundlePicker = false
    @State private var showPlaceSheet = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        AssignProjectListView(
                            tool: tool,
                            projects: projects,
                            onAssigned: {
                                onAssignmentsChanged()
                                onDismiss()
                            }
                        )
                    } label: {
                        Label("Project", systemImage: "folder.fill")
                    }

                    Button {
                        showBundlePicker = true
                    } label: {
                        Label("Bundle", systemImage: "tray.2.fill")
                            .foregroundStyle(.primary)
                    }

                    NavigationLink {
                        AssignTaskListView(
                            tool: tool,
                            onAssigned: {
                                onAssignmentsChanged()
                                onDismiss()
                            }
                        )
                    } label: {
                        Label("Task", systemImage: "checkmark.circle.fill")
                    }

                    Button {
                        showPlaceSheet = true
                    } label: {
                        Label("Place", systemImage: "mappin.and.ellipse")
                            .foregroundStyle(.primary)
                    }
                } header: {
                    Text("Assign to")
                } footer: {
                    Text("Project and bundle update where this tool is grouped. Task links it for planning. Place records last known location.")
                }
            }
            .navigationTitle("Assign Tool")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { onDismiss() }
                }
            }
            .sheet(isPresented: $showBundlePicker) {
                BundlePickerSheet(
                    currentBundleId: tool.bundleId,
                    toolId: tool.id,
                    toolCompanyId: tool.companyId
                ) { bundleId in
                    Task { await assignToBundle(bundleId) }
                }
            }
            .sheet(isPresented: $showPlaceSheet) {
                ToolLocationAssignmentSheet(
                    tool: tool,
                    projects: projects,
                    onDismiss: { showPlaceSheet = false },
                    onSaved: {
                        showPlaceSheet = false
                        onAssignmentsChanged()
                        onDismiss()
                    }
                )
            }
            .alert("Error", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func assignToBundle(_ bundleId: UUID) async {
        do {
            if let old = tool.bundleId {
                try await ToolBundleService.shared.removeTools([tool.id], fromBundleId: old)
            }
            try await ToolBundleService.shared.assignTools([tool.id], toBundleId: bundleId)
            await MainActor.run {
                onAssignmentsChanged()
                onDismiss()
            }
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Project

private struct AssignProjectListView: View {
    let tool: Tool
    let projects: [Obj]
    let onAssigned: () -> Void

    @State private var errorMessage: String?

    private var activeProjects: [Obj] {
        projects.filter(\.isProjectActive).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        List {
            Section {
                Button {
                    Task { await applyProject(nil) }
                } label: {
                    HStack {
                        Text("No project")
                        Spacer()
                        if tool.projectId == nil {
                            Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                        }
                    }
                }
            }

            if activeProjects.isEmpty {
                Section {
                    ContentUnavailableView(
                        "No Projects",
                        systemImage: "folder",
                        description: Text("Create a project in your org first.")
                    )
                }
            } else {
                Section {
                    ForEach(activeProjects) { project in
                        Button {
                            Task { await applyProject(project) }
                        } label: {
                            HStack {
                                Text(project.name)
                                Spacer()
                                if tool.projectId == project.id {
                                    Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Project")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Error", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func applyProject(_ project: Obj?) async {
        var updated = tool
        updated.projectId = project?.id
        updated.projectName = project?.name
        updated.projectLocation = project?.meta.string("location")
        do {
            _ = try await ToolService.shared.update(updated)
            await MainActor.run { onAssigned() }
        } catch {
            await MainActor.run { errorMessage = error.localizedDescription }
        }
    }
}

// MARK: - Task

private struct AssignTaskListView: View {
    let tool: Tool
    let onAssigned: () -> Void

    @State private var tasks: [Obj] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if tasks.isEmpty {
                ContentUnavailableView(
                    "No Tasks",
                    systemImage: "checkmark.circle",
                    description: Text("No tasks in this organization yet.")
                )
            } else {
                List(tasks) { task in
                    Button {
                        Task { await allocateToTask(task) }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(task.name)
                                .font(.body.weight(.medium))
                                .foregroundStyle(.primary)
                            let statusRaw = task.status.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !statusRaw.isEmpty {
                                Text(statusRaw.replacingOccurrences(of: "_", with: " ").capitalized)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Task")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadTasks()
        }
        .alert("Error", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func loadTasks() async {
        let all = (try? await Store.shared.tasks(limit: 200)) ?? []
        let filtered = all
            .filter { $0.orgId == tool.orgId }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        await MainActor.run {
            tasks = filtered
            isLoading = false
        }
    }

    private func allocateToTask(_ task: Obj) async {
        guard let userId = AuthManager.shared.currentUser?.id else {
            await MainActor.run { errorMessage = "Not signed in" }
            return
        }
        do {
            try await Store.shared.addTaskInventoryAllocation(objectId: tool.id, taskId: task.id, by: userId)
            await MainActor.run { onAssigned() }
        } catch {
            await MainActor.run { errorMessage = error.localizedDescription }
        }
    }
}
