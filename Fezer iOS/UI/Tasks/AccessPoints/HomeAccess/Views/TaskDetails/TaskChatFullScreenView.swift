import SwiftUI
import PhotosUI
import UIKit
import UniformTypeIdentifiers

struct TaskChatFullScreenView: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel
    /// `false` when embedded in the orb plan **Chat** pane (no nav bar).
    var showsNavigationChrome: Bool = true
    /// When `true`, the in-scroll composer is hidden; the home floating query row sends messages + attachments.
    var usesParentBottomComposer: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var showDocumentPicker: Bool = false
    @State private var showCameraPicker: Bool = false

    private let composerBarMinHeight: CGFloat = 56

    private var scrollBottomPadding: CGFloat {
        guard usesParentBottomComposer else {
            return composerBarMinHeight + 28
        }
        return 16
    }

    private var chromeBackground: Color {
        usesParentBottomComposer ? Color.clear : Color(.systemGroupedBackground)
    }

    private var pinnedBannerBackground: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color(UIColor.secondarySystemGroupedBackground))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.22 : 0.08), lineWidth: 1)
            )
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        if let pinned = viewModel.pinnedMessageIds.first, let target = viewModel.taskUpdates.first(where: { $0.id == pinned }) {
                            HStack(spacing: 8) {
                                Image(systemName: "pin.fill").foregroundColor(.orange)
                                Text(target.content ?? "Pinned message").lineLimit(1).font(.footnote)
                                Spacer()
                                Button("Jump") { withAnimation { proxy.scrollTo(target.id, anchor: .center) } }
                                    .font(.caption)
                            }
                            .padding(10)
                            .background(pinnedBannerBackground)
                            .padding(.horizontal, 16)
                        }
                        if viewModel.isLoading { loadingView } else {
                            TaskChatSection(viewModel: viewModel)
                                .padding(.top, 12)
                        }
                    }
                    .scrollTargetLayout()
                    .frame(maxWidth: .infinity, alignment: .top)
                    .padding(.bottom, scrollBottomPadding)
                    .animation(.spring(response: 0.38, dampingFraction: 0.88), value: viewModel.taskThreadComposerBarMeasuredHeight)
                }
                .defaultScrollAnchor(.bottom)
                .scrollIndicators(.visible)
                .refreshable { await viewModel.loadTaskData(for: task) }
            }

            if !usesParentBottomComposer {
                TaskChatQueryComposer(
                    task: task,
                    viewModel: viewModel,
                    selectedPhotoItems: $selectedPhotoItems,
                    showDocumentPicker: $showDocumentPicker,
                    showCameraPicker: $showCameraPicker
                )
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .background(chromeBackground.ignoresSafeArea())
            }
        }
        .background(chromeBackground)
        .modifier(TaskChatOptionalNavChrome(show: showsNavigationChrome))
        .task(id: task.id) {
            await viewModel.loadTaskData(for: task)
        }
        .fileImporter(isPresented: $showDocumentPicker, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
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
                            await viewModel.uploadFileDirectly(to: task, data: data, fileName: url.lastPathComponent, fileType: type)
                        }
                    } catch {
                        viewModel.errorMessage = "Couldn't read selected file. Please try again."
                        debugLog("Document read error: \(error)")
                    }
                }
            case .failure(let error):
                viewModel.errorMessage = "Couldn't open document picker. Please try again."
                debugLog("Document picker error: \(error)")
            }
        }
        .onChange(of: selectedPhotoItems) { _, items in
            for item in items {
                Task {
                    do {
                        if let data = try await item.loadTransferable(type: Data.self) {
                            let contentType = item.supportedContentTypes.first
                            let ext: String
                            switch contentType?.identifier {
                            case "public.jpeg": ext = "jpg"
                            case "public.png": ext = "png"
                            case "com.compuserve.gif": ext = "gif"
                            case "public.tiff": ext = "tiff"
                            case "com.microsoft.bmp": ext = "bmp"
                            case "public.heic": ext = "heic"
                            case "public.heif": ext = "heif"
                            case "public.mpeg-4": ext = "mp4"
                            case "com.apple.quicktime-movie": ext = "mov"
                            default:
                                if contentType?.conforms(to: .image) == true { ext = "jpg" }
                                else if contentType?.conforms(to: .movie) == true { ext = "mp4" }
                                else { ext = "dat" }
                            }
                            let rawName = (item.itemIdentifier ?? UUID().uuidString).replacingOccurrences(of: "/", with: "_")
                            let fileName = "\(rawName).\(ext)"
                            let type = contentType?.identifier ?? (ext == "mp4" ? "video/mp4" : ext == "mov" ? "video/quicktime" : ext == "png" ? "image/png" : "image/jpeg")
                            await viewModel.uploadFileDirectly(to: task, data: data, fileName: fileName, fileType: type)
                        }
                    } catch {
                        viewModel.errorMessage = "Couldn't load selected media. Please try again."
                        debugLog("PhotosPicker load error: \(error)")
                    }
                }
            }
            selectedPhotoItems.removeAll()
        }
        .sheet(isPresented: $showCameraPicker) {
            ImagePicker(sourceType: .camera) { image in
                if let data = image.jpegData(compressionQuality: 0.85) {
                    let fileName = "camera_\(Int(Date().timeIntervalSince1970)).jpg"
                    Task {
                        await viewModel.uploadFileDirectly(to: task, data: data, fileName: fileName, fileType: "image/jpeg")
                    }
                }
            }
        }
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
                .tint(.orange)
            Text("Loading chat...")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 200)
    }
}

