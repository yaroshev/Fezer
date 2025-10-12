import SwiftUI

/// Simple toast with animated green checkmark that auto fades.
struct SuccessToast: View {
    @State private var animate: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.green.opacity(0.9))
                .frame(width: 120, height: 120)
            Image(systemName: "checkmark")
                .font(.system(size: 60, weight: .bold))
                .foregroundColor(.white)
                .scaleEffect(animate ? 1 : 0.3)
                .opacity(animate ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                animate = true
            }
        }
    }
} 