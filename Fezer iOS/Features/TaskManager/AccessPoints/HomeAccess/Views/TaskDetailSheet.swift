import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

// MARK: - Task Detail Sheet
// Component: Task Detail Sheet
// This sheet shows comprehensive task details including checklist, updates, and actions
// Used from both Home and Project access points

// MARK: - Home Access: Task Detail Sheet Component
/// Individual task details view for the home access point
/// Contains ONLY task detail code
struct TaskDetailSheet: View {
    let task: TaskDetailed
    var onTaskUpdate: (() -> Void)? = nil
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = TaskDetailViewModel()
    @State private var showingCompleteSheet = false
    @State private var showingIssueSheet = false
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var showDocumentPicker = false
    @State private var isInfoCardExpanded = true
    
    var body: some View {
        NavigationView {
            GeometryReader { geometry in
                VStack(spacing: 0) {
                    // Collapsible enhanced task info card
                    VStack(spacing: 0) {
                        // Always visible header
                        taskHeaderBar
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
                            .background(Color(.systemBackground))
                            .onTapGesture {
                                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                                    isInfoCardExpanded.toggle()
                                }
                            }
                        
                        // Collapsible content
                        if isInfoCardExpanded {
                            enhancedTaskInfoCard
                                .padding(.horizontal, 20)
                                .transition(.asymmetric(
                                    insertion: .opacity.combined(with: .move(edge: .top)),
                                    removal: .opacity.combined(with: .move(edge: .top))
                                ))
                        }
                    }
                    .background(Color(.systemBackground))
                    .shadow(color: .black.opacity(0.08), radius: 6, x: 0, y: 3)

                    Divider()
                        .background(Color(.systemGray4))

                    // Scrollable activity feed
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            if viewModel.isLoading {
                                loadingView
                            } else {
                                taskUpdatesSection
                                    .padding(.top, 12)
                            }
                        }
                        .padding(.bottom, 40)
                    }
                    .refreshable {
                        await viewModel.loadTaskData(for: task)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Task Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .onAppear {
                Task {
                    await viewModel.loadTaskData(for: task)
                }
            }
            .sheet(isPresented: $showingCompleteSheet) {
                CompleteTaskSheet(task: task, onTaskUpdate: onTaskUpdate)
            }
            .sheet(isPresented: $showingIssueSheet) {
                FlagIssueSheet(task: task)
            }
            .alert("Error", isPresented: .constant(viewModel.errorMessage != nil)) {
                Button("OK") {
                    viewModel.clearError()
                }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            // Static comment input pinned to bottom
            .safeAreaInset(edge: .bottom) {
                inlineCommentInput
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .background(Color(.systemBackground).ignoresSafeArea())
            }
        }
    }
    
    // MARK: - Task Header Bar (Always Visible)
    
    private var taskHeaderBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                
                if let assignee = task.assignedFullName {
                    Text("Assigned to \(assignee)")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            
            Spacer()
            
            HStack(spacing: 8) {
                TaskStatusBadge(status: task.status)
                PriorityBadge(priority: task.priority)
                
                Image(systemName: isInfoCardExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.blue)
                    .animation(.spring(response: 0.6, dampingFraction: 0.8), value: isInfoCardExpanded)
            }
        }
    }
    
    // MARK: - Enhanced Task Info Card
    
    private var enhancedTaskInfoCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Task description
            if let description = task.description, !description.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Description")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                    
                    Text(description)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            
            // Task details grid
            taskDetailsGrid
            
            // Manager Files Section (if any)
            if !viewModel.taskAttachments.isEmpty {
                managerFilesSection
            }
            
