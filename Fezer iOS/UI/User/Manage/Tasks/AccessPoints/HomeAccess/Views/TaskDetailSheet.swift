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
    @State private var showingEditSheet = false
    @State private var previewAttachment: TaskAttachment?
    @State private var showGallery = false
    @State private var initialGalleryIndex = 0
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var showDocumentPicker = false
    private enum DetailsTab: Hashable { case details, delegate, participants }
    @State private var selectedTab: DetailsTab = .details
    @State private var currentStatus: FezerTaskStatus = .upcoming
    @State private var currentPriority: FezerTaskPriority = .medium
    @State private var showCameraPicker = false
    @State private var showChatView: Bool = false
    @State private var showingShareError = false
    @State private var shareErrorMessage: String? = nil
    @State private var showCompletePrompt = false
    @GestureState private var isPagingHorizontally = false
	@State private var isEditingProgress = false
    // Provide current task context for actions in child views (e.g., pinning)
    init(task: TaskDetailed, onTaskUpdate: (() -> Void)? = nil) {
        self.task = task
        self.onTaskUpdate = onTaskUpdate
        TaskDetailContext.currentTask = task
    }
    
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
                    // Header
                        taskHeaderBar
                            .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                            .background(colorScheme == .dark ? Color(.secondarySystemBackground) : Color(.systemBackground))
                            .overlay(Divider().opacity(colorScheme == .dark ? 0.2 : 0.6), alignment: .bottom)

                    // Removed pill tab bar; selection handled by header dropdown

                    // Content by tab (swipe enabled)
                    TabView(selection: $selectedTab) {
                        // Details Tab
                        ScrollView {
                            VStack(alignment: .leading, spacing: 16) {
                                // Progress first for immediate visibility
                                progressSection
                                // Details card
                                TaskDetailsSection(
                                    task: task,
                                    viewModel: viewModel,
                                    selectedPhotoItems: $selectedPhotoItems,
                                    showDocumentPicker: $showDocumentPicker,
                                    showCameraPicker: $showCameraPicker,
                                    showGallery: $showGallery,
                                    initialGalleryIndex: $initialGalleryIndex
                                )
                                // Files separated from Details, no wrapper card
                                TaskAttachmentsSection(
                                    viewModel: viewModel,
                                    selectedPhotoItems: $selectedPhotoItems,
                                    showDocumentPicker: $showDocumentPicker,
                                    showCameraPicker: $showCameraPicker,
                                    showGallery: $showGallery,
                                    initialGalleryIndex: $initialGalleryIndex,
                                    task: task
                                )
                                // Checklist styled similarly to progress
                                TaskChecklistSection(task: task, viewModel: viewModel)
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 12)
                        }
                        .scrollDismissesKeyboard(.interactively)
                        .scrollDisabled(isPagingHorizontally)
                        .refreshable { await viewModel.loadTaskData(for: task) }
                        .tag(DetailsTab.details)

                        // Delegate Tab
                        ScrollView {
                            VStack(alignment: .leading, spacing: 16) {
                                TaskDelegateSection(
                                    task: task,
                                    viewModel: viewModel,
                                    onDelegated: { onTaskUpdate?() }
                                )
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 12)
                        }
                        .scrollDismissesKeyboard(.interactively)
                        .scrollDisabled(isPagingHorizontally)
                        .refreshable { await viewModel.loadTaskData(for: task) }
                        .tag(DetailsTab.delegate)

                        // Participants Tab
                        TaskParticipantsInlineView(task: task)
                            .tag(DetailsTab.participants)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .contentShape(Rectangle())
                    .clipped()
                    .simultaneousGesture(
						DragGesture(minimumDistance: 8)
							.updating($isPagingHorizontally) { value, state, _ in
								// If interacting with the progress slider, completely block page swipe
								if isEditingProgress {
									state = false
									return
								}
								let x = abs(value.translation.width)
								let y = abs(value.translation.height)
								// Consider it a horizontal page gesture when horizontal delta dominates
								state = x > y && x > 8
							}
                    )
                    // Floating Chat Button
                    .overlay(alignment: .bottomTrailing) {
                        chatFab
                            .padding(.trailing, 20)
                            .padding(.bottom, 24)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Navigation to full-screen gallery view
                galleryNavigationLink
                // Navigation to full-screen chat view
                chatNavigationLink
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        // Load full data so comments persist across reopen
        .onAppear {
            Task { await viewModel.loadTaskData(for: task) }
            updateScrollIndicatorStyle()
            // Initialize header state
            currentStatus = task.status
            currentPriority = task.priority
        }
        .onChange(of: colorScheme) { _ in
            updateScrollIndicatorStyle()
        }
        .onChange(of: viewModel.progressPercent) { newVal in
            if newVal == 100 && task.status != .completed {
                showCompletePrompt = true
            }
        }
        .onDisappear { }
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
        // Participants view is pushed elsewhere; no sheet presentation here
        .sheet(isPresented: $showingEditSheet) {
            EditTaskSheet(task: task)
        }
        // Gallery sheet replaced by navigation view
        .alert("Couldn't create invite", isPresented: $showingShareError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shareErrorMessage ?? "Please try again.")
        }
        .alert("Mark task as complete?", isPresented: $showCompletePrompt) {
            Button("No", role: .cancel) {}
            Button("Yes") {
                Task {
                    do {
                        try await TaskService.shared.completeTask(id: task.id, hoursLogged: nil)
                        onTaskUpdate?()
                    } catch {
                        await MainActor.run { viewModel.errorMessage = error.localizedDescription }
                    }
                }
            }
        } message: {
            Text("You set progress to 100%. Move this task to History?")
        }
        // Inline comment input moved into Chat tab to prevent TabView height changes during swipes
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(colorScheme == .dark ? Color(.secondarySystemBackground) : Color(.systemBackground), for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }
    
    // MARK: - Photos Grid Section (moved to TaskDetailsCard/TaskAttachmentsSection)

    // MARK: - Task Header Bar (Always Visible)
    
    private var taskHeaderBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                
                 if let creator = task.creatorFullName {
                    Text("Created by \(creator)")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Created by Unknown")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                }
                if let me = AuthManager.shared.currentUser, task.createdBy != me.id {
                    HStack(spacing: 6) {
                        Image(systemName: "person.badge.plus")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.blue)
                        Text("Shared with you")
                            .font(.caption2)
                            .foregroundColor(.blue)
                            .padding(.vertical, 2)
                            .padding(.horizontal, 6)
                            .background(Capsule().fill(Color.blue.opacity(0.12)))
                    }
                }
            }
            
            Spacer()
            
            HStack(spacing: 8) {
                // Status dropdown
                Menu {
                    ForEach(FezerTaskStatus.allCases, id: \.self) { status in
                        Button(status.displayName) { Task { await updateStatus(status) } }
                    }
                } label: {
                    TaskStatusBadge(status: currentStatus)
                }
                // Priority dropdown
                Menu {
                    ForEach(FezerTaskPriority.allCases, id: \.self) { priority in
                        Button(priority.displayName) { Task { await updatePriority(priority) } }
                    }
                } label: {
                    PriorityBadge(priority: currentPriority)
                }
            }
        }
    }
    
    // MARK: - Tabs UI removed; selection now via header menu, content remains swipeable
    
    // MARK: - Progress Section (0-100%)
    private var progressSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "chart.bar.fill").foregroundColor(.blue)
                Text("Progress")
                    .font(.system(size: 16, weight: .semibold))
                Spacer()
                Text("\(viewModel.progressPercent)%")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            Slider(
                value: Binding(
                    get: { Double(viewModel.progressPercent) },
                    set: { newVal in
                        let intVal = max(0, min(100, Int(newVal.rounded())))
                        viewModel.progressPercent = intVal
                        Task { await viewModel.setProgress(intVal, for: task) }
                    }
                ),
                in: 0...100,
				step: 1,
				onEditingChanged: { editing in
					isEditingProgress = editing
				}
            )
            .tint(.blue)
			.highPriorityGesture(
				DragGesture(minimumDistance: 0)
					.onChanged { _ in
						isEditingProgress = true
					}
					.onEnded { _ in
						DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
							isEditingProgress = false
						}
					}
			)
        }
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }

    // MARK: - Quick status/priority updates
    private func updateStatus(_ status: FezerTaskStatus) async {
        do {
            try await TaskService.shared.setTaskStatus(taskId: task.id, status: status)
            await MainActor.run { currentStatus = status }
            onTaskUpdate?()
        } catch {
            await MainActor.run { viewModel.errorMessage = error.localizedDescription }
        }
    }
    
    private func updatePriority(_ priority: FezerTaskPriority) async {
        do {
            try await TaskService.shared.setTaskPriority(taskId: task.id, priority: priority)
            await MainActor.run { currentPriority = priority }
            onTaskUpdate?()
        } catch {
            await MainActor.run { viewModel.errorMessage = error.localizedDescription }
        }
    }
    
    

    // MARK: - Toolbar
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        // Title dropdown to switch between subviews
        ToolbarItem(placement: .principal) {
            Menu {
                Button { withAnimation(.spring(response: 0.4, dampingFraction: 0.9)) { selectedTab = .details } } label: { Label("Details", systemImage: "info.circle") }
                Button { withAnimation(.spring(response: 0.4, dampingFraction: 0.9)) { selectedTab = .delegate } } label: { Label("Delegate", systemImage: "arrowshape.turn.up.right.circle") }
                Button { withAnimation(.spring(response: 0.4, dampingFraction: 0.9)) { selectedTab = .participants } } label: { Label("Participants", systemImage: "person.2") }
            } label: {
                HStack(spacing: 4) {
                    Text(currentTabTitle)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(colorScheme == .dark ? .white : .black)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(colorScheme == .dark ? .white.opacity(0.7) : .black.opacity(0.7))
                }
            }
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            HStack(spacing: 8) {
                Button {
                    Task {
                        let message = "Hi, I would like to invite you to work with me on \(task.title). Please click the link below and accept the invite. Looking forward to working with you."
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
                            // If invite creation fails, share only the message (no task link)
                            // so recipients don't get a non-joinable /tasks link.
                            let items: [Any] = [message]
                            let av = UIActivityViewController(activityItems: items, applicationActivities: nil)
                            if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                               let root = scene.keyWindow?.rootViewController {
                                root.present(av, animated: true)
                            }
                            shareErrorMessage = error.localizedDescription
                            showingShareError = true
                        }
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.title3)
                }
                // Removed 3-dots dropdown per spec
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
    
    // taskUpdatesSection, emptyActivityState and inlineCommentInput moved to extracted views
    
    // MARK: - Helper Views moved into extracted components where needed
}

