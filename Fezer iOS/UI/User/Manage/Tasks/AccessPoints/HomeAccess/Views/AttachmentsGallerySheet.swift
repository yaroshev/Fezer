import SwiftUI

struct AttachmentsGallerySheet: View {
    @Environment(\.dismiss) private var dismiss
    let viewModel: TaskDetailViewModel
    let attachments: [TaskAttachment]
    let initialIndex: Int
    
    @State private var selection: Int
    @State private var resolvedURLs: [String: URL] = [:] // filePath -> URL
    @State private var imageURLs: [String: URL] = [:] // filePath -> sized image URL for viewer
    
    init(viewModel: TaskDetailViewModel, attachments: [TaskAttachment], initialIndex: Int) {
        self.viewModel = viewModel
        self.attachments = attachments
        self.initialIndex = min(max(0, initialIndex), attachments.count > 0 ? attachments.count - 1 : 0)
        _selection = State(initialValue: self.initialIndex)
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                ZStack {
                    Color(.systemBackground).ignoresSafeArea()
                    
                    if attachments.isEmpty {
                        Text("No attachments")
                            .foregroundColor(.secondary)
                    } else {
                        TabView(selection: $selection) {
                            ForEach(Array(attachments.enumerated()), id: \.1.id) { index, attachment in
                                AttachmentPage(attachment: attachment, url: imageURLs[attachment.filePath])
                                    .tag(index)
                                    .task { await resolveImageURL(for: attachment) }
                            }
                        }
                        .tabViewStyle(.page(indexDisplayMode: .automatic))
                    }
                }
                
                // Thumbnail strip
                if !attachments.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(attachments.enumerated()), id: \.1.id) { index, attachment in
                                ThumbnailCell(attachment: attachment, viewModel: viewModel, isSelected: index == selection)
                                    .onTapGesture { selection = index }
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
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { dismiss() }) { Image(systemName: "xmark") }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if let attachment = currentAttachment {
                        Button(action: { viewModel.downloadAttachment(attachment) }) { Image(systemName: "arrow.down.circle") }
                    }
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

    private func resolveImageURL(for attachment: TaskAttachment) async {
        if imageURLs[attachment.filePath] != nil { return }
        let maxDim: CGFloat = 2048
        if let url = await viewModel.getSizedImageURL(for: attachment, maxDimension: maxDim) {
            await MainActor.run { imageURLs[attachment.filePath] = url }
            return
        }
        if let url = await viewModel.getBestAttachmentURLForPreview(attachment) {
            await MainActor.run { imageURLs[attachment.filePath] = url }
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
                    Image(systemName: "doc")
                        .font(.system(size: 60))
                        .foregroundColor(.gray)
                    Text("Preview not available")
                        .font(.headline)
                        .foregroundColor(.secondary)
                    if let url = url {
                        Button("Open in Safari") { UIApplication.shared.open(url) }
                    }
                }
                .padding()
            }
        }
        .background(Color(.systemBackground))
    }
}

private struct ThumbnailCell: View {
    let attachment: TaskAttachment
    let viewModel: TaskDetailViewModel
    let isSelected: Bool
    @State private var thumb: UIImage?
    @State private var thumbURL: URL?

    var body: some View {
        ZStack {
            if let img = thumb {
                Image(uiImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Rectangle().fill(Color(.systemGray5))
                    .task { await loadThumb() }
                    .onAppear { Task { await loadThumb() } }
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
        )
    }

    private func loadThumb() async {
        if thumb != nil { return }
        if thumbURL == nil {
            thumbURL = await viewModel.getThumbnailURL(for: attachment, targetSize: CGSize(width: 56, height: 56))
        }
        guard let url = thumbURL else { return }
        let img = await AttachmentPreviewCache.shared.thumbnail(for: attachment, previewURL: url, targetSize: CGSize(width: 56, height: 56))
        if let img = img {
            await MainActor.run { self.thumb = img }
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

