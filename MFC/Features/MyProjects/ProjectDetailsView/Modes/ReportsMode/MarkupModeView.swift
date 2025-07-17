import SwiftUI

public struct MarkupModeView: View {
    // Reuse the existing view model from the environment
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel

    public init() {}

    public var body: some View {
        // Directly present the ReportModeView — the sole interaction surface for Markup (now Report) mode
        ReportModeView()
            .environmentObject(detailsViewModel)
            .transition(.opacity)
    }
} 