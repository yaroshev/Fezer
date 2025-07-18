import SwiftUI

/// Visual representation of a single report draft used inside `DraftOverlayView`.
struct DraftCardView: View {
    let draft: ReportDraft
    var onEdit: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil

    private var annotationsCount: Int {
        draft.pageAnnotations.values.reduce(0) { $0 + $1.count }
    }

    private var pagesCount: Int { draft.pageAnnotations.keys.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Placeholder thumbnail – replace with first page snapshot later.
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.gray.opacity(0.2))
                .frame(height: 100)
                .overlay(
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 36))
                        .foregroundColor(.secondary)
                )

            Text(draft.title)
                .font(.headline)
                .lineLimit(1)

            HStack(spacing: 4) {
                Image(systemName: "doc.plaintext")
                Text("\(pagesCount) pgs")
            }
            .font(.footnote)
            .foregroundColor(.secondary)

            HStack(spacing: 4) {
                Image(systemName: "scribble.variable")
                Text("\(annotationsCount) annos")
            }
            .font(.footnote)
            .foregroundColor(.secondary)

            Text(draft.createdAt, style: .date)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.1))
        )
        .contextMenu {
            Button("Edit") { onEdit?() }
            Button("Delete", role: .destructive) { onDelete?() }
        }
    }
} 