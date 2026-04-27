import SwiftUI

/// Convert the whole synced note into a home-screen task (“Start a plan”).
struct NoteConvertToTaskSheet: View {
    let noteId: UUID
    let currentUserId: UUID
    let defaultTitle: String
    let descriptionPreview: String
    var onTaskCreated: ((UUID) -> Void)?

    @EnvironmentObject private var profileStore: ProfileContextStore
    @Environment(\.dismiss) private var dismiss
    @State private var orgId: UUID?
    @State private var titleText: String
    @State private var convertTodosToChecklist = true
    @State private var projects: [Obj] = []
    @State private var selectedProjectId: UUID?
    @State private var isSubmitting = false
    @State private var errorText: String?

    init(
        noteId: UUID,
        currentUserId: UUID,
        defaultTitle: String,
        descriptionPreview: String,
        onTaskCreated: ((UUID) -> Void)? = nil
    ) {
        self.noteId = noteId
        self.currentUserId = currentUserId
        self.defaultTitle = defaultTitle
        self.descriptionPreview = descriptionPreview
        self.onTaskCreated = onTaskCreated
        _titleText = State(initialValue: defaultTitle)
    }

    var body: some View {
        NavigationStack {
            Group {
                if orgId == nil {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Loading workspace…")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Form {
                        Section {
                            TextField("Task title", text: $titleText)
                        } header: {
                            Text("Title")
                        }

                        Section {
                            Picker("Project (optional)", selection: $selectedProjectId) {
                                Text("None").tag(Optional<UUID>.none)
                                ForEach(projects, id: \.id) { p in
                                    Text(p.name).tag(Optional(p.id))
                                }
                            }
                            Toggle("Turn to-do lines into checklist items", isOn: $convertTodosToChecklist)
                        } header: {
                            Text("Plan")
                        }

                        if !descriptionPreview.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Section {
                                Text(descriptionPreview)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            } header: {
                                Text("Description preview")
                            }
                        }
                    }
                }
            }
            .navigationTitle("Start a plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create task") {
                        Task { await create() }
                    }
                    .disabled(titleText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSubmitting)
                }
            }
            .overlay {
                if isSubmitting { ProgressView() }
            }
            .task {
                orgId = try? await profileStore.resolvedWorkspaceOrgId()
                if orgId != nil { await loadProjects() }
            }
            .alert("Couldn’t create task", isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )) {
                Button("OK", role: .cancel) { errorText = nil }
            } message: {
                Text(errorText ?? "")
            }
        }
    }

    private func loadProjects() async {
        guard let orgId else { return }
        do {
            let list = try await Store.shared.projects(orgId: orgId, includeArchived: false, limit: 200)
            await MainActor.run { projects = list }
        } catch {
            await MainActor.run { errorText = error.localizedDescription }
        }
    }

    private func create() async {
        guard let orgId else { return }
        let t = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        isSubmitting = true
        defer { isSubmitting = false }
        do {
            let task = try await Store.shared.convertNoteToTask(
                noteId: noteId,
                orgId: orgId,
                projectId: selectedProjectId,
                assignedTo: nil,
                convertTodosToChecklist: convertTodosToChecklist,
                createdBy: currentUserId
            )
            onTaskCreated?(task.id)
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}

// MARK: - Single line

/// Create a home-screen task from one scratchpad line.
struct LineConvertToTaskSheet: View {
    let line: ScratchpadLine
    let currentUserId: UUID
    var onTaskCreated: ((UUID) -> Void)?

    @EnvironmentObject private var profileStore: ProfileContextStore
    @Environment(\.dismiss) private var dismiss
    @State private var orgId: UUID?
    @State private var titleText: String
    @State private var projects: [Obj] = []
    @State private var selectedProjectId: UUID?
    @State private var isSubmitting = false
    @State private var errorText: String?

    init(
        line: ScratchpadLine,
        currentUserId: UUID,
        onTaskCreated: ((UUID) -> Void)? = nil
    ) {
        self.line = line
        self.currentUserId = currentUserId
        self.onTaskCreated = onTaskCreated
        let raw = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
        _titleText = State(initialValue: raw.isEmpty ? "Task" : raw)
    }

    var body: some View {
        NavigationStack {
            Group {
                if orgId == nil {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Loading workspace…")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Form {
                        Section {
                            TextField("Task title", text: $titleText)
                        } header: {
                            Text("Title")
                        }
                        Section {
                            Picker("Project (optional)", selection: $selectedProjectId) {
                                Text("None").tag(Optional<UUID>.none)
                                ForEach(projects, id: \.id) { p in
                                    Text(p.name).tag(Optional(p.id))
                                }
                            }
                        } header: {
                            Text("Plan")
                        }
                    }
                }
            }
            .navigationTitle("New task from line")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        Task { await create() }
                    }
                    .disabled(titleText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSubmitting)
                }
            }
            .overlay {
                if isSubmitting { ProgressView() }
            }
            .task {
                orgId = try? await profileStore.resolvedWorkspaceOrgId()
                if orgId != nil { await loadProjects() }
            }
            .alert("Couldn’t create task", isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )) {
                Button("OK", role: .cancel) { errorText = nil }
            } message: {
                Text(errorText ?? "")
            }
        }
    }

    private func loadProjects() async {
        guard let orgId else { return }
        do {
            let list = try await Store.shared.projects(orgId: orgId, includeArchived: false, limit: 200)
            await MainActor.run { projects = list }
        } catch {
            await MainActor.run { errorText = error.localizedDescription }
        }
    }

    private func create() async {
        guard let orgId else { return }
        let t = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        isSubmitting = true
        defer { isSubmitting = false }
        do {
            var l = line
            l.text = t
            let task = try await Store.shared.convertLineToTask(
                line: l,
                orgId: orgId,
                projectId: selectedProjectId,
                assignedTo: nil,
                createdBy: currentUserId
            )
            onTaskCreated?(task.id)
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}
