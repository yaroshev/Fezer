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
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var viewModel = TaskDetailViewModel()
    @State private var showingCompleteSheet = false
    @State private var showingIssueSheet = false
    @State private var showingParticipantsSheet = false
    @State private var showingEditSheet = false
    @State private var previewAttachment: TaskAttachment?
    @State private var showGallery = false
    @State private var initialGalleryIndex = 0
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var showDocumentPicker = false
    @State private var isInfoCardExpanded = false
    @State private var showCameraPicker = false
    @State private var inputBubbleHeight: CGFloat = 44
    
    private var shareURL: URL {
        if let base = Bundle.main.object(forInfoDictionaryKey: "FEZER_PUBLIC_TASK_BASE_URL") as? String,
           let baseURL = URL(string: base) {
            return baseURL.appendingPathComponent(task.id.uuidString)
        }
        return URL(string: "https://fezer.app/tasks/\(task.id.uuidString)")!
    }
    
    var body: some View {
        GeometryReader { geometry in
                VStack(spacing: 0) {
                    // Collapsible enhanced task info card
                    VStack(spacing: 0) {
                        // Always visible header
                        taskHeaderBar
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
                            .contentShape(Rectangle())
                            .background(colorScheme == .dark ? Color(.secondarySystemBackground) : Color(.systemBackground))
                            .overlay(Divider().opacity(colorScheme == .dark ? 0.2 : 0.6), alignment: .bottom)
                            .accessibilityAddTraits(.isButton)
                            .onTapGesture {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                                    isInfoCardExpanded.toggle()
                                }
                            }
                        
                        // Collapsible content
                        if isInfoCardExpanded {
                            enhancedTaskInfoCard
                                .padding(.horizontal, 20)
                                .frame(minHeight: geometry.size.height * 0.25)
                                .transition(.asymmetric(
                                    insertion: .opacity.combined(with: .move(edge: .top)),
                                    removal: .opacity.combined(with: .move(edge: .top))
                                ))
                        }
                    }
                    .background(
                        RoundedCorner(radius: 16, corners: [.bottomLeft, .bottomRight])
                            .fill(colorScheme == .dark ? Color(.secondarySystemBackground) : Color(.systemBackground))
                    )
                    .overlay(
                        RoundedCorner(radius: 16, corners: [.bottomLeft, .bottomRight])
                            .stroke((colorScheme == .dark ? Color.white.opacity(0.12) : Color(.systemGray4).opacity(0.6)), lineWidth: colorScheme == .dark ? 0.75 : 0.5)
                    )
                    .shadow(color: (colorScheme == .dark ? Color.black.opacity(0.4) : Color.black.opacity(0.06)), radius: 10, x: 0, y: 6)

                    // Scrollable activity feed
                    ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            if viewModel.isLoading {
                                loadingView
                            } else {
                                taskUpdatesSection
                                    .padding(.top, 12)
                            }
                        }
                        // Let content size naturally and ensure space for the input and indicators
                        .frame(maxWidth: .infinity, alignment: .top)
                        .padding(.bottom, inputBubbleHeight + 24)
                    }
                    .scrollIndicators(.visible)
                    .onChange(of: viewModel.taskUpdates.count) { _ in
                        // Auto-scroll to bottom (latest message)
                        if let last = viewModel.taskUpdates.last {
                            withAnimation {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                    }
                    // Temporarily disabled network refresh to allow UI testing without backend
                    // .refreshable { await viewModel.loadTaskData(for: task) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        // Load full data so comments persist across reopen
        .onAppear {
            Task { await viewModel.loadTaskData(for: task) }
            updateScrollIndicatorStyle()
        }
        .onChange(of: colorScheme) { _ in
            updateScrollIndicatorStyle()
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
        .sheet(isPresented: $showingParticipantsSheet) {
            TaskParticipantsSheet(task: task)
        }
        .sheet(isPresented: $showingEditSheet) {
            EditTaskSheet(task: task)
        }
        .sheet(isPresented: $showGallery) {
            AttachmentsGallerySheet(viewModel: viewModel, attachments: viewModel.taskAttachments, initialIndex: initialGalleryIndex)
        }
        // Static comment input pinned to bottom
        .safeAreaInset(edge: .bottom) {
            inlineCommentInput
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .background(Color(.systemGroupedBackground).ignoresSafeArea())
        }
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(colorScheme == .dark ? Color(.secondarySystemBackground) : Color(.systemBackground), for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }
    
    // MARK: - Photos Grid Section
    private var photosGridSection: some View {
        let imageAttachments = viewModel.taskAttachments.filter { $0.fileType.lowercased().contains("image") }
        return VStack(alignment: .leading, spacing: 8) {
            if imageAttachments.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "photo.on.rectangle").foregroundColor(.secondary)
                    Text("No photos yet").foregroundColor(.secondary).font(.footnote)
                    Spacer()
                    Menu {
                        Button { showCameraPicker = true } label: { Label("Take Photo", systemImage: "camera") }
                        PhotosPicker(selection: $selectedPhotoItems, matching: .images) {
                            Label("Choose from Photos", systemImage: "photo")
                        }
                    } label: {
                        Label("Add", systemImage: "plus.circle.fill").foregroundColor(.blue)
                    }
                }
                .padding(12)
                .background(Color(.systemGray6))
                .cornerRadius(10)
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(Array(imageAttachments.enumerated()), id: \.1.id) { idx, att in
                        AttachmentThumbnailView(attachment: att, viewModel: viewModel)
                            .frame(height: 90)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .onTapGesture {
                                initialGalleryIndex = idx
                                showGallery = true
                            }
                    }
                }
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
                } else {
                    Text("Unassigned")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            HStack(spacing: 8) {
                TaskStatusBadge(status: task.status)
                PriorityBadge(priority: task.priority)
                
                Image(systemName: "chevron.down")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.blue)
                    .rotationEffect(.degrees(isInfoCardExpanded ? 180 : 0))
                    .animation(.spring(response: 0.5, dampingFraction: 0.85), value: isInfoCardExpanded)
            }
        }
    }
    
    // MARK: - Enhanced Task Info Card
    
    private var enhancedTaskInfoCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Task description + compact details button
            TabView {
                // DETAILS TAB
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Details")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)
                        Spacer()
                        DetailsButton(task: task, viewModel: viewModel)
                    }
                    if let description = task.description, !description.isEmpty {
                        Text(description)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 2)
                        Divider()
                            .background(Color(.systemGray4))
                    }
                    taskDetailsGrid
                        .padding(.top, 2)
                    // Files section stays within Details tab
                    filesSectionWithIndicators
                }
                .padding(.vertical, 4)
                .tag(0)
                .tabItem { Text("Details") }

                // CHECKLIST TAB
                VStack(alignment: .leading, spacing: 12) {
                    checklistSection
                }
                .padding(.vertical, 4)
                .tag(1)
                .tabItem { Text("Checklist") }

                // PARTICIPANTS TAB
                VStack(alignment: .leading, spacing: 12) {
                    EmbeddedParticipantsSection(task: task)
                }
                .padding(.vertical, 4)
                .tag(2)
                .tabItem { Text("Participants") }

                // TASK LOG TAB (Photos)
                VStack(alignment: .leading, spacing: 12) {
                    Text("Photos").font(.system(size: 16, weight: .semibold))
                    photosGridSection
                }
                .padding(.vertical, 4)
                .tag(3)
                .tabItem { Text("Task Log") }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            
            // Files live inside Details tab now
        }
        .padding(.vertical, 10)
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: isInfoCardExpanded)
    }
    
    private var taskDetailsGrid: some View {
        LazyVGrid(columns: [
            GridItem(.flexible(), alignment: .leading),
            GridItem(.flexible(), alignment: .leading)
        ], spacing: 16) {
            
            // Creator info moved to Details button
            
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
            
            // Project moved to Details button
            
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
            
            // Created date moved to Details button
        }
        .padding(.vertical, 8)
    }
    
    private var filesSectionWithIndicators: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.orange)
                
                Text("Files")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                
                Spacer()
                
                // Plus menu with Camera / Photos / Documents
                Menu {
                    PhotosPicker(selection: $selectedPhotoItems, matching: .any(of: [.images, .videos])) {
                        Label("Photos", systemImage: "photo")
                    }
                    Button { showCameraPicker = true } label: { Label("Camera", systemImage: "camera") }
                    Button { showDocumentPicker = true } label: { Label("Documents", systemImage: "doc") }
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundColor(.orange)
                        .font(.title3)
                        .accessibilityLabel("Add file")
                }
            }
            
            ScrollView(.horizontal, showsIndicators: true) {
                HStack(spacing: 12) {
                    ForEach(Array(viewModel.taskAttachments.enumerated()), id: \.1.id) { index, attachment in
                        enhancedFileAttachmentCard(attachment, index: index)
                    }
                }
                .padding(.horizontal, 4)
                .padding(.top, 8)
                .padding(.bottom, 12) // space for horizontal scroll indicator without excessive gap
            }
            .scrollIndicators(.visible)
            // Simplified: remove extra dot overlay to declutter header area
        }
    }

    // MARK: - Embedded participants section (inline)
    private struct EmbeddedParticipantsSection: View {
        let task: TaskDetailed
        @State private var showingManage = false
        var body: some View {
            HStack(spacing: 8) {
                Image(systemName: "person.2.fill").foregroundColor(.blue)
                Text("Participants").font(.system(size: 16, weight: .semibold))
                Spacer()
                Button(action: { showingManage = true }) {
                    Image(systemName: "person.badge.plus").font(.title3)
                }
            }
            .sheet(isPresented: $showingManage) { TaskParticipantsSheet(task: task) }
            Text("View and manage participants for this task.")
                .font(.footnote).foregroundColor(.secondary)
        }
    }

    private func horizontalPlaceholderRow(_ text: String) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemGray6))
                    .frame(width: 140, height: 90)
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemGray6))
                    .frame(width: 140, height: 90)
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemGray6))
                    .frame(width: 140, height: 90)
            }
            .overlay(alignment: .leading) {
                Text(text).font(.footnote).foregroundColor(.secondary).padding(.leading, 8)
            }
        }
    }
    
    private func enhancedFileAttachmentCard(_ attachment: TaskAttachment, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Image preview or file icon
            Group {
                if attachment.fileType.lowercased().contains("image") {
                    AttachmentThumbnailView(attachment: attachment, viewModel: viewModel)
                    .frame(height: 100)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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
                    .fixedSize(horizontal: false, vertical: true)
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
            initialGalleryIndex = index
            showGallery = true
        }
    }

    // MARK: - Details Button Component
    private struct DetailsButton: View {
        let task: TaskDetailed
        let viewModel: TaskDetailViewModel
        @State private var showDetails = false
        
        var body: some View {
            Button(action: { showDetails = true }) {
                HStack(spacing: 6) {
                    Image(systemName: "info.circle.fill")
                        .foregroundColor(.blue)
                    Text("Details")
                        .font(.system(size: 13, weight: .semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(8)
            }
            .sheet(isPresented: $showDetails) {
                TaskQuickDetailsSheet(task: task, viewModel: viewModel)
            }
        }
    }

    private struct TaskQuickDetailsSheet: View {
        let task: TaskDetailed
        let viewModel: TaskDetailViewModel
        @Environment(\.dismiss) private var dismiss
        
        var body: some View {
            NavigationView {
                List {
                    if let creator = task.creatorFullName {
                        HStack {
                            Text("Created by")
                            Spacer()
                            Text(creator).foregroundColor(.secondary)
                        }
                    }
                    if let projectName = task.projectName {
                        HStack {
                            Text("Project")
                            Spacer()
                            Text(projectName).foregroundColor(.secondary)
                        }
                    }
                    HStack {
                        Text("Created")
                        Spacer()
                        Text(viewModel.formattedDate(task.createdAt)).foregroundColor(.secondary)
                    }
                }
                .navigationTitle("Details")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("Done") { dismiss() } } }
            }
        }
    }

    // MARK: - Thumbnail that resolves signed URL if needed
    private struct AttachmentThumbnailView: View {
        let attachment: TaskAttachment
        let viewModel: TaskDetailViewModel
        @State private var url: URL?
        
        var body: some View {
            ZStack {
                if let url = url ?? viewModel.getAttachmentURL(attachment) {
                    AsyncImage(url: url) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Rectangle().fill(Color(.systemGray6))
                        ProgressView().scaleEffect(0.8)
                    }
                } else {
                    Rectangle().fill(Color(.systemGray6))
                    ProgressView().scaleEffect(0.8)
                }
            }
            .task { await resolveURL() }
        }
        
        private func resolveURL() async {
            if url != nil { return }
            if let best = await viewModel.getBestAttachmentURLForPreview(attachment) {
                await MainActor.run { url = best }
            }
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
                    Button(action: { Task { await viewModel.toggleChecklistCompletion(item) } }) {
                        enhancedChecklistItemRow(item)
                    }
                    .buttonStyle(.plain)
                }
                HStack(spacing: 8) {
                    TextField("Add checklist item", text: $viewModel.newChecklistText)
                        .font(.system(size: 14))
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                    Button(action: { Task { await viewModel.addChecklistItem(to: task) } }) {
                        Image(systemName: "plus.circle.fill").foregroundColor(.green).font(.title3)
                    }
                    .disabled(viewModel.newChecklistText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.top, 4)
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
        ToolbarItem(placement: .navigationBarTrailing) {
            HStack(spacing: 8) {
                Button {
                    Task {
                        let inviter = AuthManager.shared.currentUser?.displayName ?? "I"
                        let message = "Hey, I'd like to invite you to collaborate on ‘\(task.title)’."
                        do {
                            // Create a tokenized invite and share that URL for instant onboarding
                            let invite = try await TaskShareService.shared.createInvite(taskId: task.id)
                            let base = (Bundle.main.object(forInfoDictionaryKey: "FEZER_PUBLIC_BASE_URL") as? String) ?? "https://fezer.app"
                            if let url = URL(string: base)?.appendingPathComponent("invite").appendingPathComponent(invite.token) {
                                let items: [Any] = [message, url]
                                let av = UIActivityViewController(activityItems: items, applicationActivities: nil)
                                if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                                   let root = scene.keyWindow?.rootViewController {
                                    root.present(av, animated: true)
                                }
                            }
                        } catch {
                            // Fallback to sharing direct task URL if invite creation fails
                            let detail = "Open in Fezer: \(shareURL.absoluteString)"
                            let items: [Any] = [message, detail, shareURL]
                            let av = UIActivityViewController(activityItems: items, applicationActivities: nil)
                            if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                               let root = scene.keyWindow?.rootViewController {
                                root.present(av, animated: true)
                            }
                        }
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.title3)
                }
                // Replaced participants quick button with clock in/out in future step
                if viewModel.canEditTask(task) {
                    Menu {
                        Button("Edit Task") { showingEditSheet = true }
                        if task.status != .completed && viewModel.canCompleteTask(task) {
                            Button("Mark Complete") { showingCompleteSheet = true }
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
                ForEach(groupedMessages(), id: \.id) { group in
                    let messages = group.messages
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(messages.indices, id: \.self) { idx in
                            let update = messages[idx]
                            let isCurrentUser = viewModel.isCurrentUser(update.updatedBy)
                            let showAvatar = idx == messages.count - 1
                            let showName = idx == 0
                            SocialActivityCard(update: update, viewModel: viewModel, showAvatar: showAvatar, showName: showName, isCurrentUser: isCurrentUser)
                                .id(update.id) // enable precise scrolling
                        }
                        Spacer(minLength: 12)
                    }
                }
            }
        }
        .padding(.top, 4)
        .padding(.bottom, 8)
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
        HStack(spacing: 8) {
            // Bubble input
            HStack(spacing: 10) {
                TextField("Add a comment...", text: $viewModel.newCommentText, axis: .vertical)
                    .font(.body)
                    .lineLimit(1...4)
                    .textFieldStyle(.plain)
                
                if !viewModel.newCommentText.isEmpty {
                    Button(action: {
                        Task { await viewModel.addComment(to: task) }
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
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background((colorScheme == .dark ? Color(.secondarySystemBackground) : Color(.systemBackground)))
            .clipShape(Capsule())
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.25 : 0.08), radius: 6, x: 0, y: 2)
            .frame(minHeight: 44)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(key: BubbleHeightKey.self, value: proxy.size.height)
                }
            )
            .onPreferenceChange(BubbleHeightKey.self) { inputBubbleHeight = $0 }
            
            // Plus button on the right with matching height
            Menu {
                PhotosPicker(selection: $selectedPhotoItems, matching: .any(of: [.images, .videos])) {
                    Label("Photos", systemImage: "photo")
                }
                Button {
                    showCameraPicker = true
                } label: {
                    Label("Camera", systemImage: "camera")
                }
                Button {
                    showDocumentPicker = true
                } label: {
                    Label("Documents", systemImage: "doc")
                }
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .foregroundColor(.blue)
                    .frame(width: inputBubbleHeight, height: inputBubbleHeight)
                    .accessibilityLabel("Add attachment")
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
            .sheet(isPresented: $showCameraPicker) {
                ImagePicker(sourceType: .camera) { image in
                    if let data = image.jpegData(compressionQuality: 0.85) {
                        let fileName = "camera_\(Int(Date().timeIntervalSince1970)).jpg"
                        viewModel.addAttachment(data: data, fileName: fileName, fileType: "image/jpeg")
                    }
                }
            }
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
    
    // PreferenceKey to capture bubble height for matching plus button size
    private struct BubbleHeightKey: PreferenceKey {
        static var defaultValue: CGFloat = 44
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = nextValue()
        }
    }
    
    enum BadgeStyle {
        case filled
        case outlined
    }
    
    // Group consecutive messages by sender while preserving chronological order
    private struct MessageGroup: Identifiable {
        let id: String
        let messages: [FezerTaskUpdate]
    }
    private func groupedMessages() -> [MessageGroup] {
        var groups: [MessageGroup] = []
        var buffer: [FezerTaskUpdate] = []
        var lastSender: UUID? = nil

        for update in viewModel.taskUpdates { // already sorted ascending
            if update.updateType == .comment {
                if lastSender == nil || update.updatedBy == lastSender {
                    buffer.append(update)
                    lastSender = update.updatedBy
                } else {
                    // flush previous comment group
                    if !buffer.isEmpty {
                        let gid = "c-\(buffer.first!.id.uuidString)-\(buffer.last!.id.uuidString)"
                        groups.append(MessageGroup(id: gid, messages: buffer))
                        buffer.removeAll()
                    }
                    buffer = [update]
                    lastSender = update.updatedBy
                }
            } else {
                // flush any pending comment group before inserting non-comment
                if !buffer.isEmpty {
                    let gid = "c-\(buffer.first!.id.uuidString)-\(buffer.last!.id.uuidString)"
                    groups.append(MessageGroup(id: gid, messages: buffer))
                    buffer.removeAll()
                    lastSender = nil
                }
                let gid = "n-\(update.id.uuidString)"
                groups.append(MessageGroup(id: gid, messages: [update]))
            }
        }
        if !buffer.isEmpty {
            let gid = "c-\(buffer.first!.id.uuidString)-\(buffer.last!.id.uuidString)"
            groups.append(MessageGroup(id: gid, messages: buffer))
        }
        return groups
    }
}

// MARK: - Scroll Indicator Styling
extension TaskDetailSheet {
    private func updateScrollIndicatorStyle() {
        // Use appearance proxy to adjust contrast for scroll indicators
        // Light mode: darker indicators; Dark mode: lighter indicators
        let indicatorColor: UIColor = (colorScheme == .dark)
            ? UIColor.white.withAlphaComponent(0.7)
            : UIColor.black.withAlphaComponent(0.35)
        UIScrollView.appearance().verticalScrollIndicatorInsets = UIEdgeInsets(top: 0, left: 0, bottom: 8, right: 0)
        UIScrollView.appearance().horizontalScrollIndicatorInsets = UIEdgeInsets(top: 0, left: 0, bottom: 4, right: 0)
        UIScrollView.appearance().indicatorStyle = (colorScheme == .dark) ? .white : .black
        UIProgressView.appearance(whenContainedInInstancesOf: [UIScrollView.self]).tintColor = indicatorColor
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

// MARK: - Helpers
struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners
    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

struct ImagePicker: UIViewControllerRepresentable {
    enum Source { case camera, photoLibrary }
    let sourceType: UIImagePickerController.SourceType
    let onImagePicked: (UIImage) -> Void
    
    init(sourceType: Source, onImagePicked: @escaping (UIImage) -> Void) {
        switch sourceType {
        case .camera: self.sourceType = .camera
        case .photoLibrary: self.sourceType = .photoLibrary
        }
        self.onImagePicked = onImagePicked
    }
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        init(parent: ImagePicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImagePicked(image) }
            picker.dismiss(animated: true)
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { picker.dismiss(animated: true) }
    }
}
