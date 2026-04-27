import SwiftUI

/// No press dim/scale; keeps toolbar disks feeling immediate (avoids any extra hit-through delay).
struct HomeTopChromeInstantButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}
