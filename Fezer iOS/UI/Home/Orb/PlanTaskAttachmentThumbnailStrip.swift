import SwiftUI

struct PlanTaskAttachmentThumbnailStrip: View {
    @ObservedObject var viewModel: TaskDetailViewModel
    let attachments: [Obj]
    var onSelect: (Int) -> Void

    @State private var resolvedURLs: [String: URL] = [:]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(attachments.enumerated()), id: \.1.id) { index, attachment in
                    GalleryThumbnailCell(
                        attachment: attachment,
                        url: resolvedURLs[urlKey(attachment)],
                        isSelected: false
                    )
                    .onTapGesture {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        onSelect(index)
                    }
                    .task(id: attachment.id) { await resolveURL(for: attachment) }
                }
            }
        }
    }

    private func urlKey(_ attachment: Obj) -> String {
        attachment.filePath ?? attachment.id.uuidString
    }

    private func resolveURL(for attachment: Obj) async {
        let key = urlKey(attachment)
        if resolvedURLs[key] != nil { return }
        if let url = await viewModel.getBestAttachmentURLForPreview(attachment) {
            await MainActor.run { resolvedURLs[key] = url }
        }
    }
}
