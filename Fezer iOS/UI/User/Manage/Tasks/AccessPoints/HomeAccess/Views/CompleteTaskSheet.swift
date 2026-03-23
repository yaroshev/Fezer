import SwiftUI

// MARK: - Complete Task Sheet
struct CompleteTaskSheet: View {
    let task: TaskDetailed
    var onTaskUpdate: (() -> Void)? = nil
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var taskManager = TaskManagerService.shared
    
    @State private var hoursWorked: Double = 0.0
    @State private var logHours = false
    @State private var completionNotes = ""
    @State private var isCompleting = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.green)
                    
                    Text("Complete Task")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text(task.title)
                        .font(.headline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 20)
                
                // Hours Logging Section
                VStack(alignment: .leading, spacing: 16) {
                    Toggle("Log Hours Worked", isOn: $logHours)
                        .font(.headline)
                        .tint(.green)
                    
                    if logHours {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Hours Worked")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            HStack {
                                Slider(value: $hoursWorked, in: 0...24, step: 0.25)
                                
                                Text("\(hoursWorked, specifier: "%.2f")h")
                                    .frame(width: 60, alignment: .trailing)
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            
                            if let estimatedHours = task.estimatedHours {
                                Text("Estimated: \(estimatedHours, specifier: "%.1f") hours")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(16)
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                    }
                }
                
                // Completion Notes Section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Completion Notes (Optional)")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    TextField("Add any notes about task completion...", text: $completionNotes, axis: .vertical)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .lineLimit(3...6)
                }
                
                Spacer()
                
                // Action Buttons
                VStack(spacing: 12) {
                    Button(action: {
                        Task {
                            await completeTask()
                        }
                    }) {
                        HStack {
                            if isCompleting {
                                ProgressView()
                                    .scaleEffect(0.8)
                                    .tint(.white)
                            } else {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.title3)
                            }
                            
                            Text(isCompleting ? "Completing..." : "Complete Task")
                                .font(.headline)
                                .fontWeight(.semibold)
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color.green)
                        .cornerRadius(16)
                    }
                    .disabled(isCompleting)
                    
                    Button("Cancel") {
                        dismiss()
                    }
                    .font(.headline)
                    .foregroundColor(.secondary)
                }
                .padding(.bottom, 20)
            }
            .padding(.horizontal, 20)
            .navigationTitle("Complete Task")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(trailing: Button("Cancel") {
                dismiss()
            })
        }
    }
    
    // MARK: - Helper Methods
    
    private func completeTask() async {
        isCompleting = true
        
        let hoursToLog = logHours ? hoursWorked : nil
        
        let success = await taskManager.completeTask(task, hoursLogged: hoursToLog)
        
        if success && !completionNotes.isEmpty {
            // Add completion notes as a task update
            await addCompletionNotes()
        }
        
        if success {
            onTaskUpdate?()
            dismiss()
        }
        
        isCompleting = false
    }
    
    private func addCompletionNotes() async {
        guard let currentUser = AuthManager.shared.currentUser else { return }
        
        let taskUpdate = FezerTaskUpdate(
            taskId: task.id,
            updatedBy: currentUser.id,
            updateType: .completion,
            content: completionNotes,
            oldValue: nil,
            newValue: nil,
            photoUrl: nil,
            hoursLogged: nil
        )
        
        do {
            let _ = try await TaskService.shared.addTaskUpdate(taskUpdate)
        } catch {
            // Don't fail completion if notes fail to save
            print("Failed to add completion notes: \(error)")
        }
    }
}

// MARK: - Add Comment Sheet
struct AddCommentSheet: View {
    let task: TaskDetailed
    let onCommentAdded: () -> Void
    
    @Environment(\.dismiss) private var dismiss
    @State private var commentText = ""
    @State private var isSubmitting = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Add Comment")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Text("Share an update or note about this task")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                TextField("Enter your comment...", text: $commentText, axis: .vertical)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .lineLimit(4...10)
                
                Spacer()
                
                Button(action: {
                    Task {
                        await addComment()
                    }
                }) {
                    HStack {
                        if isSubmitting {
                            ProgressView()
                                .scaleEffect(0.8)
                                .tint(.white)
                        } else {
                            Image(systemName: "plus.message.fill")
                                .font(.title3)
                        }
                        
                        Text(isSubmitting ? "Adding..." : "Add Comment")
                            .font(.headline)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(commentText.isEmpty ? Color.gray : Color.blue)
                    .cornerRadius(16)
                }
                .disabled(commentText.isEmpty || isSubmitting)
            }
            .padding(20)
            .navigationTitle("Add Comment")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(
                leading: Button("Cancel") { dismiss() }
            )
        }
    }
    
    private func addComment() async {
        guard let currentUser = AuthManager.shared.currentUser else { return }
        
        isSubmitting = true
        
        let taskUpdate = FezerTaskUpdate(
            taskId: task.id,
            updatedBy: currentUser.id,
            updateType: .comment,
            content: commentText,
            oldValue: nil,
            newValue: nil,
            photoUrl: nil,
            hoursLogged: nil
        )
        
        do {
            let _ = try await TaskService.shared.addTaskUpdate(taskUpdate)
            onCommentAdded()
            dismiss()
        } catch {
            // Handle error - could show alert
            print("Failed to add comment: \(error)")
        }
        
        isSubmitting = false
    }
}

// MARK: - Edit Task Sheet
struct EditTaskSheet: View {
    let task: TaskDetailed
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var taskManager = TaskManagerService.shared
    
