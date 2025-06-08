import SwiftUI
import UIKit

struct ProfileImagePicker: UIViewControllerRepresentable {
    @Binding var selectedImage: UIImage?
    @Environment(\.dismiss) var dismiss
    
    var sourceType: UIImagePickerController.SourceType
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = context.coordinator
        picker.allowsEditing = true
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ProfileImagePicker
        
        init(_ parent: ProfileImagePicker) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let editedImage = info[.editedImage] as? UIImage {
                parent.selectedImage = editedImage
            } else if let originalImage = info[.originalImage] as? UIImage {
                parent.selectedImage = originalImage
            }
            
            parent.dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

struct ProfileImagePickerActionSheet: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var selectedImage: UIImage?
    
    func body(content: Content) -> some View {
        content
            .confirmationDialog("Select Photo", isPresented: $isPresented, titleVisibility: .visible) {
                Button("Camera") {
                    showImagePicker(sourceType: .camera)
                }
                
                Button("Photo Library") {
                    showImagePicker(sourceType: .photoLibrary)
                }
                
                Button("Cancel", role: .cancel) { }
            }
    }
    
    private func showImagePicker(sourceType: UIImagePickerController.SourceType) {
        // This will be handled by the parent view
    }
}

extension View {
    func profileImagePickerActionSheet(isPresented: Binding<Bool>, selectedImage: Binding<UIImage?>) -> some View {
        modifier(ProfileImagePickerActionSheet(isPresented: isPresented, selectedImage: selectedImage))
    }
} 