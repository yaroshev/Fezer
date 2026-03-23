import SwiftUI
import UIKit

struct EndSessionSheet: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel
    let sessionStart: Date
    let sessionNumber: Int

    @State private var comment = ""
    @State private var selectedPhotos: [UIImage] = []
    @State private var showPhotoPicker = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary
    @State private var isSubmitting = false
    @Environment(\.dismiss) private var dismiss

    private var canSubmit: Bool {
        if viewModel.requirePhotoOnEnd && selectedPhotos.isEmpty { return false }
        if viewModel.requireCommentOnEnd && comment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return false }
        return true
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    sessionSummary
                    photosSection
                    commentSection
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("End Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(isSubmitting)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { submit() }
                        .fontWeight(.semibold)
                        .disabled(!canSubmit || isSubmitting)
                }
            }
            .interactiveDismissDisabled(isSubmitting)
            .sheet(isPresented: $showPhotoPicker) {
                MultiImagePicker(sourceType: imagePickerSourceType) { images in
                    selectedPhotos.append(contentsOf: images)
                    showPhotoPicker = false
                }
            }
        }
    }

    // MARK: - Session Summary

    private var sessionSummary: some View {
        VStack(spacing: 6) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(formatDuration(from: sessionStart, to: context.date))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }

            Text("Session \(sessionNumber)")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    // MARK: - Photos

    private var photosSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("PHOTOS")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .kerning(0.5)

                if viewModel.requirePhotoOnEnd {
                    Text("Required")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.orange)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    cameraButton
                    galleryButton
                    ForEach(Array(selectedPhotos.indices), id: \.self) { index in
                        photoThumbnail(for: index)
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private var cameraButton: some View {
        Button {
            imagePickerSourceType = .camera
            showPhotoPicker = true
        } label: {
            VStack(spacing: 6) {
                Image(systemName: "camera.fill")
                    .font(.system(size: 20))
                Text("Camera")
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundColor(.blue)
            .frame(width: 80, height: 80)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(.tertiarySystemGroupedBackground))
            )
        }
        .buttonStyle(.plain)
    }

    private var galleryButton: some View {
        Button {
            imagePickerSourceType = .photoLibrary
            showPhotoPicker = true
        } label: {
            VStack(spacing: 6) {
                Image(systemName: "photo.on.rectangle")
                    .font(.system(size: 20))
                Text("Gallery")
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundColor(.blue)
            .frame(width: 80, height: 80)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(.tertiarySystemGroupedBackground))
            )
        }
        .buttonStyle(.plain)
    }

    private func photoThumbnail(for index: Int) -> some View {
        ZStack(alignment: .topTrailing) {
            Image(uiImage: selectedPhotos[index])
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 80, height: 80)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Button {
                let idx = index
                withAnimation { _ = selectedPhotos.remove(at: idx) }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 20))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, Color.black.opacity(0.5))
                    .shadow(radius: 2)
            }
            .offset(x: 6, y: -6)
        }
    }

    // MARK: - Comment

    private var commentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("NOTES")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .kerning(0.5)

                if viewModel.requireCommentOnEnd {
                    Text("Required")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.orange)
                }
            }

            TextEditor(text: $comment)
                .font(.body)
                .frame(minHeight: 100)
                .padding(10)
                .scrollContentBackground(.hidden)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(.tertiarySystemGroupedBackground))
                )
                .overlay(alignment: .topLeading) {
                    if comment.isEmpty {
                        Text("What did you work on?")
                            .font(.body)
                            .foregroundColor(Color(.placeholderText))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 18)
                            .allowsHitTesting(false)
                    }
                }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: - Actions

    private func submit() {
        isSubmitting = true
        let finalComment = comment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : comment
        let photos = selectedPhotos
        Task {
            await viewModel.endTaskSession(for: task, comment: finalComment, photos: photos)
            await MainActor.run {
                isSubmitting = false
                dismiss()
            }
        }
    }

    private func formatDuration(from start: Date, to end: Date) -> String {
        let interval = max(0, end.timeIntervalSince(start))
        let h = Int(interval) / 3600
        let m = (Int(interval) % 3600) / 60
        let s = Int(interval) % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%02d:%02d", m, s)
    }
}
