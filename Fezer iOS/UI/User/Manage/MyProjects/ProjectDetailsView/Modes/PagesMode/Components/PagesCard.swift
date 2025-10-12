import SwiftUI
import UIKit
import PDFKit

struct PagesCard: View {
    let model: PagesDisplayModel
    let cardWidth: CGFloat
    let action: () -> Void
    var longPressAction: (() -> Void)? = nil
    var onMove: (() -> Void)? = nil

    @State private var thumbnail: Image? = nil
    @State private var isLoading = false
    @State private var showEditCue = false
    private let blueprintService = BlueprintService()
    @StateObject private var pinManager = AlignmentPinManager.shared

    var body: some View {
        Button(action: {
            action()
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }) {
            ZStack(alignment: .bottomLeading) {
                // Thumbnail
                thumbnailView
                    .frame(width: cardWidth, height: 80)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                
                // Text overlay with gradient background
                VStack(spacing: 0) {
                    Spacer()
                    HStack {
                        Text(model.blueprint.displayName)
                            .font(.caption2)
                            .fontWeight(.medium)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                            .foregroundColor(.white)
                            .shadow(color: .black.opacity(0.3), radius: 1, x: 0, y: 1)
                        Spacer()
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(
                        LinearGradient(
                            colors: [Color.black.opacity(0), Color.black.opacity(0.6)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                
                // Selection indicator
                if model.isSelected {
                    VStack {
                        HStack {
                            Spacer()
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.accentColor)
                                .background(Color.white)
                                .clipShape(Circle())
                                .shadow(color: .black.opacity(0.2), radius: 2, x: 0, y: 1)
                        }
                        Spacer()
                    }
                    .padding(8)
                }

                // Alignment status dot (top-left)
                VStack {
                    HStack {
                        // Small circle representing alignment quality
                        Circle()
                            .fill(pinManager.getAlignmentQuality(for: model.blueprint.id).color)
                            .frame(width: 10, height: 10)
                            .shadow(radius: 1)
                        Spacer()
                    }
                    Spacer()
                }
                .padding(8)
            }
            .frame(width: cardWidth, height: 80)
            .shadow(color: .black.opacity(0.08), radius: 3, x: 0, y: 2)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(action: {
                onMove?()
            }) {
                Label("Move to Phase", systemImage: "arrow.up.arrow.down")
            }
            
            Button(action: {
                longPressAction?()
            }) {
                Label("View Revisions", systemImage: "square.stack.3d.up")
            }
        }
        .task { await loadThumbnail() }
    }

    @ViewBuilder
    private var thumbnailView: some View {
        if let thumb = thumbnail {
            thumb
                .resizable()
                .scaledToFill()
        } else if isLoading {
            ZStack {
                Color(.secondarySystemBackground)
                ProgressView()
                    .scaleEffect(0.8)
            }
        } else {
            ZStack {
                Color(.secondarySystemBackground)
                Image(systemName: "photo")
                    .font(.title3)
                    .foregroundColor(.secondary)
            }
        }
    }

    private func loadThumbnail() async {
        guard thumbnail == nil, !isLoading else { return }
        isLoading = true
        do {
            let url = try await blueprintService.getCachedFileURL(for: model.blueprint)
            if model.blueprint.isPDF {
                if let doc = PDFDocument(url: url), let page = doc.page(at: 0) {
                    let size = CGSize(width: 256, height: 256)
                    let img = page.thumbnail(of: size, for: .cropBox)
                    await MainActor.run { thumbnail = Image(uiImage: img) }
                }
            } else {
                let data: Data
                if url.isFileURL {
                    data = try Data(contentsOf: url)
                } else {
                    let (remoteData, _) = try await URLSession.shared.data(from: url)
                    data = remoteData
                }
                if let ui = UIImage(data: data) {
                    await MainActor.run { thumbnail = Image(uiImage: ui) }
                }
            }
        } catch {
            // ignore errors – fallback icon already in place
        }
        isLoading = false
    }
} 