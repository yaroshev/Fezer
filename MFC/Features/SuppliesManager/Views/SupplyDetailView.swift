import SwiftUI
import CoreImage.CIFilterBuiltins

struct SupplyDetailView: View {
    let tool: Supply
    let onUpdate: () async -> Void
    
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var projectManager = ProjectManager.shared
    @StateObject private var toolService = SupplyTrackingService.shared
    @State private var editedSupply: Supply
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var isRefreshing = false
    @State private var showingProjectPicker = false
    @State private var showingStatusPicker = false
    @State private var pendingProject: Project?
    @State private var pendingStatus: SupplyStatus?
    @State private var assignedUser: User?
    @State private var showingQRCodeViewer = false
    
    init(tool: Supply, onUpdate: @escaping () async -> Void) {
        self.tool = tool
        self.onUpdate = onUpdate
        self._editedSupply = State(initialValue: tool)
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Supply Header Card
                    toolHeaderCard
                    
                    // Status & Assignment Card
                    statusAssignmentCard
                    
                    // Location & Project Card
                    locationProjectCard
                    
                    // Supply Information Card
                    toolInformationCard
                    
                    // Quick Actions Card
                    quickActionsCard
                    
                    Spacer(minLength: 40)
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(editedSupply.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    if isRefreshing {
                        ProgressView()
                            .scaleEffect(0.8)
                    }
                }
            }
        }
        .alert("Change Project", isPresented: $showingProjectPicker) {
            Button("Cancel", role: .cancel) {
                pendingProject = nil
            }
            Button("Confirm") {
                Task {
                    await updateProject()
                }
            }
        } message: {
            if let project = pendingProject {
                Text("Are you sure you want to reassign this tool to \(project.name)?")
            } else {
                Text("Are you sure you want to remove this tool from its current project?")
            }
        }
        .alert("Change Status", isPresented: $showingStatusPicker) {
            Button("Cancel", role: .cancel) {
                pendingStatus = nil
            }
            Button("Confirm") {
                Task {
                    await updateStatus()
                }
            }
        } message: {
            if let status = pendingStatus {
                Text("Are you sure you want to change this tool's status to \(status.displayName)?")
            }
        }
        .alert("Error", isPresented: .constant(errorMessage != nil)) {
            Button("OK") {
                errorMessage = nil
            }
        } message: {
            if let errorMessage = errorMessage {
                Text(errorMessage)
            }
        }
        .onAppear {
            Task {
                await refreshSupplyData()
                await loadAssignedUser()
                await loadProjects()
            }
        }
        .sheet(isPresented: $showingQRCodeViewer) {
            SupplyQRCodeViewerView(tool: editedSupply)
        }
    }
    
    // MARK: - View Components
    
    private var toolHeaderCard: some View {
        VStack(spacing: 16) {
            // QR Code and Basic Info
            HStack(spacing: 20) {
                // QR Code
                VStack(spacing: 8) {
                    Button {
                        showingQRCodeViewer = true
                    } label: {
                        SupplyQRCodeImageView(qrCode: editedSupply.qrCode ?? "TOOL-\(editedSupply.id.uuidString.prefix(8))")
                            .frame(width: 100, height: 100)
                            .background(Color.white)
                            .cornerRadius(12)
                            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    Text(editedSupply.qrCode ?? "TOOL-\(editedSupply.id.uuidString.prefix(8))")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                
                // Supply Basic Info
                VStack(alignment: .leading, spacing: 8) {
                    Text(editedSupply.name)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    if let category = editedSupply.category {
                        Label(category, systemImage: "folder")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    if let serialNumber = editedSupply.serialNumber {
                        Label("S/N: \(serialNumber)", systemImage: "number")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    if editedSupply.purchasePrice != nil {
                        Label(editedSupply.formattedPrice, systemImage: "dollarsign.circle")
                            .font(.subheadline)
                            .foregroundColor(.green)
                            .fontWeight(.medium)
                    }
                }
                
                Spacer()
            }
        }
        .padding(20)
        .background(cardBackground)
        .cornerRadius(16)
    }
    
    private var statusAssignmentCard: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                Label("Status & Assignment", systemImage: "person.crop.circle.badge.checkmark")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            // Status Badge
            HStack {
                Menu {
                    ForEach(SupplyStatus.allCases, id: \.self) { status in
                        Button {
                            pendingStatus = status
                            showingStatusPicker = true
                        } label: {
                            HStack {
                                Text(status.displayName)
                                if editedSupply.status == status {
                                    Spacer()
                                    Image(systemName: "checkmark")
                                }
                                Spacer()
                                Circle()
                                    .fill(statusColor(for: status))
                                    .frame(width: 12, height: 12)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(statusColor(for: editedSupply.status))
                            .frame(width: 12, height: 12)
                        
                        Text(editedSupply.status.displayName)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(statusColor(for: editedSupply.status).opacity(0.1))
                    .cornerRadius(20)
                }
                .buttonStyle(PlainButtonStyle())
                
                Spacer()
            }
            
            // Assignment Info (if checked out)
            if editedSupply.status == .checkedOut {
                Divider()
                
                VStack(spacing: 12) {
                    HStack {
                        Image(systemName: "person.circle.fill")
                            .foregroundColor(.orange)
                            .font(.title2)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Currently assigned to:")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            if let user = assignedUser {
                                Text(user.displayName)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.primary)
                                
                                Text(user.email)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            } else {
                                Text("Loading user info...")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                        }
                        
                        Spacer()
                    }
                }
            }
        }
        .padding(20)
        .background(cardBackground)
        .cornerRadius(16)
    }
    
    private var locationProjectCard: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                Label("Location & Project", systemImage: "location.circle")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            // Project Assignment
            Menu {
                // No Project Option
                Button {
                    pendingProject = nil
                    showingProjectPicker = true
                } label: {
                    HStack {
                        Text("No Project")
                        if editedSupply.projectName == nil {
                            Spacer()
                            Image(systemName: "checkmark")
                        }
                    }
                }
                
                // Divider
                let activeProjects = projectManager.projects.filter { $0.isActive }
                if !activeProjects.isEmpty {
                    Divider()
                    
                    // Active Projects
                    ForEach(activeProjects) { project in
                        Button {
                            print("🔍 Selected project: \(project.name)")
                            pendingProject = project
                            showingProjectPicker = true
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(project.name)
                                    if let location = project.location {
                                        Text(location)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                if editedSupply.projectName == project.name {
                                    Spacer()
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } else {
                    // Debug: Show when no active projects
                    Button("No Active Projects Available") { }
                        .disabled(true)
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "building.2")
                        .foregroundColor(.blue)
                        .font(.title2)
                        .frame(width: 32, height: 32)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(8)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Project")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Text(editedSupply.projectName ?? "No Project Assigned")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        
                        if let location = editedSupply.projectLocation {
                            Text(location)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    Spacer()
                    
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(16)
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(12)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(20)
        .background(cardBackground)
        .cornerRadius(16)
    }
    
    private var toolInformationCard: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                Label("Supply Information", systemImage: "info.circle")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            // Information Grid
            VStack(spacing: 12) {
                SupplyInfoRow(title: "Name", value: editedSupply.name, icon: "tag")
                SupplyInfoRow(title: "Category", value: editedSupply.category ?? "Not specified", icon: "folder")
                SupplyInfoRow(title: "Serial Number", value: editedSupply.serialNumber ?? "Not specified", icon: "number")
                SupplyInfoRow(title: "Purchase Price", value: editedSupply.formattedPrice, icon: "dollarsign.circle")
                SupplyInfoRow(title: "Created", value: formatDate(editedSupply.createdAt), icon: "calendar")
            }
        }
        .padding(20)
        .background(cardBackground)
        .cornerRadius(16)
    }
    
    private var quickActionsCard: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                Label("Quick Actions", systemImage: "bolt.circle")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            // Action Buttons
            VStack(spacing: 12) {
                // Print QR Code
                SupplyActionButton(
                    title: "Print QR Code",
                    subtitle: "Generate printable QR code",
                    icon: "printer",
                    color: .blue
                ) {
                    showingQRCodeViewer = true
                }
                
                // View History
                SupplyActionButton(
                    title: "View Supply History",
                    subtitle: "See checkout/return history",
                    icon: "clock.arrow.circlepath",
                    color: .purple
                ) {
                    // TODO: Implement tool history view
                    print("View history for tool: \(editedSupply.name)")
                }
                
                // Report Issue
                SupplyActionButton(
                    title: "Report Issue",
                    subtitle: "Mark as damaged or lost",
                    icon: "exclamationmark.triangle",
                    color: .red
                ) {
                    // TODO: Implement issue reporting
                    print("Report issue for tool: \(editedSupply.name)")
                }
            }
        }
        .padding(20)
        .background(cardBackground)
        .cornerRadius(16)
    }
    
    // MARK: - Helper Views
    
    private var cardBackground: some View {
        Color(.systemBackground)
    }
    
    // MARK: - Helper Methods
    
    private func loadAssignedUser() async {
        guard let assignedUserId = editedSupply.assignedTo else {
            assignedUser = nil
            return
        }
        
        do {
            let supabase = SupabaseService.shared.supabaseClient
            let query = supabase.from("users")
                .select("id, email, first_name, last_name, role")
                .eq("id", value: assignedUserId.uuidString)
                .single()
            
            let response = try await query.execute()
            
            if let userData = try? JSONDecoder().decode(UserResponse.self, from: response.data) {
                let user = User(
                    id: UUID(uuidString: userData.id) ?? assignedUserId,
                    email: userData.email,
                    firstName: userData.first_name,
                    lastName: userData.last_name,
                    role: User.UserRole(rawValue: userData.role) ?? .employee
                )
                await MainActor.run {
                    self.assignedUser = user
                }
            }
        } catch {
            print("Failed to load assigned user: \(error)")
            await MainActor.run {
                self.assignedUser = nil
            }
        }
    }
    
    private func loadProjects() async {
        print("🔍 SupplyDetailView: Starting loadProjects")
        await projectManager.loadProjects()
        
        // Debug: Print available projects
        await MainActor.run {
            print("🔍 Available projects: \(projectManager.projects.count)")
            for project in projectManager.projects {
                print("  - \(project.name) (Active: \(project.isActive))")
            }
            let activeProjects = projectManager.projects.filter { $0.isActive }
            print("🔍 Active projects: \(activeProjects.count)")
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
    
    private func updateProject() async {
        isSaving = true
        
        do {
            editedSupply.projectId = pendingProject?.id
            editedSupply.projectName = pendingProject?.name
            editedSupply.projectLocation = pendingProject?.location
            
            let updatedSupply = try await SupplyTrackingService.shared.updateSupply(editedSupply)
            await MainActor.run {
                editedSupply = updatedSupply
            }
            await onUpdate()
        } catch {
            errorMessage = "Failed to update project: \(error.localizedDescription)"
        }
        
        pendingProject = nil
        isSaving = false
    }
    
    private func updateStatus() async {
        guard let newStatus = pendingStatus else { return }
        
        isSaving = true
        
        do {
            editedSupply.status = newStatus
            
            let updatedSupply = try await SupplyTrackingService.shared.updateSupply(editedSupply)
            await MainActor.run {
                editedSupply = updatedSupply
            }
            await onUpdate()
            await loadAssignedUser() // Reload user info if status changed
        } catch {
            errorMessage = "Failed to update status: \(error.localizedDescription)"
        }
        
        pendingStatus = nil
        isSaving = false
    }
    
    private func refreshSupplyData() async {
        isRefreshing = true
        
        do {
            if let updatedSupply = try await SupplyTrackingService.shared.fetchSupply(byId: tool.id) {
                await MainActor.run {
                    editedSupply = updatedSupply
                }
            }
        } catch {
            print("Failed to refresh tool data: \(error)")
        }
        
        isRefreshing = false
    }
    
    private func statusColor(for status: SupplyStatus) -> Color {
        switch status {
        case .available:
            return .green
        case .checkedOut:
            return .orange
        case .maintenance:
            return .red
        case .lost:
            return .black
        }
    }
}

// MARK: - Supporting Views

struct SupplyInfoRow: View {
    let title: String
    let value: String
    let icon: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .font(.subheadline)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text(value)
                    .font(.subheadline)
                    .foregroundColor(.primary)
            }
            
            Spacer()
        }
        .padding(.vertical, 4)
    }
}

struct SupplyActionButton: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .foregroundColor(color)
                    .font(.title2)
                    .frame(width: 32, height: 32)
                    .background(color.opacity(0.1))
                    .cornerRadius(8)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground))
            .cornerRadius(12)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Supporting Views

