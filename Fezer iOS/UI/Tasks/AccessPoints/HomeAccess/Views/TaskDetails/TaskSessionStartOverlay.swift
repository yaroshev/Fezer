import SwiftUI
import UIKit

/// Full-screen card overlay (same visual language as `WorkspacePickerOverlay` / `profileCardStyle`).
struct TaskSessionStartOverlay: View {
    @Binding var isPresented: Bool
    let taskTitle: String
    @Binding var workDescription: String
    @Binding var selectedPhotos: [UIImage]
    @Binding var isSubmitting: Bool
    var onStart: () -> Void

    @State private var showPhotoPicker = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary
    @State private var animateIn = false
    @State private var keyboardBottomOverlap: CGFloat = 0
    @FocusState private var descriptionFocused: Bool

    private var keyboardVisible: Bool { keyboardBottomOverlap > 0 }

    private let tint = Color(hex: "1D9E75")
    private let deep = Color(hex: "085041")

    private var trimmed: String { workDescription.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canStart: Bool { !trimmed.isEmpty }

    var body: some View {
        GeometryReader { geo in
            let edgeInset: CGFloat = 20
            let cardMaxWidth = min(400, geo.size.width - edgeInset * 2)

            let keyboardBottomInset = keyboardBottomOverlap > 0 ? keyboardBottomOverlap + 12 : 0

            ZStack {
                Rectangle()
                    .fill(.thinMaterial)
                    .overlay { Color.black.opacity(0.18) }
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        backdropTapped()
                    }
                    .accessibilityLabel(keyboardVisible ? "Dismiss keyboard" : "Close")
                    .opacity(animateIn ? 1 : 0)

                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    sessionCard(maxWidth: cardMaxWidth)
                        .scaleEffect(animateIn ? 1 : 0.94, anchor: .center)
                        .opacity(animateIn ? 1 : 0)
                        .offset(y: animateIn ? 0 : 28)
                    Spacer(minLength: keyboardBottomInset)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
        }
        // Same as end overlay: avoid double keyboard inset when presented in `fullScreenCover`.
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
    }

    private func sessionCard(maxWidth cardMaxWidth: CGFloat) -> some View {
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

            Text("Please describe what you will be doing.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .contentShape(Rectangle())
                .onTapGesture { dismissKeyboardOnly() }

            TextEditor(text: $workDescription)
                .focused($descriptionFocused)
                .scrollContentBackground(.hidden)
                .font(.body)
                .frame(minHeight: 120, maxHeight: 200)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.tertiarySystemFill))
                )
                .padding(.horizontal, 16)
                .padding(.bottom, 12)

            photoRow
                .padding(.horizontal, 16)
                .padding(.bottom, 16)

            Divider()
                .onTapGesture { dismissKeyboardOnly() }

            bottomBar
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
        }
        .frame(maxWidth: cardMaxWidth, alignment: .leading)
        .profileCardStyle()
    }

    private var bottomBar: some View {
        HStack(alignment: .center, spacing: 16) {
            Button {
                dismissIfAllowed()
                descriptionFocused = false
                UIApplication.shared.dismissKeyboard()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(Color(.tertiarySystemFill))
                    )
            }
            .buttonStyle(.plain)
            .disabled(isSubmitting)
            .accessibilityLabel("Close")

            Spacer(minLength: 0)
                .contentShape(Rectangle())
                .onTapGesture { dismissKeyboardOnly() }

            Button {
                guard canStart, !isSubmitting else { return }
                descriptionFocused = false
                UIApplication.shared.dismissKeyboard()
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                onStart()
            } label: {
                Group {
                    if isSubmitting {
                        ProgressView()
                            .tint(.white)
                            .frame(minWidth: 72, minHeight: 20)
                    } else {
                        Text("Start")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 12)
                .background(
                    LinearGradient(
                        colors: [tint, deep],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Capsule()
                )
                .opacity(canStart && !isSubmitting ? 1 : (isSubmitting ? 1 : 0.45))
            }
            .buttonStyle(.plain)
            .disabled(!canStart || isSubmitting)
            .accessibilityLabel("Start session")
        }
    }

    private func dismissKeyboardOnly() {
        descriptionFocused = false
        UIApplication.shared.dismissKeyboard()
    }

    /// Dimmed backdrop: dismiss keyboard first when it’s up; otherwise close (same look, no extra chrome).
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
