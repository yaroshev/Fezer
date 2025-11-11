import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct TaskInlineCommentInput: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel
    let colorScheme: ColorScheme

    @Binding var inputBubbleHeight: CGFloat
    @Binding var selectedPhotoItems: [PhotosPickerItem]
    @Binding var showDocumentPicker: Bool
    @Binding var showCameraPicker: Bool

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 10) {
                TextField("Add a comment...", text: $viewModel.newCommentText, axis: .vertical)
                    .font(.body)
                    .lineLimit(1...4)
                    .textFieldStyle(.plain)
                if !viewModel.newCommentText.isEmpty {
                    Button(action: { Task { await viewModel.addComment(to: task) } }) {
                        if viewModel.isSubmittingComment {
                            ProgressView().scaleEffect(0.8).tint(.blue)
                        } else {
                            Image(systemName: "arrow.up.circle.fill").font(.title2).foregroundColor(.blue)
                        }
                    }
                    .disabled(viewModel.isSubmittingComment)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background((colorScheme == .dark ? Color(.secondarySystemBackground) : Color(.systemBackground)))
            .clipShape(Capsule())
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.25 : 0.08), radius: 6, x: 0, y: 2)
            .frame(minHeight: 44)
            .background(GeometryReader { proxy in Color.clear.preference(key: BubbleHeightKey.self, value: proxy.size.height) })
            .onPreferenceChange(BubbleHeightKey.self) { inputBubbleHeight = $0 }

            Menu {
                PhotosPicker(selection: $selectedPhotoItems, matching: .any(of: [.images, .videos]), photoLibrary: .shared()) { Label("Photos", systemImage: "photo") }
                Button { showCameraPicker = true } label: { Label("Camera", systemImage: "camera") }
                Button { showDocumentPicker = true } label: { Label("Documents", systemImage: "doc") }
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .foregroundColor(.blue)
                    .frame(width: inputBubbleHeight, height: inputBubbleHeight)
                    .accessibilityLabel("Add attachment")
            }
            // Picker presentation and upload handling are centralized in TaskAttachmentsSection to avoid duplicate presentations.
        }
    }
}

private struct BubbleHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 44
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}