            // Checklist Section (if any)
            if !viewModel.checklistItems.isEmpty {
                checklistSection
            }
        }
        .padding(.vertical, 16)
        .animation(.spring(response: 0.6, dampingFraction: 0.8), value: isInfoCardExpanded)
    }
    
    private var taskDetailsGrid: some View {
        LazyVGrid(columns: [
            GridItem(.flexible(), alignment: .leading),
            GridItem(.flexible(), alignment: .leading)
        ], spacing: 16) {
            
            // Creator info
            if let creator = task.creatorFullName {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Created by", systemImage: "person.badge.plus.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.green)
                    
                    Text(creator)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                }
            }
            
            // Due date
            if let dueDate = task.dueDate {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Due date", systemImage: task.isOverdue ? "clock.badge.exclamationmark.fill" : "clock.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(task.isOverdue ? .red : .orange)
                    
                    Text(viewModel.formattedDate(dueDate))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(task.isOverdue ? .red : .primary)
                }
            }
            
            // Category
            if let categoryName = task.categoryName {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Category", systemImage: task.categoryIcon ?? "folder.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.blue)
                    
                    Text(categoryName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                }
            }
            
            // Project
            if let projectName = task.projectName {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Project", systemImage: "building.2.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.purple)
                    
                    Text(projectName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                }
            }
            
            // Location
            if let location = task.location, !location.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Location", systemImage: "mappin.circle.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.red)
                    
                    Text(location)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                }
            }
            
            // Created date
            VStack(alignment: .leading, spacing: 6) {
                Label("Created", systemImage: "calendar.badge.plus")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.gray)
                
                Text(viewModel.formattedDate(task.createdAt))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.primary)
            }
        }
        .padding(.vertical, 8)
    }
    
    private var managerFilesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.orange)
                
                Text("Manager Files")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                
                Spacer()
                
                Text("\(viewModel.taskAttachments.count)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.orange)
                    )
            }
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(viewModel.taskAttachments) { attachment in
                        enhancedFileAttachmentCard(attachment)
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 8)
            }
        }
    }
    
    private func enhancedFileAttachmentCard(_ attachment: TaskAttachment) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Image preview or file icon
            Group {
                if attachment.fileType.lowercased().contains("image") {
                    AsyncImage(url: viewModel.getAttachmentURL(attachment)) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        ZStack {
                            Rectangle()
                                .fill(Color(.systemGray6))
                            
                            ProgressView()
                                .scaleEffect(0.8)
                        }
                    }
                    .frame(height: 100)
                    .clipped()
                } else {
                    ZStack {
                        Rectangle()
                            .fill(fileIconColor(for: attachment.fileType).opacity(0.1))
                        
                        VStack(spacing: 8) {
                            Image(systemName: fileIcon(for: attachment.fileType))
                                .font(.system(size: 32))
                                .foregroundColor(fileIconColor(for: attachment.fileType))
                            
                            Text(attachment.fileType.uppercased())
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(fileIconColor(for: attachment.fileType))
                        }
                    }
                    .frame(height: 100)
                }
            }
            
            // File info
            VStack(alignment: .leading, spacing: 4) {
                Text(attachment.fileName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                
                HStack {
                    Text(attachment.displayFileSize)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Button(action: {
                        viewModel.downloadAttachment(attachment)
                    }) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 16))
                            .foregroundColor(.blue)
                    }
                }
            }
            .padding(8)
            .background(Color(.systemBackground))
        }
        .frame(width: 160)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
        .onTapGesture {
            viewModel.downloadAttachment(attachment)
        }
    }
    
    private func fileIcon(for fileType: String) -> String {
        switch fileType.lowercased() {
        case let type where type.contains("image"):
            return "photo.fill"
        case let type where type.contains("pdf"):
            return "doc.fill"
        case let type where type.contains("video"):
            return "video.fill"
        case let type where type.contains("audio"):
            return "music.note"
        case let type where type.contains("zip"), let type where type.contains("archive"):
            return "archivebox.fill"
        case let type where type.contains("text"):
            return "doc.text.fill"
        default:
            return "doc.fill"
        }
    }
    
    private func fileIconColor(for fileType: String) -> Color {
        switch fileType.lowercased() {
        case let type where type.contains("image"):
            return .green
        case let type where type.contains("pdf"):
            return .red
        case let type where type.contains("video"):
            return .purple
        case let type where type.contains("audio"):
            return .orange
        case let type where type.contains("zip"), let type where type.contains("archive"):
            return .brown
        case let type where type.contains("text"):
            return .blue
        default:
            return .gray
        }
    }
    
    private var checklistSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "checklist")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.green)
                
                Text("Checklist")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                
                Spacer()
                
                let completedCount = viewModel.checklistItems.filter { $0.isCompleted }.count
                let totalCount = viewModel.checklistItems.count
                
                HStack(spacing: 4) {
                    Text("\(completedCount)/\(totalCount)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white)
                    
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.green)
                )
            }
            
            VStack(alignment: .leading, spacing: 8) {
                ForEach(viewModel.checklistItems, id: \.id) { item in
                    enhancedChecklistItemRow(item)
                }
            }
        }
    }
    
    private func enhancedChecklistItemRow(_ item: TaskChecklistItem) -> some View {
        HStack(spacing: 12) {
            Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20))
                .foregroundColor(item.isCompleted ? .green : .gray)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(item.itemText)
                    .font(.system(size: 14, weight: .medium))
                    .strikethrough(item.isCompleted)
                    .foregroundColor(item.isCompleted ? .secondary : .primary)
                
                if item.isCompleted, let completedAt = item.completedAt {
                    Text("Completed \(viewModel.relativeTimeString(completedAt))")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
        }
        .padding(.vertical, 4)
    }

    // MARK: - Toolbar
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            Button("Close") {
                dismiss()
            }
        }
        
        ToolbarItem(placement: .navigationBarTrailing) {
            if viewModel.canEditTask(task) {
                Menu {
                    if task.status != .completed && viewModel.canCompleteTask(task) {
                        Button("Mark Complete") {
                            showingCompleteSheet = true
                        }
                    }
                    
                    if viewModel.canManageTask(task) {
                        Button("Delete Task", role: .destructive) {
                            Task {
                                await viewModel.deleteTask(task)
                                dismiss()
                            }
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                }
            }
        }
    }
    
    // MARK: - Content Sections
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
                .tint(.orange)
            
            Text("Loading task details...")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 200)
    }
    
    private var taskUpdatesSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            if viewModel.taskUpdates.isEmpty {
                emptyActivityState
            } else {
                ForEach(groupedMessages(), id: \.0) { (group, messages) in
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(messages.indices, id: \.self) { idx in
                            let update = messages[idx]
                            let isCurrentUser = viewModel.isCurrentUser(update.updatedBy)
                            let showAvatar = idx == messages.count - 1
                            let showName = idx == 0
                            SocialActivityCard(update: update, viewModel: viewModel, showAvatar: showAvatar, showName: showName, isCurrentUser: isCurrentUser)
                        }
                        Spacer(minLength: 8)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
    
    private var emptyActivityState: some View {
        VStack(spacing: 12) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 48))
                .foregroundColor(.gray.opacity(0.6))
            
            Text("No activity yet")
                .font(.headline)
                .foregroundColor(.primary)
            
            Text("Be the first to comment on this task")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
    
    private var inlineCommentInput: some View {
        HStack(spacing: 12) {
            // User avatar (real image if available)
            if let currentUser = AuthManager.shared.currentUser, let url = currentUser.fullAvatarUrl, !url.isEmpty {
                AsyncImage(url: URL(string: url)) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    Circle().fill(Color.gray.opacity(0.3))
                }
                .frame(width: 36, height: 36)
                .clipShape(Circle())
            } else {
                Circle()
                    .fill(LinearGradient(
                        gradient: Gradient(colors: [.blue.opacity(0.7), .purple.opacity(0.7)]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .frame(width: 36, height: 36)
                    .overlay(
                        Text(viewModel.currentUserInitials)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)
                    )
            }
            
            // Attach buttons
            HStack(spacing: 4) {
                PhotosPicker(selection: $selectedPhotoItems, matching: .any(of: [.images, .videos])) {
                    Image(systemName: "paperclip")
                        .font(.title3)
                        .foregroundColor(.blue)
                }
                .onChange(of: selectedPhotoItems) { items in
                    for item in items {
                        Task {
                            if let data = try? await item.loadTransferable(type: Data.self) {
                                let fileName = (item.itemIdentifier ?? UUID().uuidString) + ".jpg"
                                let type = item.supportedContentTypes.first?.identifier ?? "image/jpeg"
                                viewModel.addAttachment(data: data, fileName: fileName, fileType: type)
                            }
                        }
                    }
                    selectedPhotoItems.removeAll()
                }

                Button(action: { showDocumentPicker = true }) {
                    Image(systemName: "doc")
                        .font(.title3)
                        .foregroundColor(.blue)
                }
                .fileImporter(isPresented: $showDocumentPicker, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
                    switch result {
                    case .success(let urls):
                        for url in urls {
                            if let data = try? Data(contentsOf: url) {
                                let uti = UTType(filenameExtension: url.pathExtension)
                                let type = uti?.identifier ?? "application/octet-stream"
                                viewModel.addAttachment(data: data, fileName: url.lastPathComponent, fileType: type)
                            }
                        }
                    case .failure(let error):
                        print("Document picker error: \(error)")
                    }
                }
            }
            
            // Comment input
            HStack {
                TextField("Add a comment...", text: $viewModel.newCommentText, axis: .vertical)
                    .font(.body)
                    .lineLimit(1...4)
                    .textFieldStyle(.plain)
                
                if !viewModel.newCommentText.isEmpty {
                    Button(action: {
                        Task {
                            await viewModel.addComment(to: task)
                        }
                    }) {
                        if viewModel.isSubmittingComment {
                            ProgressView()
                                .scaleEffect(0.8)
                                .tint(.blue)
                        } else {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.title2)
                                .foregroundColor(.blue)
                        }
                    }
                    .disabled(viewModel.isSubmittingComment)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(.systemBackground))
            .cornerRadius(18)
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(Color(.systemGray4), lineWidth: 0.5)
            )
        }
    }
    
    // MARK: - Helper Views
    
    private func modernBadge(text: String, icon: String, color: Color, style: BadgeStyle = .outlined) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(style == .filled ? .white : color)
            
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(style == .filled ? .white : color)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(style == .filled ? color : color.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(style == .outlined ? color.opacity(0.3) : Color.clear, lineWidth: 1)
        )
    }
    
    enum BadgeStyle {
        case filled
        case outlined
    }
    
    // Group consecutive messages by sender
    private func groupedMessages() -> [ (UUID, [FezerTaskUpdate]) ] {
        var result: [(UUID, [FezerTaskUpdate])] = []
        var current: [FezerTaskUpdate] = []
        var lastSender: UUID? = nil
        for update in viewModel.taskUpdates.reversed() where update.updateType == .comment {
            if update.updatedBy != lastSender {
                if let lastSender = lastSender, !current.isEmpty {
                    result.append((lastSender, current.reversed()))
                }
                current = [update]
                lastSender = update.updatedBy
            } else {
                current.append(update)
            }
        }
        if let lastSender = lastSender, !current.isEmpty {
            result.append((lastSender, current.reversed()))
        }
        // Add non-comment updates as single-message groups
        for update in viewModel.taskUpdates.reversed() where update.updateType != .comment {
            result.append((update.updatedBy, [update]))
        }
        return result.reversed()
    }
}

