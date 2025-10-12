import SwiftUI

public struct ClearModeToggleButton: View {
    @Binding var activeMode: ProjectInteractionMode
    @State private var previousMode: ProjectInteractionMode? = nil
    var isEnabled: Bool = true
    var isBlurred: Bool = false
    
    public init(activeMode: Binding<ProjectInteractionMode>, isEnabled: Bool = true, isBlurred: Bool = false) {
        _activeMode = activeMode
        self.isEnabled = isEnabled
        self.isBlurred = isBlurred
    }
    
    private var isClearMode: Bool { activeMode == .clear }
    
    // Helper to measure text width
    private func textWidth(_ text: String, font: UIFont) -> CGFloat {
        let attributes = [NSAttributedString.Key.font: font]
        let size = (text as NSString).size(withAttributes: attributes)
        return ceil(size.width)
    }
    
    public var body: some View {
        // Use GeometryReader to get dynamic width for the word
        let word = isClearMode ? "Show" : "Clear"
        let font = UIFont.boldSystemFont(ofSize: 17)
        let wordWidth = textWidth(word, font: font)
        let circleDiameter: CGFloat = 32
        let pillHeight: CGFloat = 36
        let horizontalPadding: CGFloat = 12
        let pillWidth = circleDiameter + wordWidth + horizontalPadding * 2
        let slideDistance = pillWidth - circleDiameter - horizontalPadding
        
        VStack {
            Spacer()
            HStack {
                Button(action: toggleMode) {
                    ZStack(alignment: .leading) {
                        // Pill background
                        RoundedRectangle(cornerRadius: pillHeight / 2, style: .continuous)
                            .fill(.regularMaterial)
                            .frame(width: pillWidth, height: pillHeight)
                            .shadow(color: .black.opacity(0.15), radius: 2, x: 0, y: 1)
                        // Word (left or right)
                        HStack {
                            if isClearMode {
                                Spacer(minLength: 0)
                                Text("Show")
                                    .font(.system(size: 17, weight: .bold))
                                    .foregroundColor(.primary)
                                    .frame(width: wordWidth, alignment: .trailing)
                                    .padding(.trailing, horizontalPadding)
                            } else {
                                Text("Clear")
                                    .font(.system(size: 17, weight: .bold))
                                    .foregroundColor(.primary)
                                    .frame(width: wordWidth, alignment: .leading)
                                    .padding(.leading, horizontalPadding)
                                Spacer(minLength: 0)
                            }
                        }
                        .frame(width: pillWidth - circleDiameter, height: pillHeight)
                        // Sliding circle
                        Circle()
                            .fill(isEnabled ? Color.accentColor : Color(.systemGray3))
                            .frame(width: circleDiameter, height: circleDiameter)
                            .overlay(
                                Image(systemName: "eye")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(.white)
                            )
                            .shadow(color: .black.opacity(0.10), radius: 2, x: 0, y: 1)
                            .offset(x: isClearMode ? slideDistance : 0)
                            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isClearMode)
                        // Blur overlay when blurred
                        if isBlurred {
                            RoundedRectangle(cornerRadius: pillHeight / 2, style: .continuous)
                                .fill(.ultraThinMaterial)
                                .frame(width: pillWidth, height: pillHeight)
                                .transition(.opacity)
                        }
                    }
                    .frame(width: pillWidth, height: pillHeight)
                }
                .buttonStyle(.plain)
                .disabled(!isEnabled || isBlurred)
                Spacer()
            }
            .padding(.leading, 20)
            .padding(.bottom, 28)
        }
    }
    
    private func toggleMode() {
        guard isEnabled else { return }
        withAnimation {
            if isClearMode {
                activeMode = previousMode ?? .reports
            } else {
                previousMode = activeMode
                activeMode = .clear
            }
        }
    }
}

#if DEBUG
#Preview {
    struct Demo: View {
        @State private var mode: ProjectInteractionMode = .reports
        @State private var enabled: Bool = true
        var body: some View {
            VStack(spacing: 24) {
                ClearModeToggleButton(activeMode: $mode, isEnabled: enabled)
                Toggle("Enabled", isOn: $enabled)
                    .padding()
            }
            .padding()
            .background(Color(.systemBackground))
            .ignoresSafeArea()
        }
    }
    return Demo()
}
#endif 