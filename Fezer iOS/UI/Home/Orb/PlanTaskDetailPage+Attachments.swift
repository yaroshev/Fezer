import SwiftUI
import PhotosUI

extension PlanTaskDetailPage {
    // MARK: - Attachments

    @ViewBuilder
    var planAttachmentsThumbnailStrip: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .center, spacing: 8) {
                    Text("FILES")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .tracking(0.5)
                    Spacer(minLength: 0)
                }

                let showAttachmentLoading =
                    !planAttachmentsFirstLoadDone
                    || (planAttachmentsVM.isLoadingAttachments && planAttachmentsVM.taskAttachments.isEmpty)

                if showAttachmentLoading {
                    planFilesRow {
                        HStack(spacing: 8) {
                            ProgressView()
                                .scaleEffect(0.85)
                            Text("Loading…")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                            planFilesAddButton
                        }
                    }
                } else if !planAttachmentsVM.taskAttachments.isEmpty {
                    planFilesRow {
                        HStack(alignment: .center, spacing: 10) {
                            PlanTaskAttachmentThumbnailStrip(
                                viewModel: planAttachmentsVM,
                                attachments: planAttachmentsVM.taskAttachments,
                                onSelect: { index in
                                    planAttachmentsGalleryIndex = index
                                    showPlanAttachmentsGallery = true
                                }
                            )
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id(task.id)

                            planFilesAddButton
                        }
                    }
                } else {
                    planFilesRow {
                        HStack(spacing: 8) {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 14))
                                .foregroundStyle(.tertiary)
                            Text("No files yet")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                            planFilesAddButton
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("No task files")
                }
            }

            if planAttachmentsVM.isUploadingAttachment {
                ProgressView("Uploading…")
                    .padding(12)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    @ViewBuilder
    var planFilesAddButton: some View {
        if planCanAddTaskFile {
            Menu {
                Button {
                    showPlanAddFilePhotosPicker = true
                } label: {
                    Label("Photos", systemImage: "photo")
                }
                Button {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        showPlanAddFileCamera = true
                    }
                } label: {
                    Label("Camera", systemImage: "camera")
                }
                Button {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        showPlanAddFileDocumentPicker = true
                    }
                } label: {
                    Label("Documents", systemImage: "doc")
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Add file")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(
                    LinearGradient(
                        colors: [tint, tint.opacity(0.82)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Capsule()
                )
                .overlay {
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                }
            }
            .accessibilityLabel("Add photos, camera capture, or documents")
        }
    }

    var planCanAddTaskFile: Bool {
        guard let me = authManager.currentUser?.id else { return false }
        if task.createdBy == me { return true }
        if task.assignedTo == me { return true }
        return participantsVM.participants.contains { $0.userId == me }
    }

    func planFilesRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(contextCardInactiveSurface)
            }
    }

    func handlePlanPickedMediaItem(_ item: PhotosPickerItem) async {
        do {
            guard let payload = try await planPickedMediaPayload(from: item) else { return }
            await planAttachmentsVM.uploadFileDirectly(
                to: task.asTaskDetailed(),
                data: payload.data,
                fileName: payload.fileName,
                fileType: payload.mimeType
            )
        } catch {
            await MainActor.run {
                planAttachmentsVM.errorMessage = "Couldn't load selected media. Please try again."
            }
        }
    }

    func planPickedMediaPayload(from item: PhotosPickerItem) async throws -> PlanPickedMediaPayload? {
        guard let data = try await item.loadTransferable(type: Data.self) else { return nil }

        let contentType = item.supportedContentTypes.first
        let ext = PlanPickerMediaInfo.fileExtension(for: contentType)
        let rawName = (item.itemIdentifier ?? UUID().uuidString).replacingOccurrences(of: "/", with: "_")
        let fileName = rawName + "." + ext
        let mimeType = PlanPickerMediaInfo.mimeType(for: contentType, fallbackExtension: ext)

        return PlanPickedMediaPayload(data: data, fileName: fileName, mimeType: mimeType)
    }
}
