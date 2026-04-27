import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct PlanTaskDetailPage: View {
    let task: Obj
    let tint: Color
    /// Only the centered page in `PlanTaskDetailPager` should load/refetch; off-screen pages stay mounted for paging but must not run network work (otherwise N tasks × realtime = QUIC stream storms).
    let isActivePage: Bool
    /// Gated by parent (`OrbContainerView`) so off-screen **workspace tabs** do not duplicate the same fetches.
    let planLoadsActive: Bool
    /// From `PlanTaskDetailPager` while a horizontal page drag is active — blocks vertical scroll on the main plan card.
    var suppressVerticalScroll: Bool = false
    var onOpenTaskAssistant: (() -> Void)? = nil

    @ObservedObject var authManager = AuthManager.shared
    @Environment(\.colorScheme) var colorScheme
    @EnvironmentObject var taskWorkSession: TaskWorkSessionStore

    @State var whatExpanded = false
    @State var whereExpanded = false
    /// Paginated feed for the plan Stream (newest-first pages from the API).
    @State var streamEvents: [Evt] = []
    @State var streamLoaded = false
    @State var streamHasMore = false
    @State var streamLoadingMore = false
    /// Broader fetch for Who, session date cards in task info, and work-session state (not paginated).
    @State var timelineEvents: [Evt] = []
    @State var timelineLoaded = false
    @State var isEditingTitle = false
    @State var titleDraft = ""
    @State var savingTitle = false
    @FocusState var titleFieldFocused: Bool
    @State var isEditingWork = false
    @State var workDraft = ""
    @State var savingWork = false
    @FocusState var workFieldFocused: Bool
    @State var whoExpanded = false
    @StateObject var participantsVM = TaskParticipantsViewModel()

    @State var showPlanDeleteConfirm = false
    @State var showPlanLeaveConfirm = false
    @State var showPlanEndSessionBeforeLeave = false
    @State var planParticipantActionBusy = false
    @StateObject var planLeaveEndSessionVM = TaskDetailViewModel()

    @State var historyActorNameCache: [UUID: String] = [:]
    @StateObject var planAttachmentsVM = TaskDetailViewModel()
    @State var showPlanMetaDrawer = false
    @State var streamExpanded = true
    @State var showPlanAttachmentsGallery = false
    @State var planAttachmentsGalleryIndex = 0
    /// Avoids showing “No files” for one frame before `loadAttachmentsOnly` sets loading.
    @State var planAttachmentsFirstLoadDone = false
    @State var planAddFilePhotoItems: [PhotosPickerItem] = []
    @State var showPlanAddFilePhotosPicker = false
    @State var showPlanAddFileDocumentPicker = false
    @State var showPlanAddFileCamera = false
    @State var coalescedRealtimeRefresh: Task<Void, Never>?

    var shouldLoadPlanNetwork: Bool { isActivePage && planLoadsActive }

    struct PlanPickedMediaPayload {
        let data: Data
        let fileName: String
        let mimeType: String
    }

    struct PlanNetworkLoadTaskID: Hashable {
        var taskId: UUID
        var shouldLoad: Bool
    }

    static let planActionButtonHeight: CGFloat = 40
    static let planActionCornerRadius: CGFloat = 10
    /// Drawer motion is a **short slide** from the info row — *not* `move(edge: .top)` (that distance equals full height and reads as animating from the top of the card).
    static let planMetaDrawerAnimation: Animation = .spring(response: 0.44, dampingFraction: 0.9)
    static let planMetaDrawerSlideOffset: CGFloat = 22
    static var planMetaDrawerTransition: AnyTransition {
        .asymmetric(
            insertion: .offset(y: -planMetaDrawerSlideOffset).combined(with: .opacity),
            removal: .offset(y: -planMetaDrawerSlideOffset).combined(with: .opacity)
        )
    }

    var body: some View {
        planAttachmentLayer
    }

    var planContentLayer: some View {
        Group {
            if whoExpanded {
                PlanExpandedWhoView(
                    task: task,
                    participants: participantsVM.participants,
                    isLoading: participantsVM.isLoading,
                    events: timelineEvents,
                    eventsLoaded: timelineLoaded,
                    onClose: {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.88)) {
                            whoExpanded = false
                        }
                    },
                    onReload: {
                        await participantsVM.load(taskId: task.id)
                    }
                )
                .padding(.top, 8)
                .transition(
                    .asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    )
                )
            } else if whatExpanded {
                PlanExpandedWhatView(
                    task: task,
                    onClose: {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.88)) {
                            whatExpanded = false
                        }
                    }
                )
                .padding(.top, 8)
                .transition(
                    .asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    )
                )
            } else if whereExpanded {
                PlanExpandedWhereView(
                    task: task,
                    onClose: {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.88)) {
                            whereExpanded = false
                        }
                    }
                )
                .padding(.top, 8)
                .transition(
                    .asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    )
                )
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        headerSection
                        whatNeedsToHappenSection
                        planAttachmentsThumbnailStrip
                        VStack(alignment: .leading, spacing: 0) {
                            planStatusRow
                                .zIndex(1)
                            planSectionSeparator
                                .padding(.top, 8)
                                .allowsHitTesting(false)
                            if showPlanMetaDrawer {
                                planMetaInlineExpansion
                                    .padding(.top, 10)
                                    .zIndex(0)
                                    .transition(Self.planMetaDrawerTransition)
                                planSectionSeparator
                                    .padding(.top, 10)
                                    .allowsHitTesting(false)
                                    .transition(.opacity)
                            }
                            streamSection
                                .padding(.top, 10)
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
                .scrollDisabled(suppressVerticalScroll)
                .transition(
                    .asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    )
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .animation(.spring(response: 0.45, dampingFraction: 0.88), value: whoExpanded)
        .animation(.spring(response: 0.45, dampingFraction: 0.88), value: whatExpanded)
        .animation(.spring(response: 0.45, dampingFraction: 0.88), value: whereExpanded)
    }

    var planLifecycleLayer: some View {
        planContentLayer
            .task(id: PlanNetworkLoadTaskID(taskId: task.id, shouldLoad: shouldLoadPlanNetwork)) {
                guard shouldLoadPlanNetwork else { return }
                planAttachmentsFirstLoadDone = false
                planLeaveEndSessionVM.loadEndRequirements(for: task.id)
                await participantsVM.load(taskId: task.id)
                async let timeline = loadAuxiliaryTimeline()
                async let stream = loadStreamPage(reset: true)
                async let attachments = planAttachmentsVM.loadAttachmentsOnly(for: task.asTaskDetailed())
                _ = await (timeline, stream, attachments)
                planAttachmentsFirstLoadDone = true
            }
            .onReceive(NotificationCenter.default.publisher(for: NotificationNames.tasksRealtimeChanged)) { _ in
                guard shouldLoadPlanNetwork else { return }
                coalescedRealtimeRefresh?.cancel()
                coalescedRealtimeRefresh = Task {
                    try? await Task.sleep(nanoseconds: 300_000_000)
                    guard !Task.isCancelled else { return }
                    await loadAuxiliaryTimeline()
                    await loadStreamPage(reset: true)
                    await planAttachmentsVM.loadAttachmentsOnly(for: task.asTaskDetailed())
                    await participantsVM.load(taskId: task.id)
                }
            }
            .onChange(of: isActivePage) { _, active in
                if !active {
                    coalescedRealtimeRefresh?.cancel()
                    coalescedRealtimeRefresh = nil
                }
            }
            .onChange(of: planLoadsActive) { _, allowed in
                if !allowed {
                    coalescedRealtimeRefresh?.cancel()
                    coalescedRealtimeRefresh = nil
                }
            }
            .onChange(of: whoExpanded) { _, open in
                if open {
                    guard shouldLoadPlanNetwork else { return }
                    Task {
                        await loadAuxiliaryTimeline()
                        await loadStreamPage(reset: true)
                    }
                }
            }
            .onChange(of: task.id) { _, _ in
                isEditingTitle = false
                titleDraft = task.name
                titleFieldFocused = false
                isEditingWork = false
                workDraft = task.taskDescription ?? ""
                workFieldFocused = false
                whoExpanded = false
                whatExpanded = false
                whereExpanded = false
                showPlanMetaDrawer = false
                planAttachmentsFirstLoadDone = false
                streamExpanded = true
                streamEvents = []
                streamLoaded = false
                streamHasMore = false
                streamLoadingMore = false
                timelineEvents = []
                timelineLoaded = false
                historyActorNameCache = [:]
                planLeaveEndSessionVM.loadEndRequirements(for: task.id)
                if shouldLoadPlanNetwork {
                    Task { await participantsVM.load(taskId: task.id) }
                }
            }
            .onAppear {
                if !isEditingTitle {
                    titleDraft = task.name
                }
                if !isEditingWork {
                    workDraft = task.taskDescription ?? ""
                }
            }
    }

    var planAttachmentLayer: some View {
        planLifecycleLayer
            .confirmationDialog("Delete this task?", isPresented: $showPlanDeleteConfirm, titleVisibility: .visible) {
                Button("Delete Task", role: .destructive) {
                    Task { await performPlanDelete() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes the task for everyone and can’t be undone.")
            }
            .confirmationDialog("Leave this task?", isPresented: $showPlanLeaveConfirm, titleVisibility: .visible) {
                Button("Leave Task", role: .destructive) {
                    Task { await performPlanLeave() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(planLeaveConfirmationDetail)
            }
            .fullScreenCover(isPresented: $showPlanEndSessionBeforeLeave) {
                EndSessionSheet(
                    task: task.asTaskDetailed(),
                    viewModel: planLeaveEndSessionVM,
                    isPresented: $showPlanEndSessionBeforeLeave,
                    onSuccessfulEnd: {
                        showPlanLeaveConfirm = true
                    }
                )
            }
            .sheet(isPresented: $showPlanAttachmentsGallery) {
                AttachmentsGallerySheet(
                    viewModel: planAttachmentsVM,
                    attachments: planAttachmentsVM.taskAttachments,
                    initialIndex: planAttachmentsGalleryIndex
                )
            }
            .fileImporter(
                isPresented: $showPlanAddFileDocumentPicker,
                allowedContentTypes: [.item],
                allowsMultipleSelection: true
            ) { result in
                let detailed = task.asTaskDetailed()
                switch result {
                case .success(let urls):
                    for url in urls {
                        let started = url.startAccessingSecurityScopedResource()
                        defer { if started { url.stopAccessingSecurityScopedResource() } }
                        do {
                            let data = try Data(contentsOf: url)
                            let uti = UTType(filenameExtension: url.pathExtension)
                            let type = uti?.identifier ?? "application/octet-stream"
                            Task {
                                await planAttachmentsVM.uploadFileDirectly(
                                    to: detailed,
                                    data: data,
                                    fileName: url.lastPathComponent,
                                    fileType: type
                                )
                            }
                        } catch {
                            planAttachmentsVM.errorMessage = "Couldn't read selected file. Please try again."
                        }
                    }
                case .failure(let error):
                    planAttachmentsVM.errorMessage = "Couldn't open document picker. Please try again."
                    debugLog("Plan add file document picker: \(error)")
                }
            }
            .photosPicker(
                isPresented: $showPlanAddFilePhotosPicker,
                selection: $planAddFilePhotoItems,
                matching: .any(of: [.images, .videos]),
                photoLibrary: .shared()
            )
            .onChange(of: planAddFilePhotoItems) { _, items in
                for item in items {
                    Task {
                        await handlePlanPickedMediaItem(item)
                    }
                }
                planAddFilePhotoItems = []
            }
            .sheet(isPresented: $showPlanAddFileCamera) {
                ImagePicker(sourceType: .camera) { image in
                    if let data = image.jpegData(compressionQuality: 0.85) {
                        let fileName = "camera_\(Int(Date().timeIntervalSince1970)).jpg"
                        Task {
                            await planAttachmentsVM.uploadFileDirectly(
                                to: task.asTaskDetailed(),
                                data: data,
                                fileName: fileName,
                                fileType: "image/jpeg"
                            )
                        }
                    }
                }
            }
            .alert("Upload complete", isPresented: Binding<Bool>(
                get: { planAttachmentsVM.uploadSuccessMessage != nil },
                set: { if !$0 { planAttachmentsVM.uploadSuccessMessage = nil } }
            )) {
                Button("OK") {}
            } message: {
                Text(planAttachmentsVM.uploadSuccessMessage ?? "")
            }
    }

    var planSectionSeparator: some View {
        Rectangle()
            .fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08))
            .frame(height: 1)
            .frame(maxWidth: .infinity)
    }
}
