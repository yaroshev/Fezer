import SwiftUI

/// Detail view for a company member: tasks, projects, profile link, permission requests
struct CompanyMemberDetailView: View {
	let member: CompanyMember
	let company: Company

	@State private var tasks: [TaskDetailed] = []
	@State private var projectAssignments: [ProjectTeamAssignment] = []
	@State private var isLoadingTasks = true
	@State private var isLoadingProjects = true
	@State private var showingPermissionRequest = false
	@State private var permissionRequestSent = false

	private var currentUser: User? { AuthManager.shared.currentUser }

	var body: some View {
		ScrollView {
			VStack(spacing: 20) {
				memberHeader
				tasksSection
				projectsSection
				permissionSection
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 20)
		}
		.background(Color(.systemGroupedBackground))
		.navigationTitle(member.user.displayName)
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				NavigationLink {
					ProfileView(user: member.user)
				} label: {
					Text("Profile")
				}
			}
		}
		.task {
			await loadData()
		}
		.refreshable {
			await loadData()
		}
	}

	private var memberHeader: some View {
		HStack(spacing: 16) {
			AsyncImageView(url: member.user.fullAvatarUrl, size: 64, cornerRadius: 32)
			VStack(alignment: .leading, spacing: 4) {
				Text(member.user.displayName)
					.font(.title2.weight(.semibold))
				Text(member.user.email)
					.font(.subheadline)
					.foregroundStyle(.secondary)
				if let pos = member.positionName, !pos.isEmpty {
					Text(pos)
						.font(.caption)
						.foregroundStyle(.tertiary)
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		}
		.padding(16)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(Color(.secondarySystemGroupedBackground))
		.clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
	}

	private var tasksSection: some View {
		VStack(alignment: .leading, spacing: 12) {
			OrgSectionHeader(title: "Tasks", count: tasks.count)

			if isLoadingTasks {
				HStack {
					Spacer()
					ProgressView()
					Spacer()
				}
				.padding(.vertical, 24)
			} else if tasks.isEmpty {
				OrgEmptyState(
					icon: "checkmark.circle",
					title: "No tasks",
					message: "No tasks assigned to \(member.user.firstName ?? member.user.displayName)"
				)
				.padding(.vertical, 16)
			} else {
				VStack(spacing: 0) {
					ForEach(tasks.prefix(10)) { task in
						NavigationLink {
							TaskDetailSheet(task: task)
						} label: {
							taskRow(task)
						}
						.buttonStyle(.plain)

						if task.id != tasks.prefix(10).last?.id {
							Divider().padding(.leading, 52)
						}
					}
					if tasks.count > 10 {
						Text("+ \(tasks.count - 10) more")
							.font(.caption)
							.foregroundStyle(.secondary)
							.frame(maxWidth: .infinity)
							.padding(.top, 8)
					}
				}
				.padding(16)
				.background(Color(.secondarySystemGroupedBackground))
				.clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
			}
		}
	}

	private func taskRow(_ task: TaskDetailed) -> some View {
		HStack(spacing: 12) {
			Circle()
				.fill(statusColor(for: task.status))
				.frame(width: 8, height: 8)
			VStack(alignment: .leading, spacing: 2) {
				Text(task.title)
					.font(.subheadline.weight(.medium))
					.foregroundStyle(.primary)
				if let due = task.dueDate {
					Text(due.formatted(date: .abbreviated, time: .omitted))
						.font(.caption2)
						.foregroundStyle(.secondary)
				}
			}
			Spacer()
			Text(task.status.displayName)
				.font(.caption2)
				.foregroundStyle(statusColor(for: task.status))
			Image(systemName: "chevron.right")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.tertiary)
		}
		.padding(.vertical, 8)
	}

	private func statusColor(for status: FezerTaskStatus) -> Color {
		switch status {
		case .active: return .blue
		case .upcoming: return .orange
		case .completed: return .green
		case .onHold: return .yellow
		case .cancelled: return .red
		}
	}

	private var projectsSection: some View {
		VStack(alignment: .leading, spacing: 12) {
			OrgSectionHeader(title: "Projects", count: projectAssignments.count)

			if isLoadingProjects {
				HStack {
					Spacer()
					ProgressView()
					Spacer()
				}
				.padding(.vertical, 24)
			} else if projectAssignments.isEmpty {
				OrgEmptyState(
					icon: "hammer",
					title: "No projects",
					message: "Not assigned to any projects yet"
				)
				.padding(.vertical, 16)
			} else {
				VStack(spacing: 0) {
					ForEach(projectAssignments) { a in
						HStack(spacing: 12) {
							Image(systemName: "hammer.fill")
								.font(.caption)
								.foregroundStyle(.green)
								.frame(width: 24)
							Text(a.projectName ?? "Project")
								.font(.subheadline.weight(.medium))
							Spacer()
						}
						.padding(.vertical, 8)

						if a.id != projectAssignments.last?.id {
							Divider().padding(.leading, 36)
						}
					}
				}
				.padding(16)
				.background(Color(.secondarySystemGroupedBackground))
				.clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
			}
		}
	}

	private var permissionSection: some View {
		VStack(alignment: .leading, spacing: 12) {
			Text("Permissions")
				.font(.footnote.weight(.semibold))
				.foregroundStyle(.secondary)
				.textCase(.uppercase)

			VStack(spacing: 0) {
				Button {
					if permissionRequestSent {
						showingPermissionRequest = true
					} else {
						sendPermissionRequest()
					}
				} label: {
					HStack(spacing: 12) {
						Image(systemName: "calendar.badge.clock")
							.font(.body)
							.foregroundStyle(.blue)
							.frame(width: 24)
						VStack(alignment: .leading, spacing: 2) {
							Text("View availability & time")
								.font(.subheadline.weight(.medium))
							Text(permissionRequestSent ? "Request sent" : "Request access to see their schedule")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						Spacer()
						if permissionRequestSent {
							Image(systemName: "checkmark.circle.fill")
								.foregroundStyle(.green)
						} else {
							Image(systemName: "chevron.right")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.tertiary)
						}
					}
					.padding(.vertical, 12)
					.padding(.horizontal, 16)
				}
				.buttonStyle(.plain)
			}
			.background(Color(.secondarySystemGroupedBackground))
			.clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
		}
		.alert("Request sent", isPresented: $showingPermissionRequest) {
			Button("OK", role: .cancel) {}
		} message: {
			Text("\(member.user.displayName) will be notified. They can grant or deny access to their availability.")
		}
	}

	private func sendPermissionRequest() {
		permissionRequestSent = true
		UIImpactFeedbackGenerator(style: .light).impactOccurred()
	}

	private func loadData() async {
		async let t: () = loadTasks()
		async let p: () = loadProjects()
		_ = await (t, p)
	}

	private func loadTasks() async {
		isLoadingTasks = true
		do {
			tasks = try await TaskService.shared.getTasksForUserAllProjects(userId: member.userId, includeCompleted: true)
		} catch {
			tasks = []
		}
		isLoadingTasks = false
	}

	private func loadProjects() async {
		isLoadingProjects = true
		do {
			projectAssignments = try await TeamSupabaseService.shared.fetchProjectsForUser(userId: member.userId)
		} catch {
			projectAssignments = []
		}
		isLoadingProjects = false
	}
}
