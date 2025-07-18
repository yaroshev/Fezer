import SwiftUI

/// Collapsible chip that displays the active report type and draft title.
struct DraftInfoChip: View {
    let type: ReportType
    let draftTitle: String

    @State private var isCollapsed = false

    var body: some View {
        HStack(spacing: 6) {
            if !isCollapsed {
                Text(type.displayName)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(type.accentColor)
                    )

                Text(draftTitle)
                    .font(.caption)
                    .foregroundColor(.primary)
                    .lineLimit(1)
            } else {
                Image(systemName: "chevron.up")
                    .font(.caption)
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(radius: 1)
        )
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.2)) {
                isCollapsed.toggle()
            }
        }
    }
} 