struct SupplyQRCodeImageView: View {
    let qrCode: String
    
    var body: some View {
        if let qrImage = generateQRCode(from: qrCode) {
            Image(uiImage: qrImage)
                .interpolation(.none)
                .resizable()
                .aspectRatio(contentMode: .fit)
        } else {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.systemGray4))
                .overlay(
                    VStack {
                        Image(systemName: "qrcode")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary)
                        Text("QR Code")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                )
        }
    }
    
    private func generateQRCode(from string: String) -> UIImage? {
        let data = string.data(using: String.Encoding.ascii)
        
        if let filter = CIFilter(name: "CIQRCodeGenerator") {
            filter.setValue(data, forKey: "inputMessage")
            let transform = CGAffineTransform(scaleX: 3, y: 3) // Lower scale for display
            
            if let output = filter.outputImage?.transformed(by: transform) {
                let context = CIContext()
                if let cgImage = context.createCGImage(output, from: output.extent) {
                    return UIImage(cgImage: cgImage)
                }
            }
        }
        
        return nil
    }
}

// MARK: - Selection Sheets

struct SupplyProjectSelectionSheet: View {
    @Binding var selectedProject: Project?
    let projects: [Project]
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            List {
                Section("Select Project") {
                    Button {
                        selectedProject = nil
                        onConfirm()
                        dismiss()
                    } label: {
                        HStack {
                            Image(systemName: selectedProject == nil ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(selectedProject == nil ? .blue : .secondary)
                            Text("No Project")
                                .foregroundColor(.primary)
                            Spacer()
                        }
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    ForEach(projects) { project in
                        Button {
                            selectedProject = project
                            onConfirm()
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: selectedProject?.id == project.id ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(selectedProject?.id == project.id ? .blue : .secondary)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(project.name)
                                        .fontWeight(.medium)
                                        .foregroundColor(.primary)
                                    
                                    if let location = project.location {
                                        Text(location)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                
                                Spacer()
                            }
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
            .navigationTitle("Change Project")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct SupplyStatusSelectionSheet: View {
    @Binding var selectedStatus: SupplyStatus?
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            List {
                Section("Select Status") {
                    ForEach(SupplyStatus.allCases, id: \.self) { status in
                        Button {
                            selectedStatus = status
                            onConfirm()
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: selectedStatus == status ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(selectedStatus == status ? .blue : .secondary)
                                
                                Text(status.displayName)
                                    .foregroundColor(.primary)
                                
                                Spacer()
                                
                                Circle()
                                    .fill(statusColor(for: status))
                                    .frame(width: 12, height: 12)
                            }
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
            .navigationTitle("Change Status")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func statusColor(for status: SupplyStatus) -> Color {
        switch status {
        case .available:
            return .green
        case .checkedOut:
            return .orange
        case .maintenance:
            return .red
        case .lost:
            return .black
        }
    }
} 
