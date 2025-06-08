import SwiftUI

struct SwitchProjectView: View {
    let user: User
    @StateObject private var clockInOutManager = ClockInOutManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var projects: [Project] = []
    @State private var isLoading = true
    @State private var selectedProject: Project?
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 12) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 80))
                        .foregroundColor(.orange)
                    
                    Text("Switch Project")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("Select a new project to switch to while staying clocked in")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                .padding(.top, 40)
                
                // Current Project Info
                if let currentProject = clockInOutManager.currentProject {
                    VStack(spacing: 12) {
                        Text("Currently Working On")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        
                        CurrentProjectCard(project: currentProject)
                    }
                    .padding(.horizontal)
                }
                
                // Projects List
                if isLoading {
                    Spacer()
                    ProgressView()
                        .scaleEffect(1.2)
                    Text("Loading projects...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                } else if availableProjects.isEmpty {
                    Spacer()
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 50))
                            .foregroundColor(.orange)
                        
                        Text("No Other Projects")
                            .font(.headline)
                        
                        Text("No other projects are available to switch to")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    Spacer()
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Available Projects")
                            .font(.headline)
                            .padding(.horizontal)
                        
                        ScrollView {
                            LazyVStack(spacing: 12) {
                                ForEach(availableProjects) { project in
                                    SwitchProjectCard(
                                        project: project,
                                        isSelected: selectedProject?.id == project.id,
                                        onTap: {
                                            selectedProject = project
                                        }
                                    )
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                    
                    // Switch Button
                    Button(action: {
                        if let project = selectedProject {
                            switchToProject(project)
                        }
                    }) {
                        Text("Switch to Project")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(selectedProject != nil ? Color.orange : Color.gray)
                            .cornerRadius(16)
                    }
                    .disabled(selectedProject == nil)
                    .padding(.horizontal)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle("Switch Project")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(
                leading: Button("Cancel") {
                    dismiss()
                }
            )
            .onAppear {
                loadProjects()
            }
            .overlay {
                if clockInOutManager.isLoading {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                    
                    VStack {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(1.5)
                        Text("Switching Project...")
                            .foregroundColor(.white)
                            .font(.headline)
                            .padding(.top)
                    }
                }
            }
        }
    }
    
    private var availableProjects: [Project] {
        guard let currentProjectId = clockInOutManager.currentProject?.id else {
            return projects
        }
        return projects.filter { $0.id != currentProjectId }
    }
    
    private func loadProjects() {
        Task {
            projects = await clockInOutManager.fetchProjects()
            isLoading = false
        }
    }
    
    private func switchToProject(_ project: Project) {
        Task {
            await clockInOutManager.switchProject(to: project)
            
            if clockInOutManager.error == nil {
                dismiss()
            }
        }
    }
}

struct CurrentProjectCard: View {
    let project: Project
    
    var body: some View {
        HStack(spacing: 16) {
            // Project Icon
            Image(systemName: "building.2")
                .font(.title2)
                .foregroundColor(.white)
                .frame(width: 50, height: 50)
                .background(
                    Circle()
                        .fill(Color.green)
                )
            
            // Project Info
            VStack(alignment: .leading, spacing: 4) {
                Text(project.displayName)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                if let description = project.description {
                    Text(description)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                
                HStack {
                    Image(systemName: "location")
                        .font(.caption)
                    Text(project.displayLocation)
                        .font(.caption)
                }
                .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // Active Indicator
            VStack {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundColor(.green)
                Text("Active")
                    .font(.caption)
                    .foregroundColor(.green)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.green, lineWidth: 2)
        )
    }
}

struct SwitchProjectCard: View {
    let project: Project
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Project Icon
                Image(systemName: "building.2")
                    .font(.title2)
                    .foregroundColor(isSelected ? .white : .orange)
                    .frame(width: 50, height: 50)
                    .background(
                        Circle()
                            .fill(isSelected ? Color.orange : Color.orange.opacity(0.1))
                    )
                
                // Project Info
                VStack(alignment: .leading, spacing: 4) {
                    Text(project.displayName)
                        .font(.headline)
                        .foregroundColor(isSelected ? .white : .primary)
                        .multilineTextAlignment(.leading)
                    
                    if let description = project.description {
                        Text(description)
                            .font(.subheadline)
                            .foregroundColor(isSelected ? .white.opacity(0.8) : .secondary)
                            .lineLimit(2)
                    }
                    
                    HStack {
                        Image(systemName: "location")
                            .font(.caption)
                        Text(project.displayLocation)
                            .font(.caption)
                    }
                    .foregroundColor(isSelected ? .white.opacity(0.7) : .secondary)
                }
                
                Spacer()
                
                // Selection Indicator
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundColor(isSelected ? .white : .gray)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.orange : Color(.secondarySystemBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.orange : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct SwitchProjectView_Previews: PreviewProvider {
    static var previews: some View {
        SwitchProjectView(user: User(
            id: UUID(),
            email: "user@example.com",
            firstName: "John",
            lastName: "Doe",
            role: .employee
        ))
    }
} 