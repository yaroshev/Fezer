import SwiftUI

struct ProjectAttendanceSheet: View {
    let project: Project
    @StateObject private var viewModel: ProjectAttendanceOverviewViewModel
    @State private var selectedType: AttendanceType = .assigned
    @State private var selectedMember: ProjectMember?
    
    enum AttendanceType: String, CaseIterable {
        case assigned = "Assigned"
        case present = "Present"
        case expected = "Expected"
        
        var icon: String {
            switch self {
            case .assigned: return "person.2"
            case .present: return "checkmark.circle.fill"
            case .expected: return "clock"
            }
        }
        
        var color: Color {
            switch self {
            case .assigned: return .blue
            case .present: return .green
            case .expected: return .orange
            }
        }
    }
    
    init(project: Project) {
        self.project = project
        _viewModel = StateObject(wrappedValue: ProjectAttendanceOverviewViewModel(projectId: project.id))
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header stats
                attendanceStatsHeader
                
                // Type switcher
                attendanceTypeSwitcher
                
                Divider()
                    .background(Color(.systemGray4))
                
                // Content
                if viewModel.isLoading { 
                    loadingView 
                } else { 
                    content 
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Team Attendance")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.loadAttendanceData() }
            .refreshable { await viewModel.refreshAttendanceData() }
        }
        .sheet(item: $selectedMember) { member in
            MemberDetailSheet(member: member, project: project)
        }
    }
    
