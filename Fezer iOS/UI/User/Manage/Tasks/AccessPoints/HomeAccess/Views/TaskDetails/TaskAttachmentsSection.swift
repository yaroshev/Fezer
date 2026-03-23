import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct TaskAttachmentsSection: View {
    @ObservedObject var viewModel: TaskDetailViewModel
    @Binding var selectedPhotoItems: [PhotosPickerItem]
    @Binding var showDocumentPicker: Bool
    @Binding var showCameraPicker: Bool
    @Binding var showGallery: Bool
    @Binding var initialGalleryIndex: Int
    let task: TaskDetailed
    /// When true, omits the outer card; use inside a parent grouped container with matching padding.
    var embeddedInCard: Bool = false
    @State private var showPhotosPicker: Bool = false
    @State private var pendingDelete: TaskAttachment?
    @State private var renameTarget: TaskAttachment?
    @State private var newFileName: String = ""
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    if embeddedInCard {
                        Text("FILES")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)
                            .kerning(0.5)
                    } else {
                        Image(systemName: "folder.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.orange)
                        Text("Files")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)
                    }
                    Spacer()
                    Menu {
                        Button {
                            showPhotosPicker = true
                        } label: { Label("Photos", systemImage: "photo") }
                        Button {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                showCameraPicker = true
                            }
                        } label: { Label("Camera", systemImage: "camera") }
                        Button {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                showDocumentPicker = true
                            }
                        } label: { Label("Documents", systemImage: "doc") }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(embeddedInCard ? .blue : .orange)
                            .font(embeddedInCard ? .system(size: 22, weight: .semibold) : .title3)
                            .accessibilityLabel("Add file")
                    }
                }
                if viewModel.isLoadingAttachments {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(0..<3, id: \.self) { _ in
                                SkeletonAttachmentCard()
                            }
                        }
                        .padding(.vertical, 8)
                    }
                } else if viewModel.taskAttachments.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "doc.on.doc").foregroundColor(.secondary)
                        Text("No files yet").foregroundColor(.secondary).font(.footnote)
                        Spacer()
                    }
                    .padding(12)
                    .background(embeddedInCard ? Color(.tertiarySystemGroupedBackground) : Color(.systemGray6))
                    .cornerRadius(10)
                } else {
                    ScrollView(.horizontal, showsIndicators: true) {
                        HStack(spacing: 12) {
                            ForEach(Array(viewModel.taskAttachments.enumerated()), id: \.1.id) { index, attachment in
                                attachmentCard(attachment, index: index)
                            }
                        }
                        .padding(.top, 4)
                        .padding(.bottom, 12)
                    }
                    .scrollIndicators(.visible)
                    .scrollClipDisabled()
                    .padding(.bottom, 6)
                }
            }
            .padding(embeddedInCard ? 0 : 12)
            .background {
                if !embeddedInCard {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                }
            }

            if viewModel.isUploadingAttachment {
                ProgressView("Uploading...")
                    .padding(12)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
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
                        print("Document read error: \(error)")
                    }
                }
            case .failure(let error):
                viewModel.errorMessage = "Couldn't open document picker. Please try again."
                print("Document picker error: \(error)")
            }
        }
        .photosPicker(isPresented: $showPhotosPicker, selection: $selectedPhotoItems, matching: .any(of: [.images, .videos]), photoLibrary: .shared())
        .onChange(of: selectedPhotoItems) { items in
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
                            // Sanitize any path separators that can appear in itemIdentifier
                            let rawName = (item.itemIdentifier ?? UUID().uuidString).replacingOccurrences(of: "/", with: "_")
                            let fileName = "\(rawName).\(ext)"
                            let type = contentType?.identifier ?? (ext == "mp4" ? "video/mp4" : ext == "mov" ? "video/quicktime" : ext == "png" ? "image/png" : "image/jpeg")
                            await viewModel.uploadFileDirectly(to: task, data: data, fileName: fileName, fileType: type)
                        }
                    } catch {
                        viewModel.errorMessage = "Couldn't load selected media. Please try again."
                        print("PhotosPicker load error: \(error)")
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
        .alert("Upload complete", isPresented: Binding<Bool>(
            get: { viewModel.uploadSuccessMessage != nil },
            set: { _ in viewModel.uploadSuccessMessage = nil }
        )) {
            Button("OK") { }
        } message: {
            Text(viewModel.uploadSuccessMessage ?? "")
        }
        .confirmationDialog("Delete attachment?", isPresented: Binding<Bool>(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        ), titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let a = pendingDelete { Task { await viewModel.deleteAttachment(a, for: task) }; pendingDelete = nil }
            }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("This will permanently remove the file for everyone.")
        }
        .sheet(isPresented: Binding<Bool>(
            get: { renameTarget != nil },
            set: { if !$0 { renameTarget = nil } }
        )) {
            NavigationView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Rename File").font(.headline)
                    TextField("File name", text: $newFileName)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .textFieldStyle(.roundedBorder)
                    Spacer()
                }
                .padding()
                .navigationBarItems(leading: Button("Cancel") { renameTarget = nil }, trailing: Button("Save") {
                    if let target = renameTarget {
                        Task { await viewModel.renameAttachment(target, newFileName: newFileName, for: task) }
                    }
                    renameTarget = nil
                }.disabled(newFileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
            }
            .presentationDetents([.height(220)])
            .onAppear {
                if let t = renameTarget { newFileName = t.fileName }
            }
        }
    }

    // MARK: - Photos grid (for Task Log tab)
    static func photosGrid(_ viewModel: TaskDetailViewModel, showGallery: Binding<Bool>, initialGalleryIndex: Binding<Int>) -> some View {
        let imageAttachments = viewModel.taskAttachments.filter { isImageType($0.fileType) }
        return VStack(alignment: .leading, spacing: 8) {
            if imageAttachments.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "photo.on.rectangle").foregroundColor(.secondary)
                    Text("No photos yet").foregroundColor(.secondary).font(.footnote)
                    Spacer()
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
                                initialGalleryIndex.wrappedValue = idx
                                showGallery.wrappedValue = true
                            }
                    }
                }
            }
        }
    }

    private func attachmentCard(_ attachment: TaskAttachment, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if isImageType(attachment.fileType) {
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
                    Button(action: { viewModel.downloadAttachment(attachment) }) {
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
        .compositingGroup()
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(colorScheme == .dark ? Color.white.opacity(0.06) : Color.clear, lineWidth: 1)
        )
        .onTapGesture {
            initialGalleryIndex = index
            showGallery = true
        }
        .contextMenu {
            Button { initialGalleryIndex = index; showGallery = true } label: { Label("Preview", systemImage: "eye") }
            Button { viewModel.downloadAttachment(attachment) } label: { Label("Download", systemImage: "arrow.down.circle") }
            Button {
                renameTarget = attachment
                newFileName = attachment.fileName
            } label: { Label("Rename", systemImage: "pencil") }
            Divider()
            Button(role: .destructive) { pendingDelete = attachment } label: { Label("Delete", systemImage: "trash") }
        }
    }

    // MARK: - Skeleton Card
    private struct SkeletonAttachmentCard: View {
        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.systemGray5))
                    .frame(height: 100)
                    .shimmer()
                VStack(alignment: .leading, spacing: 6) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(.systemGray5))
                        .frame(height: 12)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(.systemGray5))
                        .frame(width: 80, height: 10)
                }
                .padding(8)
            }
            .frame(width: 160)
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
        }
    }

    // Shimmer moved to file scope below for reuse

    private func fileIcon(for fileType: String) -> String {
        switch fileType.lowercased() {
        case let type where type.contains("image"): return "photo.fill"
        case let type where type.contains("pdf"): return "doc.fill"
        case let type where type.contains("video"): return "video.fill"
        case let type where type.contains("audio"): return "music.note"
        case let type where type.contains("zip"), let type where type.contains("archive"): return "archivebox.fill"
        case let type where type.contains("text"): return "doc.text.fill"
        default: return "doc.fill"
        }
    }

    private func fileIconColor(for fileType: String) -> Color {
        switch fileType.lowercased() {
        case let type where type.contains("image"): return .green
        case let type where type.contains("pdf"): return .red
        case let type where type.contains("video"): return .purple
        case let type where type.contains("audio"): return .orange
        case let type where type.contains("zip"), let type where type.contains("archive"): return .brown
        case let type where type.contains("text"): return .blue
        default: return .gray
        }
    }
}

