import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct LocationDetailSheet: View {
    let location: LocationWithProgress
    @ObservedObject var viewModel: LocationViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var drawings: [LocationDrawing] = []
    @State private var isLoadingDrawings = true
    @State private var showFilePicker = false
    @State private var showImagePicker = false
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var previewURL: URL?
    @State private var previewFileName: String = ""
    @State private var showPreview = false
    @State private var drawingToDelete: LocationDrawing?
    
    @State private var locationTasks: [TaskDetailed] = []
    @State private var isLoadingTasks = true
    @State private var showCreateTask = false

    private var breadcrumb: [LocationWithProgress] {
        viewModel.breadcrumb(for: location.id)
    }

    private var childCount: Int { location.childCount }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    headerCard
                    if location.totalTasks > 0 { progressCard }
                    tasksSection
                    attachmentsSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 40)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(location.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
                        Text("Done").fontWeight(.medium)
                    }
                }
            }
            .task {
                await loadDrawings()
                await loadTasks()
            }
            .sheet(isPresented: $showFilePicker) {
                DocumentPicker(types: [.pdf, .png, .jpeg, .image]) { urls in
                    for url in urls {
                        Task { await importFile(from: url) }
                    }
                }
            }
            .photosPicker(
                isPresented: $showImagePicker,
                selection: $selectedPhotoItems,
                maxSelectionCount: 10,
                matching: .images
            )
            .onChange(of: selectedPhotoItems) { _, items in
                for item in items {
                    Task { await importPhoto(item) }
                }
                selectedPhotoItems = []
            }
            .fullScreenCover(isPresented: $showPreview) {
                filePreview
            }
            .alert("Remove File", isPresented: .init(
                get: { drawingToDelete != nil },
                set: { if !$0 { drawingToDelete = nil } }
            )) {
                Button("Remove", role: .destructive) {
                    if let d = drawingToDelete {
                        Task {
                            await viewModel.deleteDrawing(id: d.id, locationId: location.id)
                            await loadDrawings()
                        }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This file will be permanently removed.")
            }
        }
    }

    // MARK: - Header Card

    private var headerCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: location.locationTypeEnum.icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(location.locationTypeEnum.color, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(location.name)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                    if !breadcrumb.isEmpty {
                        Text(breadcrumb.dropLast().map(\.name).joined(separator: " › "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
            }

            Divider()
            HStack(spacing: 16) {
                if let code = location.code, !code.isEmpty {
                    detailPill(label: "Code", value: code)
                }
                detailPill(label: "Type", value: location.locationTypeEnum.displayName)
                if childCount > 0 {
                    detailPill(label: "Children", value: "\(childCount)")
                }
                if location.geometryX != nil {
                    HStack(spacing: 4) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.green)
                        Text("On Blueprint")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.green)
                    }
                }
                Spacer()
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func detailPill(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Color(.tertiaryLabel))
                .textCase(.uppercase)
            Text(value)
                .font(.system(size: 13, weight: .medium))
        }
    }

    // MARK: - Progress Card

    private var progressCard: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Tasks")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Text("\(location.completedTasks)/\(location.totalTasks)")
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color(.systemGray5))
                        .frame(height: 6)
                    Capsule()
                        .fill(progressColor)
                        .frame(width: max(0, geo.size.width * location.progressPercent / 100), height: 6)
                }
            }
            .frame(height: 6)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var progressColor: Color {
        let p = location.progressPercent
        if p >= 100 { return .green }
        if p >= 50 { return .blue }
        return .orange
    }

    // MARK: - Tasks
    
    private var tasksSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Tasks")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button {
                    showCreateTask = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(Color.accentColor)
                }
            }
            
            if isLoadingTasks {
                HStack {
                    Spacer()
                    ProgressView()
                        .padding(.vertical, 16)
                    Spacer()
                }
            } else if locationTasks.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 24))
                        .foregroundStyle(.quaternary)
                    Text("No tasks at this location")
                        .font(.subheadline)
                        .foregroundStyle(Color(.tertiaryLabel))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            } else {
                ForEach(locationTasks) { task in
                    LocationTaskRow(task: task)
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .sheet(isPresented: $showCreateTask) {
            CreateTaskSheet(
                project: ProjectManager.shared.projects.first { $0.id == location.projectId },
                locationId: location.id,
                onTaskCreated: {
                    Task { await loadTasks() }
                }
            )
        }
    }
    
    // MARK: - Attachments

    private var attachmentsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Files")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                attachMenu
            }

            if isLoadingDrawings {
                HStack {
                    Spacer()
                    ProgressView()
                        .padding(.vertical, 24)
                    Spacer()
                }
            } else if drawings.isEmpty {
                emptyAttachments
            } else {
                fileGrid
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var attachMenu: some View {
        Menu {
            Button { showImagePicker = true } label: {
                Label("Photos", systemImage: "photo.on.rectangle")
            }
            Button { showFilePicker = true } label: {
                Label("Files", systemImage: "doc")
            }
        } label: {
            Image(systemName: "plus.circle.fill")
                .font(.system(size: 22))
                .foregroundStyle(Color.accentColor)
        }
    }

    private var emptyAttachments: some View {
        VStack(spacing: 8) {
            Image(systemName: "doc.on.doc")
                .font(.system(size: 28))
                .foregroundStyle(.quaternary)
            Text("No files attached")
                .font(.subheadline)
                .foregroundStyle(Color(.tertiaryLabel))
            Text("Add PDFs, blueprints, or photos")
                .font(.caption)
                .foregroundStyle(.quaternary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    private var fileGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
            ForEach(drawings) { drawing in
                FileCard(drawing: drawing, viewModel: viewModel) {
                    Task { await openPreview(drawing) }
                } onDelete: {
                    drawingToDelete = drawing
                }
            }
        }
    }

    @ViewBuilder
    private var filePreview: some View {
        NavigationStack {
            Group {
                if let url = previewURL {
                    if previewFileName.lowercased().hasSuffix(".pdf") {
                        StandardizedPDFPreview(url: url, fileName: previewFileName)
                    } else {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image):
                                image.resizable().scaledToFit()
                            case .failure:
                                Image(systemName: "exclamationmark.triangle")
                                    .font(.largeTitle)
                                    .foregroundStyle(.secondary)
                            default:
                                ProgressView()
                            }
                        }
                    }
                } else {
                    ProgressView("Loading...")
                }
            }
            .navigationTitle(previewFileName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { showPreview = false } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    // MARK: - Actions

    private func loadTasks() async {
        isLoadingTasks = true
        do {
            locationTasks = try await LocationService.shared.fetchTasksForLocation(locationId: location.id)
        } catch {
            locationTasks = []
        }
        isLoadingTasks = false
    }
    
    private func loadDrawings() async {
        isLoadingDrawings = true
        await viewModel.loadDrawings(for: location.id)
        drawings = viewModel.drawingsCache[location.id] ?? []
        isLoadingDrawings = false
    }

    private func importFile(from url: URL) async {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }

        guard let data = try? Data(contentsOf: url) else { return }
        let fileName = url.lastPathComponent
        await viewModel.uploadDrawing(locationId: location.id, data: data, fileName: fileName)
        await loadDrawings()
    }

    private func importPhoto(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        let fileName = "photo_\(UUID().uuidString.prefix(8)).jpg"
        await viewModel.uploadDrawing(locationId: location.id, data: data, fileName: fileName)
        await loadDrawings()
    }

    private func openPreview(_ drawing: LocationDrawing) async {
        previewFileName = drawing.fileName
        previewURL = await viewModel.signedURL(for: drawing.filePath)
        showPreview = true
    }
}

