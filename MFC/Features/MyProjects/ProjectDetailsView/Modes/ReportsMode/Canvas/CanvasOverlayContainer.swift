/// CanvasOverlayContainer.swift
/// ---------------------------
/// SwiftUI bridge around `CanvasOverlayView` so we can insert it into overlay stacks.

import SwiftUI

struct CanvasOverlayContainer: UIViewRepresentable {
    let viewModel: ReportsModeViewModel
    let projectId: UUID

    func makeUIView(context: Context) -> CanvasOverlayView {
        return CanvasOverlayView(viewModel: viewModel, projectId: projectId)
    }

    func updateUIView(_ uiView: CanvasOverlayView, context: Context) {
        // Keep reference to updated viewModel state
        uiView.updateWith(viewModel: viewModel)
    }
} 