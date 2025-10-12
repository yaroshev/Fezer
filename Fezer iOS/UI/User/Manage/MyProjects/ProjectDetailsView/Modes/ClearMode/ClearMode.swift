import SwiftUI

/// A placeholder overlay for **Clear** interaction mode.
/// It purposefully renders nothing – activating this mode essentially
/// hides auxiliary UI components while keeping the blueprint render visible.
public struct ClearModeView: View {
    public init() {}
    public var body: some View {
        Color.clear
            .ignoresSafeArea()
    }
}

#if DEBUG
#Preview {
    ClearModeView()
}
#endif
