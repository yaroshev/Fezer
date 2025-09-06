import SwiftUI

// MARK: - Position Card Component
struct PositionCard: View {
    let positionWithUsers: PositionWithUsers
    let currentUser: User
    let onUpdate: () async -> Void
    
    @State private var showingAssignUsers = false
    @State private var showingEditPosition = false
    @State private var showingDeleteConfirmation = false
    @StateObject private var positionService = PositionManagementService.shared
    
    private var position: Position { positionWithUsers.position }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(position.title)
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        if let department = position.department {
                            Text("• \(department)")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        Menu {
                            Button {
                                showingAssignUsers = true
                            } label: {
                                Label("Assign Users", systemImage: "person.badge.plus")
                            }
                            
                            Button {
                                showingEditPosition = true
                            } label: {
                                Label("Edit Position", systemImage: "pencil")
                            }
                            
                            Divider()
                            
                            Button(role: .destructive) {
                                showingDeleteConfirmation = true
                            } label: {
                                Label("Delete Position", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(.secondary)
                                .padding(8)
                                .background(Color(.systemGray5))
                                .clipShape(Circle())
                        }
                    }
                    
                    HStack {
                        LevelBadge(level: position.level)
                        
                        if positionWithUsers.userCount > 0 {
                            Text("\(positionWithUsers.userCount) user\(positionWithUsers.userCount == 1 ? "" : "s")")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            
            // Description
            if let description = position.description, !description.isEmpty {
                Text(description)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .lineLimit(3)
            }
            
            // Assigned Users
            if !positionWithUsers.assignedUsers.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Assigned Users:")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                        ForEach(positionWithUsers.assignedUsers.prefix(6), id: \.id) { user in
                            UserChip(user: user)
                        }
                        
                        if positionWithUsers.assignedUsers.count > 6 {
                            Text("+\(positionWithUsers.assignedUsers.count - 6) more")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color(.systemGray5))
                                .cornerRadius(4)
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        .confirmationDialog("Delete Position", isPresented: $showingDeleteConfirmation) {
            Button("Delete", role: .destructive) {
                Task {
                    await deletePosition()
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Are you sure you want to delete '\(position.title)'? This action cannot be undone.")
        }
        .sheet(isPresented: $showingAssignUsers) {
            AssignUsersToPositionSheet(
                position: position,
                currentUser: currentUser,
                assignedUsers: positionWithUsers.assignedUsers,
                onUpdate: onUpdate
            )
        }
        .sheet(isPresented: $showingEditPosition) {
            EditPositionSheet(
                position: position,
                currentUser: currentUser,
                onUpdate: onUpdate
            )
        }
    }
    
    private func deletePosition() async {
        do {
            try await positionService.deletePosition(positionId: position.id)
            await onUpdate()
        } catch {
            print("Failed to delete position: \(error)")
        }
    }
}

// MARK: - Level Badge Component
struct LevelBadge: View {
    let level: Position.PositionLevel
    
    var body: some View {
        Text(level.displayName)
            .font(.caption)
            .fontWeight(.medium)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(levelColor.opacity(0.12))
            .foregroundColor(levelColor)
            .cornerRadius(4)
    }
    
    private var levelColor: Color {
        switch level {
        case .entry:
            return .green
        case .mid:
            return .blue
        case .senior:
            return .orange
        case .executive:
            return .purple
        }
    }
}

// MARK: - User Chip Component
struct UserChip: View {
    let user: User
    
    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(Color.blue.opacity(0.2))
                .frame(width: 16, height: 16)
                .overlay(
                    Text(String(user.displayName.prefix(1).uppercased()))
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.blue)
                )
            
            Text(user.displayName)
                .font(.caption)
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
}

// MARK: - Create Position Sheet
struct CreatePositionSheet: View {
    let currentUser: User
    let onPositionCreated: () async -> Void
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var positionService = PositionManagementService.shared
    
    @State private var title = ""
    @State private var description = ""
    @State private var department = ""
    @State private var selectedLevel: Position.PositionLevel = .mid
    @State private var isCreating = false
    @State private var errorMessage: String?
    
    private var isValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Basic Information
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Basic Information")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        VStack(spacing: 12) {
                            FormField(title: "Position Title", text: $title, placeholder: "e.g. Senior Developer")
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Description")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.secondary)
                                
                                TextEditor(text: $description)
                                    .frame(minHeight: 80)
                                    .padding(8)
                                    .background(Color(.systemGray6))
                                    .cornerRadius(8)
                            }
                        }
                    }
                    
