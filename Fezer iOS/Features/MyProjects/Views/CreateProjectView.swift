import SwiftUI

struct CreateProjectView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var projectManager = ProjectManager.shared
    @StateObject private var userManager = UserManagementService.shared
    
    @State private var name = ""
    @State private var description = ""
    @State private var location = ""
    @State private var assignedManager: User?
    @State private var availableManagers: [User] = []
    @State private var isActive = true
    @State private var isSaving = false
    @State private var isLoadingManagers = false
    
    private var isFormValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.blue)
                        
                        Text("Create New Project")
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        Text("Add a new project to organize your work")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 20)
                    
                    // Form
                    VStack(spacing: 20) {
                        // Project Name
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Project Name", systemImage: "building.2")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            TextField("Enter project name", text: $name)
                                .textFieldStyle(CustomTextFieldStyle())
                                .autocapitalization(.words)
                        }
                        
                        // Location
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Location", systemImage: "location")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            TextField("Enter location (optional)", text: $location)
                                .textFieldStyle(CustomTextFieldStyle())
                                .autocapitalization(.words)
                        }
                        
                        // Description
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Description", systemImage: "text.alignleft")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            TextField("Enter description (optional)", text: $description, axis: .vertical)
                                .textFieldStyle(CustomTextFieldStyle())
                                .lineLimit(3...6)
                                .autocapitalization(.sentences)
                        }
                        
                        // Assigned Manager
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Project Manager", systemImage: "person.badge.key")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            if isLoadingManagers {
                                HStack {
                                    ProgressView()
                                        .scaleEffect(0.8)
                                    Text("Loading managers...")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .background(Color(.systemGray6))
                                .cornerRadius(12)
                            } else {
                                Menu {
                                    Button("No Manager Assigned") {
                                        assignedManager = nil
                                    }
                                    
                                    ForEach(availableManagers) { manager in
                                        Button(manager.displayName) {
                                            assignedManager = manager
                                        }
                                    }
                                } label: {
                                    HStack {
                                        if let manager = assignedManager {
                                            HStack(spacing: 8) {
                                                Circle()
                                                    .fill(Color.blue)
                                                    .frame(width: 24, height: 24)
                                                    .overlay(
                                                        Text(String(manager.displayName.prefix(1)))
                                                            .font(.caption)
                                                            .fontWeight(.semibold)
                                                            .foregroundColor(.white)
                                                    )
                                                
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text(manager.displayName)
                                                        .font(.subheadline)
                                                        .fontWeight(.medium)
                                                        .foregroundColor(.primary)
                                                    
                                                    Text(manager.role.displayName)
                                                        .font(.caption)
                                                        .foregroundColor(.secondary)
                                                }
                                            }
                                        } else {
                                            Text("Select manager (optional)")
                                                .font(.subheadline)
                                                .foregroundColor(.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.down")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)
                                    .background(Color(.systemGray6))
                                    .cornerRadius(12)
                                }
                            }
                        }
                        
                        // Status Toggle
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Status", systemImage: "power")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            Toggle("Active Project", isOn: $isActive)
                                .toggleStyle(SwitchToggleStyle(tint: .blue))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .background(Color(.systemGray6))
                                .cornerRadius(12)
                        }
                    }
                    
                    Spacer(minLength: 40)
                }
                .padding(.horizontal, 20)
            }
            .navigationTitle("New Project")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task {
                            await createProject()
                        }
                    } label: {
                        if isSaving {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else {
                            Text("Create")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(!isFormValid || isSaving)
                }
            }
            .alert("Error", isPresented: $projectManager.showingError) {
                Button("OK") {
                    projectManager.clearError()
                }
            } message: {
                Text(projectManager.errorMessage ?? "Failed to create project")
            }
            .task {
                await loadManagers()
            }
        }
    }
    
    // MARK: - Load Managers
    private func loadManagers() async {
        isLoadingManagers = true
        
        do {
            let allUsers = try await userManager.fetchAllUsers()
            // Filter for admins, developers, and employees who could be managers
            availableManagers = allUsers.filter { user in
                user.role == .admin || user.role == .developer || user.role == .employee
            }
        } catch {
            print("Failed to load managers: \(error)")
            availableManagers = []
        }
        
        isLoadingManagers = false
    }
    
    // MARK: - Create Project
    private func createProject() async {
        isSaving = true
        
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedLocation = location.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
        
        let project = Project(
            name: trimmedName,
            description: trimmedDescription.isEmpty ? nil : trimmedDescription,
            location: trimmedLocation.isEmpty ? nil : trimmedLocation,
            assignedManagerId: assignedManager?.id,
            isActive: isActive
        )
        
        let success = await projectManager.createProject(project)
        
        isSaving = false
        
        if success {
            dismiss()
        }
    }
}

// MARK: - Custom Text Field Style
struct CustomTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color(.systemGray6))
            .cornerRadius(12)
            .font(.body)
    }
}

#Preview {
    CreateProjectView()
} 