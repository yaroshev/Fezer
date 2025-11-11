import SwiftUI

struct PillActionButton: View {
    let systemImage: String
    let title: String
    let tint: Color
    let isFilled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundColor(isFilled ? .white : tint)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(
                Capsule(style: .continuous)
                    .fill(isFilled ? tint : tint.opacity(0.12))
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(isFilled ? Color.clear : tint.opacity(0.25), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .shadow(color: Color.black.opacity(0.06), radius: 4, x: 0, y: 2)
    }
}


