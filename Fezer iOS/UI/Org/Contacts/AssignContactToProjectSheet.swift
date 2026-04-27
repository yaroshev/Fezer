import SwiftUI

struct AssignContactToProjectSheet: View {
    let contact: Obj
    let orgId: UUID
    var onAssigned: (() -> Void)?

    @State private var projects: [Obj] = []
    @State private var existingProjectIds: Set<UUID> = []
    @State private var isLoading = true
    @State private var assigningId: UUID?
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if projects.isEmpty {
                    OrgEmptyState(
                        icon: "hammer",
                        title: "No projects",
                        message: "Create a project first to assign contacts."
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    projectList
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Assign to Project")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await loadProjects() }
            .alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) { error = nil }
            } message: {
                if let error { Text(error) }
            }
        }
    }

    private var projectList: some View {
        List {
            ForEach(projects) { project in
                let isAssigned = existingProjectIds.contains(project.id)
                Button {
                    if !isAssigned {
                        Task { await assign(to: project) }
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "hammer.fill")
                            .font(.caption)
                            .foregroundStyle(isAssigned ? .green : .orange)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(project.name)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                            if project.displayLocation != "No location specified" {
                                Text(project.displayLocation)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if assigningId == project.id {
                            ProgressView().controlSize(.small)
                        } else if isAssigned {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        } else {
                            Image(systemName: "plus.circle")
                                .foregroundStyle(.blue)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
                .disabled(isAssigned || assigningId != nil)
            }
        }
        .listStyle(.insetGrouped)
    }

    private func loadProjects() async {
        isLoading = true
        do {
            projects = try await Store.shared.projects(orgId: orgId)
            let edges = try await Store.shared.edges(subjectId: contact.id, predicate: .assignedToProject, activeOnly: true)
            existingProjectIds = Set(edges.map(\.targetId))
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }

    private func assign(to project: Obj) async {
        assigningId = project.id
        do {
            try await Store.shared.assignContactToProject(
                contact.id,
                projectId: project.id,
                orgId: orgId,
                createdBy: AuthManager.shared.currentUser?.id
            )
            existingProjectIds.insert(project.id)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            onAssigned?()
        } catch {
            self.error = error.localizedDescription
        }
        assigningId = nil
    }
}
