import SwiftUI

struct EditProjectSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var projectManager = ProjectManager.shared
    @StateObject private var userManager = UserManagementService.shared
    
    let project: Project
    
    @State private var name: String = ""
    @State private var description: String = ""
    @State private var location: String = ""
    @State private var assignedManager: User?
    @State private var availableManagers: [User] = []
    @State private var selectedCompany: Company?
    @State private var availableCompanies: [Company] = []
    @State private var isActive: Bool = true
    @State private var isSaving: Bool = false
    @State private var isLoadingManagers: Bool = false
    @State private var isLoadingCompanies: Bool = false
    
    private var isFormValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    // MARK: - Init
    init(project: Project) {
        self.project = project
        // _state variables will be set in onAppear to ensure @State initialised properly
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 8) {
                        Image(systemName: "pencil.circle.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.purple)
                        
                        Text("Edit Project")
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        Text("Update your project details below")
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
                        
                        // Company
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Company", systemImage: "building.2")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            if isLoadingCompanies {
                                HStack {
                                    ProgressView()
                                        .scaleEffect(0.8)
                                    Text("Loading companies...")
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
                                    Button("No Company") {
                                        selectedCompany = nil
                                    }
                                    ForEach(availableCompanies) { company in
                                        Button(company.name) {
                                            selectedCompany = company
                                        }
                                    }
                                } label: {
                                    HStack {
                                        if let company = selectedCompany {
                                            Text(company.name)
                                                .font(.subheadline)
                                                .fontWeight(.medium)
                                                .foregroundColor(.primary)
                                        } else {
                                            Text("Select company (optional)")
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
            .navigationTitle("Edit Project")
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
                            await saveChanges()
                        }
                    } label: {
                        if isSaving {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else {
                            Text("Save")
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
                Text(projectManager.errorMessage ?? "Failed to update project")
            }
            .task {
                await loadManagers()
                await loadCompanies()
            }
            .onAppear {
                populateFields()
            }
        }
    }
    
    // MARK: - Populate existing data
    private func populateFields() {
        name = project.name
        description = project.description ?? ""
        location = project.location ?? ""
        isActive = project.isActive
        // assignedManager and selectedCompany will be resolved after load
    }
    
    // MARK: - Load Managers
    private func loadManagers() async {
        isLoadingManagers = true
        do {
            let allUsers = try await userManager.fetchAllUsers()
            availableManagers = allUsers.filter { user in
                user.role == .developer || user.role == .user
            }
            if let managerId = project.assignedManagerId {
                assignedManager = availableManagers.first(where: { $0.id == managerId })
            }
        } catch {
            print("Failed to load managers: \(error)")
            availableManagers = []
        }
        isLoadingManagers = false
    }
    
    // MARK: - Load Companies
    private func loadCompanies() async {
        isLoadingCompanies = true
        do {
            availableCompanies = try await CompanySupabaseService.shared.fetchCompanies()
            if let companyId = project.companyId {
                selectedCompany = availableCompanies.first(where: { $0.id == companyId })
            }
        } catch {
            print("Failed to load companies: \(error)")
            availableCompanies = []
        }
        isLoadingCompanies = false
    }
    
    // MARK: - Save Changes
    private func saveChanges() async {
        isSaving = true
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedLocation = location.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
        
        var updatedProject = project
        updatedProject.name = trimmedName
        updatedProject.location = trimmedLocation.isEmpty ? nil : trimmedLocation
        updatedProject.description = trimmedDescription.isEmpty ? nil : trimmedDescription
        updatedProject.assignedManagerId = assignedManager?.id
        updatedProject.companyId = selectedCompany?.id
        updatedProject.isActive = isActive
        updatedProject.updatedAt = Date()
        
        let success = await projectManager.updateProject(updatedProject)
        isSaving = false
        if success {
            dismiss()
        }
    }
}

#Preview {
    EditProjectSheet(project: Project(name: "Sample Project", description: "Demo", location: "", isActive: true))
} 