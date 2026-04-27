import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Full-screen end-session card (matches `TaskSessionStartOverlay` chrome).
struct TaskSessionEndOverlay: View {
    @Binding var isPresented: Bool
    let taskTitle: String
    @Binding var workDone: String
    @Binding var challenges: String
    @Binding var markTaskComplete: Bool
    @Binding var selectedPhotos: [UIImage]
    @Binding var selectedDocuments: [WorkSessionEndDocument]
    @Binding var isSubmitting: Bool
    var requirePhotoOnEnd: Bool = false
    /// When true, marking complete sends the task to the **creator** for confirmation — comments + photos are required (not a separate warning surface).
    var submissionNotifiesCreator: Bool = false
    /// Task creator ending a session: show photos/documents for completion, all optional (unlike assignee → creator review).
    var allowOptionalCompletionAttachments: Bool = false
    var onEnd: () -> Void

    @State private var showPhotoPicker = false
    @State private var showDocumentImporter = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary
    @State private var animateIn = false
    @State private var keyboardBottomOverlap: CGFloat = 0
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case workDone, challenges
    }

    private var keyboardVisible: Bool { keyboardBottomOverlap > 0 }

    private let endTint = Color(hex: "C93434")
    private let endDeep = Color(hex: "7A1F1F")

    private var trimmedWork: String { workDone.trimmingCharacters(in: .whitespacesAndNewlines) }
    /// Staged photos + files when the flow can notify the creator, a photo is mandatory, or the creator may attach optionally.
    private var showAttachmentStaging: Bool {
        requirePhotoOnEnd || submissionNotifiesCreator || allowOptionalCompletionAttachments
    }
    /// Answering **Yes** to “fully complete” while the creator must confirm — need a photo **or** document.
    private var completionEvidenceRequired: Bool { markTaskComplete && submissionNotifiesCreator }
    /// Legacy / policy: must attach a photo before ending.
    private var legacyPhotoMandatory: Bool { requirePhotoOnEnd }
    private var canEnd: Bool {
        guard !trimmedWork.isEmpty else { return false }
        if legacyPhotoMandatory, selectedPhotos.isEmpty { return false }
        if completionEvidenceRequired, selectedPhotos.isEmpty, selectedDocuments.isEmpty { return false }
        return true
    }

    var body: some View {
        GeometryReader { geo in
            let edgeInset: CGFloat = 20
            let cardMaxWidth = min(400, geo.size.width - edgeInset * 2)
            let keyboardBottomInset = keyboardBottomOverlap > 0 ? keyboardBottomOverlap + 12 : 0
            let scrollMaxHeight = max(180, geo.size.height - keyboardBottomInset - 200)

            ZStack {
                Rectangle()
                    .fill(.thinMaterial)
                    .overlay { Color.black.opacity(0.18) }
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { backdropTapped() }
                    .accessibilityLabel(keyboardVisible ? "Dismiss keyboard" : "Close")
                    .opacity(animateIn ? 1 : 0)

                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    sessionCard(maxWidth: cardMaxWidth, scrollMaxHeight: scrollMaxHeight)
                        .scaleEffect(animateIn ? 1 : 0.94, anchor: .center)
                        .opacity(animateIn ? 1 : 0)
                        .offset(y: animateIn ? 0 : 28)
                    Spacer(minLength: keyboardBottomInset)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
        }
        // `fullScreenCover` also applies keyboard safe-area; we already inset via `keyboardBottomOverlap`.
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .onKeyboardBottomOverlap($keyboardBottomOverlap)
        .onAppear {
            animateIn = false
            DispatchQueue.main.async {
                withAnimation(.spring(response: 0.48, dampingFraction: 0.78, blendDuration: 0)) {
                    animateIn = true
                }
            }
        }
        .sheet(isPresented: $showPhotoPicker) {
            MultiImagePicker(sourceType: imagePickerSourceType) { images in
                selectedPhotos.append(contentsOf: images)
                showPhotoPicker = false
            }
        }
        .fileImporter(
            isPresented: $showDocumentImporter,
            allowedContentTypes: [.item],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                for url in urls {
                    let started = url.startAccessingSecurityScopedResource()
                    defer { if started { url.stopAccessingSecurityScopedResource() } }
                    guard let data = try? Data(contentsOf: url) else { continue }
                    let uti = UTType(filenameExtension: url.pathExtension)
                    let mime = uti?.identifier ?? "application/octet-stream"
                    selectedDocuments.append(
                        WorkSessionEndDocument(fileName: url.lastPathComponent, data: data, mimeType: mime)
                    )
                }
            case .failure:
                break
            }
        }
    }

    private func sessionCard(maxWidth cardMaxWidth: CGFloat, scrollMaxHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(taskTitle)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, 6)
                        .contentShape(Rectangle())
                        .onTapGesture { dismissKeyboardOnly() }

                    fieldLabel("Please describe what you have done.", required: true)
                    editor(
                        text: $workDone,
                        field: .workDone,
                        minHeight: 100,
                        maxHeight: 160
                    )

                    fieldLabel("What challenges did you encounter?", required: false)
                    editor(
                        text: $challenges,
                        field: .challenges,
                        minHeight: 80,
                        maxHeight: 140
                    )

                    completePicker

                    if submissionNotifiesCreator {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "bell.badge.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(Color.teal)
                            Text("When you mark complete, the task creator is notified to confirm your work.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                    }

                    if showAttachmentStaging {
                        VStack(alignment: .leading, spacing: 6) {
                            fieldLabelInline("Photos", required: legacyPhotoMandatory)
                            photoRow
                            fieldLabelInline("Documents", required: false)
                            documentRow
                            if submissionNotifiesCreator && markTaskComplete {
                                Text("Add at least one photo or document for the creator to review.")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 2)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 4)
                    }
                }
            }
            .frame(maxHeight: scrollMaxHeight)

            Divider()
                .onTapGesture { dismissKeyboardOnly() }

            bottomBar
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
        }
        .frame(maxWidth: cardMaxWidth, alignment: .leading)
        .profileCardStyle()
    }

    private func fieldLabel(_ text: String, required: Bool) -> some View {
        HStack(spacing: 6) {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if required {
                Text("Required")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.orange)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .contentShape(Rectangle())
        .onTapGesture { dismissKeyboardOnly() }
    }

    private func fieldLabelInline(_ text: String, required: Bool) -> some View {
        HStack(spacing: 6) {
            Text(text.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .kerning(0.5)
            if required {
                Text("Required")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.orange)
            }
        }
    }

    private func editor(text: Binding<String>, field: Field, minHeight: CGFloat, maxHeight: CGFloat) -> some View {
        TextEditor(text: text)
            .focused($focusedField, equals: field)
            .scrollContentBackground(.hidden)
            .font(.body)
            .frame(minHeight: minHeight, maxHeight: maxHeight)
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(.tertiarySystemFill))
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
    }

    private var completePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Is task fully complete?")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                completeChoiceChip(title: "No", isYes: false, isSelected: !markTaskComplete) {
                    markTaskComplete = false
                    dismissKeyboardOnly()
                }
                completeChoiceChip(title: "Yes", isYes: true, isSelected: markTaskComplete) {
                    markTaskComplete = true
                    dismissKeyboardOnly()
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, showAttachmentStaging ? 8 : 16)
    }

    /// Selected option uses a bright green (Yes) or red (No); unselected is neutral grey.
    private func completeChoiceChip(title: String, isYes: Bool, isSelected: Bool, action: @escaping () -> Void) -> some View {
        let yesActive = Color(hex: "22C55E")
        let noActive = Color(hex: "EF4444")
        let activeFill = isYes ? yesActive : noActive
        let inactiveFill = Color(uiColor: .systemGray4)
        let inactiveText = Color(uiColor: .secondaryLabel)

        return Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isSelected ? Color.white : inactiveText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isSelected ? activeFill : inactiveFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            isSelected ? Color.white.opacity(0.35) : Color(uiColor: .quaternaryLabel).opacity(0.4),
                            lineWidth: isSelected ? 2 : 1
                        )
                )
                .shadow(color: isSelected ? activeFill.opacity(0.45) : Color.clear, radius: isSelected ? 6 : 0, y: isSelected ? 2 : 0)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Task fully complete: \(title)")
    }

    private var bottomBar: some View {
        HStack(alignment: .center, spacing: 16) {
            Button {
                dismissIfAllowed()
                focusedField = nil
                UIApplication.shared.dismissKeyboard()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Color(.tertiarySystemFill)))
            }
            .buttonStyle(.plain)
            .disabled(isSubmitting)
            .accessibilityLabel("Close")

            Spacer(minLength: 0)
                .contentShape(Rectangle())
                .onTapGesture { dismissKeyboardOnly() }

            Button {
                guard canEnd, !isSubmitting else { return }
                focusedField = nil
                UIApplication.shared.dismissKeyboard()
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                onEnd()
            } label: {
                Group {
                    if isSubmitting {
                        ProgressView()
                            .tint(.white)
                            .frame(minWidth: 72, minHeight: 20)
                    } else {
                        Text("End")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 12)
                .background(
                    LinearGradient(
                        colors: [endTint, endDeep],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Capsule()
                )
                .opacity(canEnd && !isSubmitting ? 1 : (isSubmitting ? 1 : 0.45))
            }
            .buttonStyle(.plain)
            .disabled(!canEnd || isSubmitting)
            .accessibilityLabel("End session")
        }
    }

    private func dismissKeyboardOnly() {
        focusedField = nil
        UIApplication.shared.dismissKeyboard()
    }

    private func backdropTapped() {
        guard !isSubmitting else { return }
        if keyboardVisible {
            dismissKeyboardOnly()
            return
        }
        dismissIfAllowed()
    }

    private func dismissIfAllowed() {
        guard !isSubmitting else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
            animateIn = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            isPresented = false
        }
    }

    private var photoRow: some View {
        HStack(spacing: 10) {
            addPhotoButton(icon: "camera.fill") {
                imagePickerSourceType = .camera
                showPhotoPicker = true
            }
            addPhotoButton(icon: "photo.on.rectangle") {
                imagePickerSourceType = .photoLibrary
                showPhotoPicker = true
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(selectedPhotos.indices), id: \.self) { index in
                        photoThumb(index)
                    }
                }
            }
        }
    }

    private var documentRow: some View {
        HStack(spacing: 10) {
            Button {
                showDocumentImporter = true
            } label: {
                Image(systemName: "doc.badge.plus")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 44, height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color(.tertiarySystemFill))
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add document")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(selectedDocuments) { doc in
                        documentChip(doc)
                    }
                }
            }
        }
    }

    private func documentChip(_ doc: WorkSessionEndDocument) -> some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 4) {
                Image(systemName: "doc.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(.secondary)
                Text(doc.fileName)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .padding(6)
            .frame(width: 72, height: 52)
            .background(Color(.tertiarySystemFill))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            Button {
                withAnimation { selectedDocuments.removeAll { $0.id == doc.id } }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, Color.black.opacity(0.45))
            }
            .offset(x: 4, y: -4)
        }
    }

    private func addPhotoButton(icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Color.accentColor)
                .frame(width: 44, height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(.tertiarySystemFill))
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icon.contains("camera") ? "Take photo" : "Add from library")
    }

    private func photoThumb(_ index: Int) -> some View {
        ZStack(alignment: .topTrailing) {
            Image(uiImage: selectedPhotos[index])
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            Button {
                withAnimation { _ = selectedPhotos.remove(at: index) }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, Color.black.opacity(0.45))
            }
            .offset(x: 4, y: -4)
        }
    }
}
