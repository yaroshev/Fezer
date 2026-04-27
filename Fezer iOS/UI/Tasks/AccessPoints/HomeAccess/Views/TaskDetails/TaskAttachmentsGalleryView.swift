import SwiftUI
import UIKit

// MARK: - Full-screen Attachments Gallery
struct AttachmentsGalleryView: View {
    let viewModel: TaskDetailViewModel
    let attachments: [Obj]
    let initialIndex: Int

    @State private var selection: Int
    @State private var resolvedURLs: [String: URL] = [:]

    init(viewModel: TaskDetailViewModel, attachments: [Obj], initialIndex: Int) {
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
                            AttachmentPage(attachment: attachment, url: resolvedURLs[attachment.filePath ?? attachment.id.uuidString])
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
                            GalleryThumbnailCell(attachment: attachment, url: resolvedURLs[attachment.filePath ?? attachment.id.uuidString], isSelected: index == selection)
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
                    Button(action: { viewModel.downloadAttachment(attachment) }) {
                        Image(systemName: "arrow.down.circle")
                    }
                }
            }
        }
    }

    private var currentAttachment: Obj? {
        guard attachments.indices.contains(selection) else { return nil }
        return attachments[selection]
    }

    private var currentTitle: String {
        if let a = currentAttachment { return a.fileName ?? a.name }
        return "Attachments"
    }

    private func resolveURL(for attachment: Obj) async {
        let key = attachment.filePath ?? attachment.id.uuidString
        if resolvedURLs[key] != nil { return }
        if let url = await viewModel.getBestAttachmentURLForPreview(attachment) {
            await MainActor.run { resolvedURLs[key] = url }
        }
    }
}

struct AttachmentPage: View {
    let attachment: Obj
    let url: URL?

    private var isImage: Bool { isImageType(attachment.fileType ?? "") }
    private var isPDF: Bool { (attachment.fileType ?? "").lowercased().contains("pdf") }

    var body: some View {
        Group {
            if isImage {
                ZoomableRemoteImage(url: url)
            } else if isPDF, let url = url {
                StandardizedPDFPreview(url: url, fileName: attachment.fileName ?? attachment.name)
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

struct GalleryThumbnailCell: View {
    let attachment: Obj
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

// MARK: - File Type Helpers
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
