import SwiftUI
import UIKit

/// Task detail entry: card overlay + `TaskDetailViewModel` session start.
struct StartSessionSheet: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel
    @Binding var isPresented: Bool

    @State private var workDescription: String = ""
    @State private var selectedPhotos: [UIImage] = []
    @State private var isSubmitting = false

    var body: some View {
        TaskSessionStartOverlay(
            isPresented: $isPresented,
            taskTitle: task.title,
            workDescription: $workDescription,
            selectedPhotos: $selectedPhotos,
            isSubmitting: $isSubmitting,
            onStart: {
                isSubmitting = true
                let photos = selectedPhotos
                let note = workDescription.trimmingCharacters(in: .whitespacesAndNewlines)
                Task {
                    await viewModel.startTaskSession(for: task, sessionNote: note, beforePhotos: photos)
                    await MainActor.run {
                        isSubmitting = false
                        isPresented = false
                    }
                }
            }
        )
        .onAppear {
            workDescription = ""
            selectedPhotos = []
            isSubmitting = false
        }
    }
}