// MARK: - Navigation Link extracted to help type-checker
private extension TaskDetailSheet {
    var galleryNavigationLink: some View {
        NavigationLink(isActive: $showGallery) {
            AttachmentsGalleryView(
                viewModel: viewModel,
                attachments: viewModel.taskAttachments,
                initialIndex: initialGalleryIndex
            )
        } label: { EmptyView() }
    }
}

// MARK: - Chat Navigation and FAB
private extension TaskDetailSheet {
    var chatNavigationLink: some View {
        NavigationLink(isActive: $showChatView) {
            TaskChatFullScreenView(task: task, viewModel: viewModel)
        } label: { EmptyView() }
    }

    var chatFab: some View {
        Button(action: { showChatView = true }) {
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 56, height: 56)
                .background(Color.blue)
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.2), radius: 6, x: 0, y: 3)
        }
        .accessibilityLabel("Open Chat")
    }
}

// MARK: - Full-screen Attachments Gallery (inlined to ensure target visibility)
struct AttachmentsGalleryView: View {
    let viewModel: TaskDetailViewModel
    let attachments: [TaskAttachment]
    let initialIndex: Int
    
    @State private var selection: Int
    @State private var resolvedURLs: [String: URL] = [:] // filePath -> URL
    
    init(viewModel: TaskDetailViewModel, attachments: [TaskAttachment], initialIndex: Int) {
        self.viewModel = viewModel
        self.attachments = attachments
        self.initialIndex = min(max(0, initialIndex), attachments.count > 0 ? attachments.count - 1 : 0)
        _selection = State(initialValue: self.initialIndex)
    }
    
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Color(.systemBackground).ignoresSafeArea()
                if attachments.isEmpty {
                    Text("No attachments").foregroundColor(.secondary)
                } else {
                    TabView(selection: $selection) {
                        ForEach(Array(attachments.enumerated()), id: \.1.id) { index, attachment in
                            AttachmentPage(attachment: attachment, url: resolvedURLs[attachment.filePath])
                                .tag(index)
                                .task { await resolveURL(for: attachment) }
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                }
                if !attachments.isEmpty {
                    Text("\(selection + 1) / \(attachments.count)")
                        .font(.caption).padding(6)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .padding(.top, 8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
            }
            if !attachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(attachments.enumerated()), id: \.1.id) { index, attachment in
                            GalleryThumbnailCell(attachment: attachment, url: resolvedURLs[attachment.filePath], isSelected: index == selection)
                                .onTapGesture { selection = index }
                                .task { await resolveURL(for: attachment) }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
                .background(.regularMaterial)
            }
        }
        .navigationTitle(currentTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if let attachment = currentAttachment {
                    Button(action: { viewModel.downloadAttachment(attachment) }) { Image(systemName: "arrow.down.circle") }
                }
            }
        }
    }
    
    private var currentAttachment: TaskAttachment? {
        guard attachments.indices.contains(selection) else { return nil }
        return attachments[selection]
    }
    
    private var currentTitle: String {
        if let a = currentAttachment { return a.fileName }
        return "Attachments"
    }
    
    private func resolveURL(for attachment: TaskAttachment) async {
        if resolvedURLs[attachment.filePath] != nil { return }
        if let url = await viewModel.getBestAttachmentURLForPreview(attachment) {
            await MainActor.run { resolvedURLs[attachment.filePath] = url }
        }
    }
}

