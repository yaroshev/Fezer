import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Presents photo library, camera, and document import for adding content to the orb thread from the home/map FAB.
struct AssistMessageAttachmentSheets: ViewModifier {
    @ObservedObject var orbViewModel: OrbViewModel
    @Binding var isPresentingMenu: Bool
    /// Direct picker triggers bypassing the confirmationDialog (used by the FAB bubble menu).
    var directPhotoTrigger: Binding<Bool> = .constant(false)
    var directCameraTrigger: Binding<Bool> = .constant(false)
    var directFileTrigger: Binding<Bool> = .constant(false)

    @State private var showPhotoLibrary = false
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var showCamera = false
    @State private var showDocumentImporter = false

    func body(content: Content) -> some View {
        content
            .confirmationDialog("Add to message", isPresented: $isPresentingMenu, titleVisibility: .visible) {
                Button("Photo Library") { showPhotoLibrary = true }
                Button("Take Photo") { showCamera = true }
                Button("Choose File") { showDocumentImporter = true }
                Button("Cancel", role: .cancel) {}
            }
            .onChange(of: directPhotoTrigger.wrappedValue) { _, v in
                if v { showPhotoLibrary = true; directPhotoTrigger.wrappedValue = false }
            }
            .onChange(of: directCameraTrigger.wrappedValue) { _, v in
                if v { showCamera = true; directCameraTrigger.wrappedValue = false }
            }
            .onChange(of: directFileTrigger.wrappedValue) { _, v in
                if v { showDocumentImporter = true; directFileTrigger.wrappedValue = false }
            }
        .photosPicker(
            isPresented: $showPhotoLibrary,
            selection: $selectedPhotoItems,
            maxSelectionCount: max(1, orbViewModel.maxPendingPhotos - orbViewModel.pendingPhotos.count),
            matching: .images,
            photoLibrary: .shared()
        )
        .onChange(of: selectedPhotoItems) { _, new in
            guard !new.isEmpty else { return }
            for item in new {
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        await MainActor.run {
                            orbViewModel.stagePendingPhoto(image)
                        }
                    }
                }
            }
            selectedPhotoItems = []
        }
            .fullScreenCover(isPresented: $showCamera) {
                CameraImagePicker(
                    sourceType: .camera,
                    useFrontCamera: false,
                    onImageSelected: { image in
                        orbViewModel.stagePendingPhoto(image)
                    },
                    onCancel: nil
                )
            }
            .fileImporter(
                isPresented: $showDocumentImporter,
                allowedContentTypes: [.item],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    let name = url.lastPathComponent
                    orbViewModel.addDocumentAttachment(displayName: name, url: url)
                case .failure:
                    break
                }
            }
    }
}

extension View {
    func assistMessageAttachmentSheets(
        orbViewModel: OrbViewModel,
        isPresentingMenu: Binding<Bool>,
        directPhotoTrigger: Binding<Bool> = .constant(false),
        directCameraTrigger: Binding<Bool> = .constant(false),
        directFileTrigger: Binding<Bool> = .constant(false)
    ) -> some View {
        modifier(AssistMessageAttachmentSheets(
            orbViewModel: orbViewModel,
            isPresentingMenu: isPresentingMenu,
            directPhotoTrigger: directPhotoTrigger,
            directCameraTrigger: directCameraTrigger,
            directFileTrigger: directFileTrigger
        ))
    }

    /// Photo / camera / files for **orb plan task thread** via the home bottom bar (+).
    func taskChatOrbAttachmentSheets(
        orbViewModel: OrbViewModel,
        isPresentingMenu: Binding<Bool>,
        directPhotoTrigger: Binding<Bool> = .constant(false),
        directCameraTrigger: Binding<Bool> = .constant(false),
        directFileTrigger: Binding<Bool> = .constant(false)
    ) -> some View {
        modifier(OrbTaskChatAttachmentSheets(
            orbViewModel: orbViewModel,
            isPresentingMenu: isPresentingMenu,
            directPhotoTrigger: directPhotoTrigger,
            directCameraTrigger: directCameraTrigger,
            directFileTrigger: directFileTrigger
        ))
    }
}

// MARK: - Orb task thread (home bar)

private struct OrbTaskChatAttachmentSheets: ViewModifier {
    @ObservedObject var orbViewModel: OrbViewModel
    @Binding var isPresentingMenu: Bool
    var directPhotoTrigger: Binding<Bool> = .constant(false)
    var directCameraTrigger: Binding<Bool> = .constant(false)
    var directFileTrigger: Binding<Bool> = .constant(false)

    @State private var showPhotoLibrary = false
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var showCamera = false
    @State private var showDocumentImporter = false