// MARK: - File Type Helpers
private func isImageType(_ fileType: String) -> Bool {
    let t = fileType.lowercased()
    if t.contains("image") { return true } // standard MIME like image/jpeg
    // Handle iOS UTType identifiers coming from PhotosPicker (e.g., "public.jpeg")
    return t.contains("public.jpeg")
        || t.contains("public.png")
        || t.contains("public.heic")
        || t.contains("public.heif")
        || t.contains("public.tiff")
        || t.contains("com.microsoft.bmp")
        || t.contains("com.compuserve.gif")
}

// MARK: - Thumbnail that resolves signed URL if needed
struct AttachmentThumbnailView: View {
    let attachment: TaskAttachment
    let viewModel: TaskDetailViewModel
    @State private var url: URL?
    @State private var thumbnail: UIImage?
    @State private var showShimmer: Bool = true

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let image = thumbnail {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .onAppear { showShimmer = false }
                } else {
                    Rectangle()
                        .fill(Color(.systemGray6))
                        .shimmer()
                        .task { await loadThumbnail(target: geo.size) }
                        .onAppear { Task { await loadThumbnail(target: geo.size) } }
                }
            }
        }
        .task { await resolveURL() }
    }

    private func resolveURL() async {
        if url != nil { return }
        // Prefer server-resized thumbnail URL to reduce egress
        if let thumb = await viewModel.getThumbnailURL(for: attachment, targetSize: CGSize(width: 160, height: 160)) {
            await MainActor.run { url = thumb }
            return
        }
        if let best = await viewModel.getBestAttachmentURLForPreview(attachment) {
            await MainActor.run { url = best }
        }
    }

    private func loadThumbnail(target: CGSize) async {
        if let image = thumbnail { return }
        // Ensure preview URL is available first
        if url == nil {
            if let best = await viewModel.getBestAttachmentURLForPreview(attachment) {
                await MainActor.run { url = best }
            }
        }
        guard let previewURL = url else { return }
        let size = CGSize(width: max(90, target.width), height: max(90, target.height))
        let image = await AttachmentPreviewCache.shared.thumbnail(for: attachment, previewURL: previewURL, targetSize: size)
        if let image = image {
            await MainActor.run { self.thumbnail = image }
        }
    }
}

// MARK: - Shared Shimmer
private struct ShimmerModifier: ViewModifier {
    @State private var phase: CGFloat = -120
    func body(content: Content) -> some View {
        content
            .overlay(
                LinearGradient(
                    gradient: Gradient(colors: [Color.white.opacity(0.0), Color.white.opacity(0.35), Color.white.opacity(0.0)]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .blendMode(.plusLighter)
                .mask(content)
                .offset(x: phase)
            )
            .onAppear {
                withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) {
                    phase = 120
                }
            }
    }
}

private extension View {
    func shimmer() -> some View { modifier(ShimmerModifier()) }
}