// MARK: - Query-style composer (profile ↔ plus)

private struct TaskChatQueryComposer: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel
    @EnvironmentObject private var profileStore: ProfileContextStore
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isFocused: Bool
    @Binding var selectedPhotoItems: [PhotosPickerItem]
    @Binding var showDocumentPicker: Bool
    @Binding var showCameraPicker: Bool
    @State private var showMyProfile = false

    private var trimmed: String {
        viewModel.newCommentText.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    private var canSend: Bool { !trimmed.isEmpty }

    /// Matches `QueryBar` / `TaskThreadComposerBar`: pill when short; rounded rect when the field grows.
    private var usesExpandedComposerChrome: Bool {
        viewModel.newCommentText.contains(where: \.isNewline) || trimmed.count > 42
    }

    var body: some View {
        HStack(spacing: 10) {
            TextField("Add a comment...", text: $viewModel.newCommentText, axis: .vertical)
                .font(.system(size: 16, weight: .medium))
                .lineLimit(1...5)
                .padding(.leading, 18)
                .textInputAutocapitalization(.never)
                .focused($isFocused)
                .submitLabel(.return)
                .frame(minHeight: 36, maxHeight: 148, alignment: .top)
                .clipped()
                .onSubmit {
                    guard canSend else { return }
                    Task { await viewModel.addComment(to: task) }
                }

            if (isFocused && canSend) || viewModel.isSubmittingComment {
                Group {
                    if viewModel.isSubmittingComment {
                        ProgressView()
                            .controlSize(.regular)
                            .tint(Color.accentColor)
                            .frame(width: 44, height: 44)
                            .accessibilityLabel("Sending")
                    } else {
                        Button {
                            Task { await viewModel.addComment(to: task) }
                        } label: {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.system(size: 30))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(Color.white, Color.accentColor)
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.plain)
                        .disabled(!canSend)
                        .accessibilityLabel("Send comment")
                    }
                }
            }

            Group {
                if isFocused {
                    Menu {
                        PhotosPicker(selection: $selectedPhotoItems, matching: .any(of: [.images, .videos]), photoLibrary: .shared()) {
                            Label("Photos", systemImage: "photo")
                        }
                        Button { showCameraPicker = true } label: { Label("Camera", systemImage: "camera") }
                        Button { showDocumentPicker = true } label: { Label("Documents", systemImage: "doc") }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Color(.tertiarySystemFill)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Add attachment")
                } else {
                    Button {
                        showMyProfile = true
                    } label: {
                        taskChatComposerAvatar(profile: profileStore.activeProfile, size: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("My profile")
                }
            }
            .animation(.easeInOut(duration: 0.2), value: isFocused)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .frame(minHeight: 56)
        .background {
            Group {
                if usesExpandedComposerChrome {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                } else {
                    Capsule(style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                }
            }
        }
        .overlay {
            Group {
                if usesExpandedComposerChrome {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.18 : 0.10), lineWidth: 1)
                } else {
                    Capsule(style: .continuous)
                        .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.18 : 0.10), lineWidth: 1)
                }
            }
        }
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.12), radius: 6, x: 0, y: 4)
        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: usesExpandedComposerChrome)
        .sheet(isPresented: $showMyProfile) {
            if let user = AuthManager.shared.currentUser {
                NavigationStack {
                    ProfileView(user: user)
                }
            }
        }
    }
}

@ViewBuilder
private func taskChatComposerAvatar(profile: AppProfile, size: CGFloat) -> some View {
    switch profile {
    case .user(let p):
        if let url = p.imageUrl {
            AsyncImageView(url: url, size: size, cornerRadius: size / 2)
        } else {
            Circle()
                .fill(Color(.tertiarySystemFill))
                .frame(width: size, height: size)
                .overlay(
                    Image(systemName: "person.fill")
                        .font(.system(size: size * 0.45, weight: .medium))
                        .foregroundStyle(.secondary)
                )
        }
    case .company(let p):
        CompanyAvatarView(company: p.company, size: size)
            .clipShape(Circle())
    }
}

private struct TaskChatOptionalNavChrome: ViewModifier {
    let show: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if show {
            content
                .navigationTitle("Chat")
                .navigationBarTitleDisplayMode(.inline)
        } else {
            content
        }
    }
}
