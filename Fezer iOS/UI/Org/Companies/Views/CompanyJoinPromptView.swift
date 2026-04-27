import SwiftUI

/// Presented when the user opens a legacy company invitation link.
/// V2 uses direct member adds instead of invitation tokens.
struct CompanyJoinPromptView: View {
    let token: String
    var onDismiss: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                Image(systemName: "link.badge.plus")
                    .font(.system(size: 48))
                    .foregroundStyle(.orange)

                Text("Invitation Links Retired")
                    .font(.title3.weight(.semibold))

                Text("This invitation link is no longer valid. Ask your team admin to add you directly from the company settings.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button {
                    onDismiss()
                    dismiss()
                } label: {
                    Text("Close")
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(Color(.tertiarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                Spacer()
            }
            .padding(24)
            .navigationTitle("Join Company")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { onDismiss(); dismiss() }
                }
            }
        }
    }
}
