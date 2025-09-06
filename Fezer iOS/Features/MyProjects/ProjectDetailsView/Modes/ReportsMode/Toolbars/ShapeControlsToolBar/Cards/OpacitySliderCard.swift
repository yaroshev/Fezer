import SwiftUI

struct OpacitySliderCard: View {
    @Binding var opacity: Double
    var body: some View {
        VStack {
            Spacer(minLength: 0)
            Slider(value: $opacity, in: 0...1)
                .rotationEffect(.degrees(-90))
                .frame(width: 120, height: 36) // 36 matches ToolbarIconButton width
                .accentColor(.accentColor)
            Spacer(minLength: 0)
        }
        .frame(width: 36, height: 140) // 36 matches button, 140 for touch area
    }
} 