    @State private var title: String
    @State private var description: String
    @State private var priority: FezerTaskPriority
    @State private var startDate: Date
    @State private var hasStartDate: Bool
    @State private var dueDate: Date
    @State private var hasDueDate: Bool
    @State private var location: String
    @State private var estimatedHours: Double
    @State private var isUpdating = false
    /// When the task had no server start, only the first time "Set start date" is turned on do we snap to `Date()` so toggling off/on does not discard a user-chosen value.
    @State private var didApplyOptionalStartDefault = false
    
    init(task: TaskDetailed) {
        self.task = task
        _title = State(initialValue: task.title)
        _description = State(initialValue: task.description ?? "")
        _priority = State(initialValue: task.priority)
        _startDate = State(initialValue: task.startDate ?? Date())
        _hasStartDate = State(initialValue: task.startDate != nil)
        _dueDate = State(initialValue: task.dueDate ?? Date().addingTimeInterval(86400))
        _hasDueDate = State(initialValue: task.dueDate != nil)
        _location = State(initialValue: task.location ?? "")
        _estimatedHours = State(initialValue: task.estimatedHours ?? 1.0)
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Basic Info
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Basic Information")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Title")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            TextField("Task title", text: $title)
                                .textFieldStyle(RoundedBorderTextFieldStyle())
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Description")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            TextField("Task description", text: $description, axis: .vertical)
                                .textFieldStyle(RoundedBorderTextFieldStyle())
                                .lineLimit(3...6)
                        }
                    }
                    
                    // Details
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Details")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Priority")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            Picker("Priority", selection: $priority) {
                                ForEach(FezerTaskPriority.allCases, id: \.self) { priority in
                                    Text(priority.displayName)
                                        .tag(priority)
                                }
                            }
                            .pickerStyle(SegmentedPickerStyle())
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Location")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            TextField("Location on site", text: $location)
                                .textFieldStyle(RoundedBorderTextFieldStyle())
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Estimated Hours")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            HStack {
                                Slider(value: $estimatedHours, in: 0.5...24, step: 0.5)
                                
                                Text("\(estimatedHours, specifier: "%.1f")h")
                                    .frame(width: 50, alignment: .trailing)
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    
                    // Schedule — start (left) and due (right) when both enabled
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Schedule")
                            .font(.headline)
                            .fontWeight(.semibold)

                        Toggle("Set start date", isOn: $hasStartDate)
                            .font(.subheadline)
                            .fontWeight(.medium)
                        Toggle("Set due date", isOn: $hasDueDate)
                            .font(.subheadline)
                            .fontWeight(.medium)

                        if hasStartDate && hasDueDate {
                            HStack(alignment: .top, spacing: 12) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Start")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    DatePicker("", selection: $startDate, displayedComponents: [.date, .hourAndMinute])
                                        .labelsHidden()
                                        .font(.subheadline)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)

                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Due")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    DatePicker("", selection: $dueDate, displayedComponents: [.date, .hourAndMinute])
                                        .labelsHidden()
                                        .font(.subheadline)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        } else if hasStartDate {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Start date")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                DatePicker("Start", selection: $startDate, displayedComponents: [.date, .hourAndMinute])
                                    .font(.subheadline)
                            }
                        } else if hasDueDate {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Due date")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                DatePicker("Due", selection: $dueDate, displayedComponents: [.date, .hourAndMinute])
                                    .font(.subheadline)
                            }
                        }
                    }
                    
                    Spacer(minLength: 100)
                }
                .padding(20)
            }
            .navigationTitle("Edit Task")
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
                            await updateTask()
                        }
                    }
                    .disabled(title.isEmpty || isUpdating)
                }
            }
            .onChange(of: hasStartDate) { _, isOn in
                guard isOn, task.startDate == nil, !didApplyOptionalStartDefault else { return }
                startDate = Date()
                didApplyOptionalStartDefault = true
            }
        }
    }
    
    private func updateTask() async {
        isUpdating = true
        
        // Create updated task
        var updatedTask = task
        updatedTask.title = title
        updatedTask.description = description.isEmpty ? nil : description
        updatedTask.priority = priority
        updatedTask.startDate = hasStartDate ? startDate : nil
        updatedTask.dueDate = hasDueDate ? dueDate : nil
        updatedTask.location = location.isEmpty ? nil : location
        updatedTask.estimatedHours = estimatedHours
        if hasStartDate, updatedTask.status != .completed, updatedTask.status != .cancelled {
            updatedTask.status = startDate > Date() ? .upcoming : .active
        }

        let success = await taskManager.updateTask(updatedTask)
        
        if success {
            dismiss()
        }
        
        isUpdating = false
    }
}

// MARK: - Preview
struct CompleteTaskSheet_Previews: PreviewProvider {
    static var previews: some View {
        let sampleTask = TaskDetailed(
            id: UUID(),
            title: "Install Foundation Forms",
            description: "Set up forms for concrete foundation pour",
            categoryId: nil,
            projectId: nil,
            parentTaskId: nil,
            priority: .high,
                                    status: .active,
            assignedTo: UUID(),
            createdBy: UUID(),
            startDate: nil,
            dueDate: Date(),
            completedAt: nil,
            estimatedHours: 8.0,
            actualHours: nil,
            location: nil,
            safetyRequirements: nil,
            materialsNeeded: nil,
            dependencies: nil,
            createdAt: Date(),
            updatedAt: nil,
            isActive: true,
            categoryName: nil,
            categoryColor: nil,
            categoryIcon: nil,
            projectName: nil,
            assignedFullName: nil,
            creatorFullName: nil
        )
        
        CompleteTaskSheet(task: sampleTask)
    }
} 