    private var attendanceStatsHeader: some View {
        VStack(spacing: 16) {
            // Main stats
            HStack(spacing: 24) {
                ProjectAttendanceStatCard(
                    title: "Present",
                    value: "\(viewModel.presentCount)",
                    subtitle: "out of \(viewModel.totalAssignedCount)",
                    color: .green,
                    icon: "checkmark.circle.fill"
                )
                
                ProjectAttendanceStatCard(
                    title: "Attendance",
                    value: "\(Int(viewModel.attendancePercentage))%",
                    subtitle: "completion rate",
                    color: viewModel.attendancePercentage >= 80 ? .green : viewModel.attendancePercentage >= 60 ? .orange : .red,
                    icon: "chart.bar.fill"
                )
                
                ProjectAttendanceStatCard(
                    title: "Assigned",
                    value: "\(viewModel.totalAssignedCount)",
                    subtitle: "team members",
                    color: .blue,
                    icon: "person.2.fill"
                )
            }
            .padding(.horizontal, 20)
            
            // Progress bar
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Attendance Progress")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    Spacer()
                    Text("\(viewModel.presentCount)/\(viewModel.totalAssignedCount)")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                }
                
                ProgressView(value: Double(viewModel.presentCount), total: Double(max(viewModel.totalAssignedCount, 1)))
                    .progressViewStyle(LinearProgressViewStyle(tint: viewModel.attendancePercentage >= 80 ? .green : .orange))
                    .scaleEffect(x: 1, y: 2, anchor: .center)
            }
            .padding(.horizontal, 20)
        }
        .padding(.vertical, 20)
        .background(Color(.systemBackground))
    }
    
    private var attendanceTypeSwitcher: some View {
        HStack(spacing: 0) {
            ForEach(AttendanceType.allCases, id: \.self) { type in
                Button(action: { 
                    withAnimation(.easeInOut(duration: 0.2)) { 
                        selectedType = type 
                    } 
                }) {
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: type.icon)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(selectedType == type ? type.color : .secondary)
                            
                            Text(type.rawValue)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(selectedType == type ? type.color : .secondary)
                        }
                        
                        Rectangle()
                            .fill(selectedType == type ? type.color : Color.clear)
                            .frame(height: 3)
                            .animation(.easeInOut(duration: 0.2), value: selectedType)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }
        }
        .padding(.horizontal, 20)
        .background(Color(.systemBackground))
    }
    
    private var loadingView: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.5)
                .tint(.blue)
            
            Text("Loading attendance data...")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
    
    private var content: some View {
        Group {
            if currentMembers().isEmpty {
                emptyStateView
            } else {
                membersListView
            }
        }
    }
    
    private var membersListView: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(currentMembers()) { member in
                    MemberCard(member: member) {
                        selectedMember = member
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(Color(.systemGroupedBackground))
    }
    
    private func currentMembers() -> [ProjectMember] {
        switch selectedType {
        case .assigned: return viewModel.assignedMembers
        case .present: return viewModel.presentMembers
        case .expected: return viewModel.assignedMembers // For now, same as assigned
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 24) {
            // Icon
            Circle()
                .fill(Color.gray.opacity(0.1))
                .frame(width: 80, height: 80)
                .overlay(
                    Image(systemName: "person.slash")
                        .font(.system(size: 32, weight: .medium))
                        .foregroundColor(.gray)
                )
            
            // Text
            VStack(spacing: 8) {
                Text("No members found")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Text("No team members are assigned to this project yet.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
}

// MARK: - Stat Card Component
private struct ProjectAttendanceStatCard: View {
    let title: String
    let value: String
    let subtitle: String
    let color: Color
    let icon: String
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .medium))
                .foregroundColor(color)
            
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.primary)
            
            VStack(spacing: 2) {
                Text(title)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                Text(subtitle)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }
}

// MARK: - Member Card Component
private struct MemberCard: View {
    let member: ProjectMember
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Avatar with status indicator
                ZStack(alignment: .bottomTrailing) {
                    Circle()
                        .fill(LinearGradient(
                            colors: [Color.blue.opacity(0.8), Color.blue],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                        .frame(width: 50, height: 50)
                        .overlay(
                            Text(String(member.displayName.prefix(1)))
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(.white)
                        )
                    
                    // Status indicator
                    Circle()
                        .fill(member.isPresent ? Color.green : Color.red)
                        .frame(width: 16, height: 16)
                        .overlay(
                            Circle()
                                .stroke(Color(.systemBackground), lineWidth: 2)
                        )
                }
                
                // Member info
                VStack(alignment: .leading, spacing: 6) {
                    Text(member.displayName)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    
                    HStack(spacing: 8) {
                        // Team badge
                        if let teamName = member.teamName {
                            Label(teamName, systemImage: "person.3")
                                .font(.caption)
                                .foregroundColor(.blue)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.blue.opacity(0.1))
                                .clipShape(Capsule())
                        }
                        
                        // Role badge
                        Label(member.role.displayName, systemImage: "star")
                            .font(.caption)
                            .foregroundColor(.orange)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.orange.opacity(0.1))
                            .clipShape(Capsule())
                    }
                    
                    // Status text
                    HStack(spacing: 4) {
                        Image(systemName: member.isPresent ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(member.isPresent ? .green : .red)
                        
                        Text(member.isPresent ? "Present" : "Absent")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(member.isPresent ? .green : .red)
                    }
                }
                
                Spacer()
                
                // Arrow indicator
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Color.secondary)
            }
            .padding(16)
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .shadow(color: Color.black.opacity(0.05), radius: 2, x: 0, y: 1)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Member Detail Sheet
fileprivate struct MemberDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let member: ProjectMember
    let project: Project
    @StateObject private var taskOverview: MemberTaskOverviewViewModel
    
    init(member: ProjectMember, project: Project) {
        self.member = member
        self.project = project
        _taskOverview = StateObject(wrappedValue: MemberTaskOverviewViewModel(userId: member.userId, projectId: project.id))
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Member header
                    memberHeaderCard
                    
                    // Tasks overview
                    if taskOverview.isLoading {
                        loadingTasksView
                    } else {
                        tasksOverviewCard
                    }
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(member.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.medium)
                }
            }
            .task { await taskOverview.loadTasks() }
        }
    }
    
    private var memberHeaderCard: some View {
        VStack(spacing: 20) {
            // Avatar and status
            ZStack(alignment: .bottomTrailing) {
                Circle()
                    .fill(LinearGradient(
                        colors: [Color.blue.opacity(0.8), Color.blue],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .frame(width: 80, height: 80)
                    .overlay(
                        Text(String(member.displayName.prefix(1)))
                            .font(.system(size: 32, weight: .bold))
                            .foregroundColor(.white)
                    )
                
                Circle()
                    .fill(member.isPresent ? Color.green : Color.red)
                    .frame(width: 24, height: 24)
                    .overlay(
                        Circle()
                            .stroke(Color(.systemBackground), lineWidth: 3)
                    )
            }
            
            // Member info
            VStack(spacing: 12) {
                Text(member.displayName)
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
                
                // Status badge
                HStack(spacing: 6) {
                    Image(systemName: member.isPresent ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundColor(member.isPresent ? .green : .red)
                    
                    Text(member.isPresent ? "Present" : "Absent")
                        .fontWeight(.medium)
                        .foregroundColor(member.isPresent ? .green : .red)
                }
                .font(.subheadline)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background((member.isPresent ? Color.green : Color.red).opacity(0.1))
                .clipShape(Capsule())
                
                // Team and role info
                HStack(spacing: 16) {
                    if let teamName = member.teamName {
                        Label(teamName, systemImage: "person.3")
                            .font(.subheadline)
                            .foregroundColor(.blue)
                    }
                    
                    Label(member.role.displayName, systemImage: "star")
                        .font(.subheadline)
                        .foregroundColor(.orange)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
    }
    
    private var loadingTasksView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
                .tint(.blue)
            
            Text("Loading tasks...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(40)
        .background(Color(.systemBackground))
        .cornerRadius(16)
    }
    
    private var tasksOverviewCard: some View {
        VStack(spacing: 20) {
            // Header
            HStack {
                Text("Task Overview")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Text("\(taskOverview.totalTasksCount) total")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            // Task sections
            VStack(spacing: 16) {
                TaskSectionCard(
                    title: "Current Tasks",
                    count: taskOverview.currentTasks.count,
                    tasks: taskOverview.currentTasks,
                    color: .blue,
                    icon: "play.circle.fill"
                )
                
                TaskSectionCard(
                    title: "Upcoming Tasks",
                    count: taskOverview.upcomingTasks.count,
                    tasks: taskOverview.upcomingTasks,
                    color: .orange,
                    icon: "clock.fill"
                )
                
                TaskSectionCard(
                    title: "Completed Tasks",
                    count: taskOverview.completedTasks.count,
                    tasks: taskOverview.completedTasks,
                    color: .green,
                    icon: "checkmark.circle.fill"
                )
            }
        }
        .padding(20)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
    }
}

// MARK: - Task Section Card
private struct TaskSectionCard: View {
    let title: String
    let count: Int
    let tasks: [TaskDetailed]
    let color: Color
    let icon: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Section header
            HStack {
                Label(title, systemImage: icon)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(color)
                
                Spacer()
                
                Text("\(count)")
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundColor(color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(color.opacity(0.1))
                    .clipShape(Capsule())
            }
            
            if tasks.isEmpty {
                Text("No \(title.lowercased())")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 8) {
                    ForEach(tasks.prefix(3)) { task in
                        TaskRowCard(task: task, color: color)
                    }
                    
                    if tasks.count > 3 {
                        Text("+ \(tasks.count - 3) more")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(.top, 4)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }
}

// MARK: - Task Row Card
private struct TaskRowCard: View {
    let task: TaskDetailed
    let color: Color
    
    var body: some View {
        HStack(spacing: 12) {
            // Priority indicator
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 4, height: 32)
            
            // Task info
            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                
                if let description = task.description {
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                
                if let dueDate = task.dueDate {
                    Text("Due: \(dueDate.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            // Status badge
            Text(task.status.displayName)
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundColor(color)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(color.opacity(0.1))
                .clipShape(Capsule())
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Member Task Overview ViewModel
@MainActor
final class MemberTaskOverviewViewModel: ObservableObject {
    @Published var isLoading = false
    @Published var currentTasks: [TaskDetailed] = []
    @Published var upcomingTasks: [TaskDetailed] = []
    @Published var completedTasks: [TaskDetailed] = []
    
    private let taskService = TaskService.shared
    private let userId: UUID
    private let projectId: UUID
    
    var totalTasksCount: Int {
        currentTasks.count + upcomingTasks.count + completedTasks.count
    }
    
    init(userId: UUID, projectId: UUID) {
        self.userId = userId
        self.projectId = projectId
    }
    
    func loadTasks() async {
        isLoading = true
        
        do {
            // Load tasks assigned to this user for this project
            let allTasks = try await taskService.getTasksForUser(userId: userId, projectId: projectId)
            
            currentTasks = allTasks.filter { $0.status == .active }
            upcomingTasks = allTasks.filter { $0.status == .upcoming }
            completedTasks = allTasks.filter { $0.status == .completed }
        } catch {
            print("Error loading tasks for user: \(error)")
        }
        
        isLoading = false
    }
} 
