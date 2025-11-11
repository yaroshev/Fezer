import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct TaskChatFullScreenView: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel

    @Environment(\..colorScheme) private var colorScheme

    @State private var inputBubbleHeight: CGFloat = 44
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var showDocumentPicker: Bool = false
    @State private var showCameraPicker: Bool = false

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        if let pinned = viewModel.pinnedMessageIds.first, let target = viewModel.taskUpdates.first(where: { $0.id == pinned }) {
                            HStack(spacing: 8) {
                                Image(systemName: "pin.fill").foregroundColor(.orange)
                                Text(target.content ?? "Pinned message").lineLimit(1).font(.footnote)
                                Spacer()
                                Button("Jump") { withAnimation { proxy.scrollTo(target.id, anchor: .center) } }
                                    .font(.caption)
                            }
                            .padding(10)
                            .background(Color(.systemGray6))
                            .cornerRadius(10)
                            .padding(.horizontal, 16)
                        }
                        if viewModel.isLoading { loadingView } else {
                            TaskChatSection(viewModel: viewModel)
                                .padding(.top, 12)
                        }
                    }
                    .scrollTargetLayout()
                    .frame(maxWidth: .infinity, alignment: .top)
                    .padding(.bottom, inputBubbleHeight + 24)
                }
                .defaultScrollAnchor(.bottom)
                .scrollIndicators(.visible)
                .refreshable { await viewModel.loadTaskData(for: task) }
            }

            TaskInlineCommentInput(
                task: task,
                viewModel: viewModel,
                colorScheme: colorScheme,
                inputBubbleHeight: $inputBubbleHeight,
                selectedPhotoItems: $selectedPhotoItems,
                showDocumentPicker: $showDocumentPicker,
                showCameraPicker: $showCameraPicker
            )
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Chat")
        .navigationBarTitleDisplayMode(.inline)
        // Attach pickers and uploads so the composer menu works in chat
        .fileImporter(isPresented: $showDocumentPicker, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                for url in urls {
                    let started = url.startAccessingSecurityScopedResource()
                    defer { if started { url.stopAccessingSecurityScopedResource() } }
                    do {
                        let data = try Data(contentsOf: url)
                        let uti = UTType(filenameExtension: url.pathExtension)
                        let type = uti?.identifier ?? "application/octet-stream"
                        Task {
                            await viewModel.uploadFileDirectly(to: task, data: data, fileName: url.lastPathComponent, fileType: type)
                        }
                    } catch {
                        viewModel.errorMessage = "Couldn't read selected file. Please try again."
                        print("Document read error: \(error)")
                    }
                }
            case .failure(let error):
                viewModel.errorMessage = "Couldn't open document picker. Please try again."
                print("Document picker error: \(error)")
            }
        }
        .onChange(of: selectedPhotoItems) { items in
            for item in items {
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
                            let type = contentType?.identifier ?? (ext == "mp4" ? "video/mp4" : ext == "mov" ? "video/quicktime" : ext == "png" ? "image/png" : "image/jpeg")
                            await viewModel.uploadFileDirectly(to: task, data: data, fileName: fileName, fileType: type)
                        }
                    } catch {
                        viewModel.errorMessage = "Couldn't load selected media. Please try again."
                        print("PhotosPicker load error: \(error)")
                    }
                }
            }
            selectedPhotoItems.removeAll()
        }
        .sheet(isPresented: $showCameraPicker) {
            ImagePicker(sourceType: .camera) { image in
                if let data = image.jpegData(compressionQuality: 0.85) {
                    let fileName = "camera_\(Int(Date().timeIntervalSince1970)).jpg"
                    Task {
                        await viewModel.uploadFileDirectly(to: task, data: data, fileName: fileName, fileType: "image/jpeg")
                    }
                }
            }
        }
        .onAppear {
            Task { await viewModel.loadTaskData(for: task) }
        }
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
                .tint(.orange)
            Text("Loading chat...")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 200)
    }
}