private struct AttachmentPage: View {
    let attachment: TaskAttachment
    let url: URL?
    
    private var isImage: Bool { isImageType(attachment.fileType) }
    private var isPDF: Bool { attachment.fileType.lowercased().contains("pdf") }
    
    var body: some View {
        Group {
            if isImage {
                ZoomableRemoteImage(url: url)
            } else if isPDF, let url = url {
                StandardizedPDFPreview(url: url, fileName: attachment.fileName)
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "doc").font(.system(size: 60)).foregroundColor(.gray)
                    Text("Preview not available").font(.headline).foregroundColor(.secondary)
                    if let url = url { Button("Open in Safari") { UIApplication.shared.open(url) } }
                }
                .padding()
            }
        }
        .background(Color(.systemBackground))
    }
}

private struct GalleryThumbnailCell: View {
    let attachment: TaskAttachment
    let url: URL?
    let isSelected: Bool
    @State private var image: UIImage?
    
    var body: some View {
        ZStack {
            if let image = image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fill)
            } else {
                Rectangle().fill(Color(.systemGray5))
                    .task { await load() }
                    .onAppear { Task { await load() } }
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
        )
    }
    
    private func load() async {
        guard let url = url else { return }
        let thumb = await AttachmentPreviewCache.shared.thumbnail(for: attachment, previewURL: url, targetSize: CGSize(width: 56, height: 56))
        if let thumb = thumb {
            await MainActor.run { image = thumb }
        }
    }
}

