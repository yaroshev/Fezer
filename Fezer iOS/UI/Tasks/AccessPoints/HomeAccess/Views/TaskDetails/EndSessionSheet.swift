import SwiftUI
import UIKit

/// Task detail entry: end-session card overlay (parity with `StartSessionSheet`).
struct EndSessionSheet: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel
    @Binding var isPresented: Bool
    /// Called after a session is ended successfully (e.g. continue into leave-task confirmation).
    var onSuccessfulEnd: (() -> Void)? = nil

    @State private var workDone = ""
    @State private var challenges = ""
    @State private var markTaskComplete = false
    @State private var selectedPhotos: [UIImage] = []
    @State private var selectedDocuments: [WorkSessionEndDocument] = []
    @State private var isSubmitting = false

    private var isCurrentUserTaskCreator: Bool {
        guard let me = AuthManager.shared.currentUser?.id else { return false }
        return task.createdBy == me
    }

    var body: some View {
        TaskSessionEndOverlay(
            isPresented: $isPresented,
            taskTitle: task.title,
            workDone: $workDone,
            challenges: $challenges,
            markTaskComplete: $markTaskComplete,
            selectedPhotos: $selectedPhotos,
            selectedDocuments: $selectedDocuments,
            isSubmitting: $isSubmitting,
            requirePhotoOnEnd: viewModel.requirePhotoOnEnd,
            submissionNotifiesCreator: task.createdBy != AuthManager.shared.currentUser?.id,
            allowOptionalCompletionAttachments: isCurrentUserTaskCreator,
            onEnd: {
                isSubmitting = true
                let photos = selectedPhotos
                let docs = selectedDocuments
                let done = workDone
                let ch = challenges
                let complete = markTaskComplete
                Task {
                    let ok = await viewModel.endTaskSession(
                        for: task,
                        workDone: done,
                        challenges: ch,
                        markTaskComplete: complete,
                        photos: photos,
                        documents: docs
                    )
                    await MainActor.run {
                        isSubmitting = false
                        if ok {
                            isPresented = false
                            onSuccessfulEnd?()
                        }
                    }
                }
            }
        )
        .onAppear {
            workDone = ""
            challenges = ""
            markTaskComplete = false
            selectedPhotos = []
            selectedDocuments = []
            isSubmitting = false
        }
    }
}