// MARK: - File Card

private struct FileCard: View {
    let drawing: LocationDrawing
    @ObservedObject var viewModel: LocationViewModel
    let onTap: () -> Void
    let onDelete: () -> Void

    @State private var thumbnailURL: URL?

    private var isPDF: Bool {
        drawing.fileType.contains("pdf")
    }

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(.systemGray6))
                        .frame(height: 80)

                    if isPDF {
                        Image(systemName: "doc.richtext")
                            .font(.system(size: 28))
                            .foregroundStyle(.red.opacity(0.7))
                    } else if let url = thumbnailURL {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image):
                                image.resizable().scaledToFill()
                                    .frame(height: 80)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            default:
                                ProgressView().scaleEffect(0.7)
                            }
                        }
                    } else {
                        Image(systemName: "photo")
                            .font(.system(size: 24))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(height: 80)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                Text(drawing.name)
                    .font(.system(size: 10, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(.primary)

                Text(fileSizeString)
                    .font(.system(size: 9))
                    .foregroundStyle(Color(.tertiaryLabel))
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive, action: onDelete) {
                Label("Remove", systemImage: "trash")
            }
        }
        .task {
            if !isPDF {
                thumbnailURL = await viewModel.signedURL(for: drawing.filePath)
            }
        }
    }

    private var fileSizeString: String {
        let kb = drawing.fileSize / 1024
        if kb > 1024 {
            return String(format: "%.1f MB", Double(kb) / 1024.0)
        }
        return "\(kb) KB"
    }
}

// MARK: - Location Task Row

private struct LocationTaskRow: View {
    let task: TaskDetailed
    
    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(task.priority.priorityColor)
                .frame(width: 8, height: 8)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(1)
                    .strikethrough(task.status == .completed)
                
                HStack(spacing: 6) {
                    Text(task.status.displayName)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(task.status == .completed ? .green : .secondary)
                    
                    if let assignee = task.assignedFullName {
                        Text("•")
                            .font(.system(size: 11))
                            .foregroundStyle(.quaternary)
                        Text(assignee)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            
            Spacer()
            
            if let due = task.dueDate {
                Text(due, style: .date)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(task.isOverdue ? .red : Color(.tertiaryLabel))
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(Color(.systemGray6).opacity(0.5), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

// MARK: - Document Picker

struct DocumentPicker: UIViewControllerRepresentable {
    let types: [UTType]
    let onPick: ([URL]) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        picker.allowsMultipleSelection = true
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: ([URL]) -> Void
        init(onPick: @escaping ([URL]) -> Void) { self.onPick = onPick }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onPick(urls)
        }
    }
}