// MARK: - Social Activity Card Component
struct SocialActivityCard: View {
    let update: FezerTaskUpdate
    let viewModel: TaskDetailViewModel
    let showAvatar: Bool
    let showName: Bool
    let isCurrentUser: Bool
    
    @State private var showingFullContent = false
    @State private var hasReacted = false
    @State private var userAvatarUrl: String? = nil
    @State private var userName: String = ""
    
    var body: some View {
        Group {
            if update.updateType == .comment {
                chatBubble
            } else {
                standardCard
            }
        }
        .task {
            if userAvatarUrl == nil || userName.isEmpty {
                if let user = await viewModel.fetchUserIfNeeded(userId: update.updatedBy) {
                    userAvatarUrl = user.fullAvatarUrl
                    userName = user.displayName
                }
            }
        }
    }
    
    // MARK: - Chat Bubble for Comments
    private var chatBubble: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if !isCurrentUser, showAvatar {
                if let url = userAvatarUrl, !url.isEmpty {
                    AsyncImage(url: URL(string: url)) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Circle().fill(Color.gray.opacity(0.3))
                    }
                    .frame(width: 32, height: 32)
                    .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 32, height: 32)
                        .overlay(Text(viewModel.getUserInitials(update.updatedBy)).font(.caption).foregroundColor(.white))
                }
            } else if isCurrentUser {
                Spacer(minLength: 40)
            }
            
            VStack(alignment: isCurrentUser ? .trailing : .leading, spacing: 2) {
                if showName {
                    Text(isCurrentUser ? "You" : userName)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .padding(isCurrentUser ? .trailing : .leading, 4)
                }
                if let content = update.content, !content.isEmpty {
                    Text(content)
                        .font(.body)
                        .foregroundColor(isCurrentUser ? .white : .primary)
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(isCurrentUser ? Color.blue : Color(.systemGray5))
                        )
                }
                if let photoURLString = update.photoUrl, let url = URL(string: photoURLString) {
                    AsyncImage(url: url) { image in
                        image.resizable().aspectRatio(contentMode: .fit)
                    } placeholder: {
                        ProgressView().tint(.gray)
                    }
                    .frame(maxWidth: 200)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                Text(viewModel.relativeTimeString(update.createdAt))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            if isCurrentUser, showAvatar {
                if let url = userAvatarUrl, !url.isEmpty {
                    AsyncImage(url: URL(string: url)) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Circle().fill(Color.gray.opacity(0.3))
                    }
                    .frame(width: 32, height: 32)
                    .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 32, height: 32)
                        .overlay(Text(viewModel.getUserInitials(update.updatedBy)).font(.caption).foregroundColor(.white))
                }
            } else if !isCurrentUser {
                Spacer(minLength: 40)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
    }
    
    // MARK: - Existing Card for Non-Comment Updates
    private var standardCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    // Avatar (fallback to initials)
                    if let url = userAvatarUrl, !url.isEmpty {
                        AsyncImage(url: URL(string: url)) { image in
                            image.resizable().aspectRatio(contentMode: .fill)
                        } placeholder: {
                            Circle().fill(Color.gray.opacity(0.3))
                        }
                        .frame(width: 32, height: 32)
                        .clipShape(Circle())
                    } else {
                        Circle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(width: 32, height: 32)
                            .overlay(Text(viewModel.getUserInitials(update.updatedBy)).font(.caption).foregroundColor(.white))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(userName.isEmpty ? viewModel.getUserName(update.updatedBy) : userName)
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)
                            updateTypeBadge
                        }
                        Text(viewModel.relativeTimeString(update.createdAt))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: update.updateType.icon)
                        .font(.caption)
                        .foregroundColor(.blue)
                        .padding(6)
                        .background(Color.blue.opacity(0.1))
                        .clipShape(Circle())
                }
                if let content = update.content, !content.isEmpty {
                    contentSection(content)
                }
                if let photoUrl = update.photoUrl {
                    photoAttachment(photoUrl)
                }
                if let hours = update.hoursLogged {
                    hoursLoggedSection(hours)
                }
            }
            .padding(16)
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        }
    }
    
    private var updateTypeBadge: some View {
        Text(update.updateType.displayName)
            .font(.caption2)
            .fontWeight(.medium)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.blue.opacity(0.15))
            .foregroundColor(.blue)
            .cornerRadius(4)
    }
    
    private func contentSection(_ content: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            let truncatedContent = showingFullContent ? content : String(content.prefix(150))
            
            Text(truncatedContent)
                .font(.body)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
            
            if content.count > 150 && !showingFullContent {
                Button("Show more") {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showingFullContent = true
                    }
                }
                .font(.caption)
                .foregroundColor(.blue)
            }
        }
    }
    
    private func photoAttachment(_ photoUrl: String) -> some View {
        AsyncImage(url: URL(string: photoUrl)) { image in
            image
                .resizable()
                .aspectRatio(contentMode: .fill)
        } placeholder: {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.systemGray5))
                .frame(height: 120)
                .overlay(
                    ProgressView()
                        .tint(.gray)
                )
        }
        .frame(maxHeight: 200)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    private func hoursLoggedSection(_ hours: Double) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "clock")
                .font(.caption)
                .foregroundColor(.blue)
            
            Text("\(hours, specifier: "%.1f") hours logged")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.blue)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.blue.opacity(0.1))
        .cornerRadius(6)
    }
    
    private var interactionButtons: some View {
        HStack(spacing: 20) {
            // Like button
            Button(action: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    hasReacted.toggle()
                }
            }) {
                HStack(spacing: 4) {
                    Image(systemName: hasReacted ? "heart.fill" : "heart")
                        .font(.caption)
                        .foregroundColor(hasReacted ? .red : .secondary)
                        .scaleEffect(hasReacted ? 1.1 : 1.0)
                    
                    Text(hasReacted ? "1" : "")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            
            // Reply button (placeholder)
            Button(action: {
                // TODO: Implement reply functionality
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "arrowshape.turn.up.left")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text("Reply")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
        }
        .padding(.leading, 4)
    }
}

// MARK: - BlurView for frosted header
import UIKit
struct BlurView: UIViewRepresentable {
    var style: UIBlurEffect.Style = .systemMaterial
    func makeUIView(context: Context) -> UIVisualEffectView {
        UIVisualEffectView(effect: UIBlurEffect(style: style))
    }
    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {}
}
