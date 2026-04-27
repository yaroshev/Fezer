import SwiftUI

/// Project-level settings: sharing explanation, permission-gated actions, and data refresh.
struct ProjectSettingsView: View {
    let project: Project
    /// Called from "Refresh data" (replaces the removed toolbar refresh control).
    var onRefresh: () async -> Void

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var permissions = PermissionEngine.shared

    @State private var showEditProject = false
    @State private var showTeamsSheet = false
    @State private var isRefreshing = false

    private var projectScope: PermissionScope { .project(id: project.id) }

    private var canManageTeam: Bool {
        permissions.can(.projectManageTeam, in: projectScope)
    }

    private var canEditProject: Bool {
        permissions.can(.projectEdit, in: projectScope)
    }

    private var canInvitePeople: Bool {
        guard let cid = project.companyId else { return false }
        return permissions.can(.peopleInvite, in: .organization(id: cid))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(
                        "You can share this project with people who aren’t in your Connections list. "
                            + "Invite by email or add teammates from your organization — no prior link required."
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                } header: {
                    Text("Sharing")
                }

                Section {
                    if project.companyId == nil {
                        Label {
                            Text("Assign this project to a company to manage teams and org-wide access.")
                                .font(.subheadline)
                        } icon: {
                            Image(systemName: "building.2.crop.circle")
                                .foregroundStyle(.tertiary)
                        }
                    } else if canManageTeam {
                        Button {
                            showTeamsSheet = true
                        } label: {
                            Label("Manage teams & assignments", systemImage: "person.3.fill")
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Manage teams & assignments", systemImage: "person.3.fill")
                                .foregroundStyle(.secondary)
                            Text("You don’t have permission to change who’s on this project. Ask a project manager or org admin.")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }

                    if project.companyId != nil, canInvitePeople {
                        Label {
                            Text("You can invite people to the organization from Company settings; they can then be added to this project.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } icon: {
                            Image(systemName: "person.badge.plus")
                                .foregroundStyle(.blue)
                        }
                    }
                } header: {
                    Text("Who’s on this project")
                }

                Section {
                    if canEditProject {
                        Button {
                            showEditProject = true
                        } label: {
                            Label("Edit project details", systemImage: "pencil")
                        }
                    } else {
                        Label("Edit project details", systemImage: "pencil")
                            .foregroundStyle(.secondary)
                        Text("You can view this project but not edit its details.")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                } header: {
                    Text("Details")
                }

                Section {
                    Button {
                        Task {
                            isRefreshing = true
                            await onRefresh()
                            isRefreshing = false
                        }
                    } label: {
                        HStack {
                            Label("Refresh project data", systemImage: "arrow.clockwise")
                            Spacer()
                            if isRefreshing {
                                ProgressView()
                            }
                        }
                    }
                    .disabled(isRefreshing)
                } footer: {
                    Text("Updates drawings, phases, and other data from the server.")
                        .font(.caption)
                }
            }
            .navigationTitle("Project settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showEditProject) {
                EditProjectSheet(project: project)
            }
            .sheet(isPresented: $showTeamsSheet) {
                ProjectTeamsSheet(project: project)
            }
        }
    }
}
