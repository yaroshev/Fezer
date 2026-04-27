import SwiftUI
import UIKit

// MARK: - ImagePicker

struct ImagePicker: UIViewControllerRepresentable {
    enum Source { case camera, photoLibrary }
    let sourceType: UIImagePickerController.SourceType
    let onImagePicked: (UIImage) -> Void

    init(sourceType: Source, onImagePicked: @escaping (UIImage) -> Void) {
        switch sourceType {
        case .camera:
            self.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        case .photoLibrary:
            self.sourceType = .photoLibrary
        }
        self.onImagePicked = onImagePicked
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        init(parent: ImagePicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImagePicked(image) }
            picker.dismiss(animated: true)
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { picker.dismiss(animated: true) }
    }
}

// MARK: - CameraImagePicker (full-screen / sheet; dismisses hosting presentation)

/// UIImagePickerController wrapper used by orb attachment flows (`AssistMessageAttachmentSheets`).
struct CameraImagePicker: View {
    @Environment(\.dismiss) private var dismiss

    let sourceType: UIImagePickerController.SourceType
    let useFrontCamera: Bool
    let onImageSelected: (UIImage) -> Void
    var onCancel: (() -> Void)?

    var body: some View {
        CameraImagePickerRepresentable(
            sourceType: sourceType,
            useFrontCamera: useFrontCamera,
            onFinished: { result in
                switch result {
                case .picked(let image):
                    onImageSelected(image)
                case .cancelled:
                    onCancel?()
                }
                dismiss()
            }
        )
        .ignoresSafeArea()
    }
}

private enum CameraImagePickerResult {
    case picked(UIImage)
    case cancelled
}

private struct CameraImagePickerRepresentable: UIViewControllerRepresentable {
    let sourceType: UIImagePickerController.SourceType
    let useFrontCamera: Bool
    let onFinished: (CameraImagePickerResult) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinished: onFinished)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        let available: UIImagePickerController.SourceType
        if sourceType == .camera, UIImagePickerController.isSourceTypeAvailable(.camera) {
            available = .camera
            picker.cameraDevice = useFrontCamera ? .front : .rear
        } else if UIImagePickerController.isSourceTypeAvailable(.photoLibrary) {
            available = .photoLibrary
        } else {
            available = .camera
        }
        picker.sourceType = available
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinished: (CameraImagePickerResult) -> Void

        init(onFinished: @escaping (CameraImagePickerResult) -> Void) {
            self.onFinished = onFinished
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                onFinished(.picked(image))
            } else {
                onFinished(.cancelled)
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinished(.cancelled)
        }
    }
}
