import SwiftUI

/// Hairline: invisible on the leading side, ramps up sooner than before,
/// peaks left of the trailing edge, then fades out before the screen edge.
struct HomeRowSeparatorFade: View {
    var body: some View {
        let edge = Color(uiColor: .separator)
        Rectangle()
            .fill(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .clear, location: 0.38),
                        .init(color: edge, location: 0.74),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(maxWidth: .infinity)
            .frame(height: 1)
    }
}
