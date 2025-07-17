import SwiftUI

/// Bottom toolbar for report markup mode, providing draft management and page grid toggle.
struct BottomDraftToolbar: View {
    var onNewDraft: () -> Void
    var onShowPages: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            // Draft selector (placeholder UI)
            Button {
                // future: present draft picker sheet
            } label: {
                HStack {
                    Text("Draft 1")
                    Image(systemName: "chevron.down")
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(.systemBackground).opacity(0.9))
                )
            }
            .buttonStyle(.plain)

            Button("New Draft", action: onNewDraft)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.accentColor)
                )
                .foregroundColor(.white)

            Spacer()

            Button(action: onShowPages) {
                Image(systemName: "square.grid.2x2")
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(.systemBackground).opacity(0.9))
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }
} 