                    // Department & Level
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Organization")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        VStack(spacing: 12) {
                            FormField(title: "Department", text: $department, placeholder: "e.g. Engineering")
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Level")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.secondary)
                                
                                Picker("Level", selection: $selectedLevel) {
                                    ForEach(Position.PositionLevel.allCases, id: \.self) { level in
                                        Text(level.displayName).tag(level)
                                    }
                                }
                                .pickerStyle(SegmentedPickerStyle())
                            }
                        }
                    }
                }
                .padding(20)
            }
            .navigationTitle("Create Position")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Create") {
                        Task {
                            await createPosition()
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(!isValid || isCreating)
                }
            }
        }
        .alert("Error", isPresented: Binding<Bool>(
            get: { errorMessage != nil },
            set: { _ in errorMessage = nil }
        )) {
            Button("OK") { }
        } message: {
            Text(errorMessage ?? "")
        }
    }
    
    private func createPosition() async {
        isCreating = true
        defer { isCreating = false }
        
        do {
            _ = try await positionService.createPosition(
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                description: description.isEmpty ? nil : description.trimmingCharacters(in: .whitespacesAndNewlines),
                department: department.isEmpty ? nil : department.trimmingCharacters(in: .whitespacesAndNewlines),
                level: selectedLevel,
                createdBy: currentUser.id
            )
            
            await onPositionCreated()
            
            await MainActor.run {
                dismiss()
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to create position: \(error.localizedDescription)"
            }
        }
    }
}

// FormField is already defined in UnifiedToolAdditionView.swift - reusing that component

// MARK: - Assign Users to Position Sheet
struct AssignUsersToPositionSheet: View {
    let position: Position
    let currentUser: User
    let assignedUsers: [User]
    let onUpdate: () async -> Void
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var userManagementService = UserManagementService.shared
    @StateObject private var positionService = PositionManagementService.shared
    
    @State private var allUsers: [User] = []
    @State private var selectedUsers: Set<UUID> = []
    @State private var isLoading = false
    @State private var isSaving = false
    @State private var errorMessage: String?
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if isLoading {
                    ProgressView("Loading users...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(allUsers, id: \.id) { user in
                            UserSelectionRow(
                                user: user,
                                isSelected: selectedUsers.contains(user.id),
                                isCurrentlyAssigned: assignedUsers.contains { $0.id == user.id }
                            ) {
                                if selectedUsers.contains(user.id) {
                                    selectedUsers.remove(user.id)
                                } else {
                                    selectedUsers.insert(user.id)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Assign to \(position.title)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        Task {
                            await saveAssignments()
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(isSaving)
                }
            }
            .task {
                await loadUsers()
            }
        }
        .alert("Error", isPresented: Binding<Bool>(
            get: { errorMessage != nil },
            set: { _ in errorMessage = nil }
        )) {
            Button("OK") { }
        } message: {
            Text(errorMessage ?? "")
        }
    }
    
    private func loadUsers() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            let users = try await userManagementService.fetchAllUsers()
            await MainActor.run {
                allUsers = users
                selectedUsers = Set(assignedUsers.map { $0.id })
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to load users: \(error.localizedDescription)"
            }
        }
    }
    
    private func saveAssignments() async {
        isSaving = true
        defer { isSaving = false }
        
        do {
            let currentlyAssignedIds = Set(assignedUsers.map { $0.id })
            
            // Users to assign (selected but not currently assigned)
            let usersToAssign = selectedUsers.subtracting(currentlyAssignedIds)
            
            // Users to unassign (currently assigned but not selected)
            let usersToUnassign = currentlyAssignedIds.subtracting(selectedUsers)
            
            // Assign new users
            for userId in usersToAssign {
                try await positionService.assignUserToPosition(
                    userId: userId,
                    positionId: position.id,
                    assignedBy: currentUser.id
                )
            }
            
            // Unassign removed users
            for userId in usersToUnassign {
                try await positionService.removeUserFromPosition(
                    userId: userId,
                    positionId: position.id
                )
            }
            
            await onUpdate()
            
            await MainActor.run {
                dismiss()
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to save assignments: \(error.localizedDescription)"
            }
        }
    }
}

