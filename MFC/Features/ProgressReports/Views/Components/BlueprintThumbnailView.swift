import SwiftUI
import QuickLookThumbnailing

/// Displays a thumbnail preview for a blueprint using the on-disk cached file if available.
/// Falls back to a generic document icon while loading or on failure.
struct BlueprintThumbnailView: View {
    let blueprint: Blueprint
    @EnvironmentObject private var viewModel: ProjectDetailsViewModel
    @State private var image: UIImage? = nil
    @State private var isLoading = false

    // MARK: - Body
    var body: some View {
        Group {
            if let uiImage = image {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.secondary.opacity(0.08))
                    if isLoading {
                        ProgressView()
                    } else {
                        Image(systemName: "doc.richtext")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .frame(width: 60, height: 40)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .onAppear(perform: loadThumbnail)
    }

    // MARK: - Thumbnail generation
    private func loadThumbnail() {
        guard image == nil, !isLoading else { return }
        isLoading = true
        Task {
            do {
                // 1️⃣ Obtain local file URL (downloads once if missing)
                let localURL = try await ProjectAssetCache.shared.localURL(for: blueprint) {
                    try await viewModel.blueprintServiceAccess.getCachedFileURL(for: blueprint)
                }

                // 2️⃣ Generate thumbnail using QuickLook (works for PDFs & images)
                let request = QLThumbnailGenerator.Request(
                    fileAt: localURL,
                    size: CGSize(width: 180, height: 180),
                    scale: UIScreen.main.scale,
                    representationTypes: .all
                )
                let rep = try await withCheckedThrowingContinuation { (cont: CheckedContinuation<QLThumbnailRepresentation, Error>) in
                    QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { rep, err in
                        if let rep = rep { cont.resume(returning: rep) }
                        else { cont.resume(throwing: err ?? NSError(domain: "thumb", code: -1)) }
                    }
                }

                await MainActor.run { self.image = rep.uiImage }
            } catch {
                // Silently ignore, placeholder stays in place
                print("[BlueprintThumbnail] Failed to load thumbnail: \(error)")
            }
            await MainActor.run { self.isLoading = false }
        }
    }
} 