// MARK: - File Type Helpers (scoped here for gallery usage)
private func isImageType(_ fileType: String) -> Bool {
    let t = fileType.lowercased()
    if t.contains("image") { return true }
    return t.contains("public.jpeg")
        || t.contains("public.png")
        || t.contains("public.heic")
        || t.contains("public.heif")
        || t.contains("public.tiff")
        || t.contains("com.microsoft.bmp")
        || t.contains("com.compuserve.gif")
}

// MARK: - Scroll Indicator Styling
extension TaskDetailSheet {
    private var currentTabTitle: String {
        switch selectedTab {
        case .details: return "Details"
        case .delegate: return "Delegate"
        case .participants: return "Participants"
        }
    }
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

// MARK: - Participants Inline Tab
private struct TaskParticipantsInlineView: View {
    let task: TaskDetailed
    @StateObject private var vm = TaskParticipantsViewModel()
    var body: some View {
        Group {
            if vm.isLoading && vm.participants.isEmpty {
                VStack(spacing: 16) {
                    ProgressView().scaleEffect(1.2).tint(.blue)
                    Text("Loading participants...")
                        .font(.headline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if vm.participants.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "person.2")
                        .font(.system(size: 56))
                        .foregroundColor(.gray)
                    Text("No participants yet")
                        .font(.title3)
                        .fontWeight(.semibold)
                    Text("Add people to collaborate on this task")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    NavigationLink(destination: AddParticipantsSheet(task: task) {
                        Task { await vm.load(taskId: task.id) }
                    }) {
                        Label("Add Participants", systemImage: "person.badge.plus")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.systemGroupedBackground))
            } else {
                ScrollView {
                    LazyVStack(spacing: 16) {
                        if !vm.participants.isEmpty { participantsSection }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 16)
                }
                .background(Color(.systemGroupedBackground))
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .task { await vm.load(taskId: task.id) }
        .refreshable { await vm.load(taskId: task.id) }
    }
    
    private var participantsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "person.2.fill")
                    .foregroundColor(.blue)
                Text("Participants (\(vm.participants.count))")
                    .font(.system(size: 16, weight: .semibold))
                Spacer()
                NavigationLink(destination: AddParticipantsSheet(task: task) {
                    Task { await vm.load(taskId: task.id) }
                }) {
                    Image(systemName: "person.badge.plus")
                        .font(.system(size: 16, weight: .semibold))
                }
            }
            ForEach(vm.participants) { participant in
                ParticipantRowInline(participant: participant)
            }
        }
    }
    
    // invites removed per spec
}

// MARK: - Inline Rows mirroring TaskParticipantsSheet
private struct ParticipantRowInline: View {
    let participant: TaskParticipant
    
    var body: some View {
        NavigationLink(destination: {
            if let uid = participant.userId {
                ProfileView(user: User(id: uid, email: participant.email ?? "", role: .user))
            }
        }) {
            HStack(spacing: 12) {
                AsyncImageView(url: participant.avatarUrl, size: 44, cornerRadius: 22)
                VStack(alignment: .leading, spacing: 4) {
                    Text(participant.displayName)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    if let email = participant.email {
                        Text(email).font(.caption).foregroundColor(.secondary)
                    }
                }
                Spacer()
            }
        }
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
}

// invite row removed per spec

struct ImagePicker: UIViewControllerRepresentable {
    enum Source { case camera, photoLibrary }
    let sourceType: UIImagePickerController.SourceType
    let onImagePicked: (UIImage) -> Void
    
    init(sourceType: Source, onImagePicked: @escaping (UIImage) -> Void) {
        switch sourceType {
        case .camera:
            self.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        case .photoLibrary:
            self.sourceType = .photoLibrary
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