// MARK: - User Selection Row
struct UserSelectionRow: View {
    let user: User
    let isSelected: Bool
    let isCurrentlyAssigned: Bool
    let onToggle: () -> Void
    
    var body: some View {
        HStack {
            Circle()
                .fill(Color.blue.opacity(0.2))
                .frame(width: 32, height: 32)
                .overlay(
                    Text(String(user.displayName.prefix(1).uppercased()))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.blue)
                )
            
            VStack(alignment: .leading, spacing: 2) {
                Text(user.displayName)
                    .font(.headline)
                
                Text(user.email)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                if isCurrentlyAssigned {
                    Text("Currently Assigned")
                        .font(.caption)
                        .foregroundColor(.blue)
                }
            }
            
            Spacer()
            
            Button(action: onToggle) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundColor(isSelected ? .blue : .secondary)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            onToggle()
        }
    }
}

// MARK: - Edit Position Sheet
struct EditPositionSheet: View {
    let position: Position
    let currentUser: User
    let onUpdate: () async -> Void
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var positionService = PositionManagementService.shared
    
    @State private var title: String
    @State private var description: String
    @State private var department: String
    @State private var selectedLevel: Position.PositionLevel
    @State private var isUpdating = false
    @State private var errorMessage: String?
    
    init(position: Position, currentUser: User, onUpdate: @escaping () async -> Void) {
        self.position = position
        self.currentUser = currentUser
        self.onUpdate = onUpdate
        
        // Initialize state
        _title = State(initialValue: position.title)
        _description = State(initialValue: position.description ?? "")
        _department = State(initialValue: position.department ?? "")
        _selectedLevel = State(initialValue: position.level)
    }
    
    private var hasChanges: Bool {
        title != position.title ||
        description != (position.description ?? "") ||
        department != (position.department ?? "") ||
        selectedLevel != position.level
    }
    
    private var isValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Basic Information
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Basic Information")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        VStack(spacing: 12) {
                            FormField(title: "Position Title", text: $title, placeholder: "e.g. Senior Developer")
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Description")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.secondary)
                                
                                TextEditor(text: $description)
                                    .frame(minHeight: 80)
                                    .padding(8)
                                    .background(Color(.systemGray6))
                                    .cornerRadius(8)
                            }
                        }
                    }
                    
                    // Department & Level
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Organization")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        VStack(spacing: 12) {
                            FormField(title: "Department", text: $department, placeholder: "e.g. Engineering")
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Level")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.secondary)
                                
                                Picker("Level", selection: $selectedLevel) {
                                    ForEach(Position.PositionLevel.allCases, id: \.self) { level in
                                        Text(level.displayName).tag(level)
                                    }
                                }
                                .pickerStyle(SegmentedPickerStyle())
                            }
                        }
                    }
                }
                .padding(20)
            }
            .navigationTitle("Edit Position")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        Task {
                            await updatePosition()
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(!isValid || !hasChanges || isUpdating)
                }
            }
        }
        .alert("Error", isPresented: Binding<Bool>(
            get: { errorMessage != nil },
            set: { _ in errorMessage = nil }
        )) {
            Button("OK") { }
        } message: {
            Text(errorMessage ?? "")
        }
    }
    
    private func updatePosition() async {
        isUpdating = true
        defer { isUpdating = false }
        
        do {
            try await positionService.updatePosition(
                positionId: position.id,
                title: title.trimmingCharacters(in: .whitespacesAndNewlines) != position.title ? title.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
                description: description.trimmingCharacters(in: .whitespacesAndNewlines) != (position.description ?? "") ? description.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
                department: department.trimmingCharacters(in: .whitespacesAndNewlines) != (position.department ?? "") ? department.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
                level: selectedLevel != position.level ? selectedLevel : nil
            )
            
            await onUpdate()
            
            await MainActor.run {
                dismiss()
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to update position: \(error.localizedDescription)"
            }
        }
    }
}
