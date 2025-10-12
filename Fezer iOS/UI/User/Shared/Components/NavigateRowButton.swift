import SwiftUI

struct NavigateRowButton: View {
    let title: String
    let description: String
    let systemImage: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 20) {
            RoundedRectangle(cornerRadius: 14)
                .fill(color)
                .frame(width: 56, height: 56)
                .overlay(
                    Image(systemName: systemImage)
                        .foregroundColor(.white)
                        .font(.system(size: 26, weight: .medium))
                )
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.primary)
                Text(description)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundColor(Color(UIColor.tertiaryLabel))
                .font(.system(size: 16, weight: .medium))
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(.systemGray6))
                .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        )
    }
}

