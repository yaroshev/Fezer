import SwiftUI

struct ToolbarIconButton: View {
    let systemName: String
    let color: Color
    let size: CGFloat
    var background: Color? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size, weight: .semibold))
                .foregroundColor(color)
                .frame(width: 36, height: 36)
                .background(
                    background.map { RoundedRectangle(cornerRadius: 12).fill($0) }
                )
        }
        .buttonStyle(PlainButtonStyle())
        .padding(.horizontal, 2)
    }
} 