    func body(content: Content) -> some View {
        content
            .confirmationDialog("Add to task", isPresented: $isPresentingMenu, titleVisibility: .visible) {
                Button("Photo Library") { showPhotoLibrary = true }
                Button("Take Photo") { showCamera = true }
                Button("Choose File") { showDocumentImporter = true }
                Button("Cancel", role: .cancel) {}
            }
            .onChange(of: directPhotoTrigger.wrappedValue) { _, v in
                if v { showPhotoLibrary = true; directPhotoTrigger.wrappedValue = false }
            }
            .onChange(of: directCameraTrigger.wrappedValue) { _, v in
                if v { showCamera = true; directCameraTrigger.wrappedValue = false }
            }
            .onChange(of: directFileTrigger.wrappedValue) { _, v in
                if v { showDocumentImporter = true; directFileTrigger.wrappedValue = false }
            }
            .photosPicker(
                isPresented: $showPhotoLibrary,
                selection: $selectedPhotoItems,
                matching: .any(of: [.images, .videos]),
                photoLibrary: .shared()
            )
            .onChange(of: selectedPhotoItems) { _, items in
                guard !items.isEmpty, orbViewModel.orbTaskChatFocusedTask != nil else {
                    selectedPhotoItems.removeAll()
                    return
                }
                let taskVM = orbViewModel.taskChatDetailVM
                let cap = TaskDetailViewModel.maxAttachmentsPerMessage
                let room = max(0, cap - taskVM.attachments.count)
                let slice = Array(items.prefix(room))
                if items.count > room {
                    Task { @MainActor in
                        taskVM.errorMessage = "You can attach up to \(cap) files per message."
                    }
                }
                for item in slice {
                    Task {
                        do {
                            if let data = try await item.loadTransferable(type: Data.self) {
                                let contentType = item.supportedContentTypes.first
                                let ext: String
                                switch contentType?.identifier {
                                case "public.jpeg": ext = "jpg"
                                case "public.png": ext = "png"
                                case "com.compuserve.gif": ext = "gif"
                                case "public.tiff": ext = "tiff"
                                case "com.microsoft.bmp": ext = "bmp"
                                case "public.heic": ext = "heic"
                                case "public.heif": ext = "heif"
                                case "public.mpeg-4": ext = "mp4"
                                case "com.apple.quicktime-movie": ext = "mov"
                                default:
                                    if contentType?.conforms(to: .image) == true { ext = "jpg" }
                                    else if contentType?.conforms(to: .movie) == true { ext = "mp4" }
                                    else { ext = "dat" }
                                }
                                let rawName = (item.itemIdentifier ?? UUID().uuidString).replacingOccurrences(of: "/", with: "_")
                                let fileName = "\(rawName).\(ext)"
                                let type = contentType?.identifier
                                    ?? (ext == "mp4" ? "video/mp4" : ext == "mov" ? "video/quicktime" : ext == "png" ? "image/png" : "image/jpeg")
                                await MainActor.run {
                                    taskVM.addAttachment(data: data, fileName: fileName, fileType: type)
                                }
                            }
                        } catch {
                            await MainActor.run {
                                taskVM.errorMessage = "Couldn't load selected media. Please try again."
                            }
                            debugLog("Orb task chat PhotosPicker load error: \(error)")
                        }
                    }
                }
                selectedPhotoItems.removeAll()
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraImagePicker(
                    sourceType: .camera,
                    useFrontCamera: false,
                    onImageSelected: { image in
                        guard let data = image.jpegData(compressionQuality: 0.85),
                              orbViewModel.orbTaskChatFocusedTask != nil
                        else { return }
                        let name = "camera_\(Int(Date().timeIntervalSince1970)).jpg"
                        Task { @MainActor in
                            orbViewModel.taskChatDetailVM.addAttachment(data: data, fileName: name, fileType: "image/jpeg")
                        }
                    },
                    onCancel: nil
                )
            }
            .fileImporter(
                isPresented: $showDocumentImporter,
                allowedContentTypes: [.item],
                allowsMultipleSelection: true
            ) { result in
                guard orbViewModel.orbTaskChatFocusedTask != nil else { return }
                let taskVM = orbViewModel.taskChatDetailVM
                switch result {
                case .success(let urls):
                    let cap = TaskDetailViewModel.maxAttachmentsPerMessage
                    let room = max(0, cap - taskVM.attachments.count)
                    let slice = Array(urls.prefix(room))
                    if urls.count > room {
                        Task { @MainActor in
                            taskVM.errorMessage = "You can attach up to \(cap) files per message."
                        }
                    }
                    for url in slice {
                        let started = url.startAccessingSecurityScopedResource()
                        defer { if started { url.stopAccessingSecurityScopedResource() } }
                        do {
                            let data = try Data(contentsOf: url)
                            let uti = UTType(filenameExtension: url.pathExtension)
                            let type = uti?.identifier ?? "application/octet-stream"
                            let name = url.lastPathComponent
                            Task { @MainActor in
                                taskVM.addAttachment(data: data, fileName: name, fileType: type)
                            }
                        } catch {
                            Task { @MainActor in
                                taskVM.errorMessage = "Couldn't read selected file. Please try again."
                            }
                            debugLog("Orb task chat document read error: \(error)")
                        }
                    }
                case .failure(let error):
                    Task { @MainActor in
                        taskVM.errorMessage = "Couldn't open document picker. Please try again."
                    }
                    debugLog("Orb task chat document picker error: \(error)")
                }
            }
    }
}
