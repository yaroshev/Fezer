import SwiftUI
import PDFKit

struct InteractiveFloorPlanView: View {
    @ObservedObject var viewModel: ProjectDetailViewModel
    
    var body: some View {
        // Blueprint Canvas
        ZStack {
            // Background
            Rectangle()
                .fill(Color(.systemGray6))
            
            // Content based on blueprint state
            Group {
                switch viewModel.blueprintState {
                case .empty:
                    EmptyBlueprintView(onAddBlueprint: viewModel.addBlueprintTapped)
                case .loading:
                    LoadingBlueprintView()
                case .loaded(let blueprints):
                    if let currentBlueprint = viewModel.currentBlueprint {
                        ActiveBlueprintView(
                            blueprint: currentBlueprint,
                            viewModel: viewModel
                        )
                    } else {
                        EmptyBlueprintView(onAddBlueprint: viewModel.addBlueprintTapped)
                    }
                case .error(let message):
                    ErrorBlueprintView(
                        message: message,
                        onRetry: { /* TODO: Add retry logic */ },
                        onAddBlueprint: viewModel.addBlueprintTapped
                    )
                }
            }
            
            // Overlay task dots when blueprints are loaded (temporarily disabled)
            // if viewModel.hasBlueprints {
            //     TaskDotsOverlay(viewModel: viewModel)
            // }
            
            // Floating Action Buttons - always visible
            FloatingActionButtons(viewModel: viewModel)
        }
        .frame(maxHeight: .infinity)
        .clipped(antialiased: false)
        .allowsHitTesting(true)
    }
}

// MARK: - Empty Blueprint View
struct EmptyBlueprintView: View {
    let onAddBlueprint: () -> Void
    
    var body: some View {
        VStack(spacing: 24) {
            // Icon
            Image(systemName: "doc.text.image")
                .font(.system(size: 80, weight: .light))
                .foregroundColor(.secondary)
            
            // Title & Description
            VStack(spacing: 8) {
                Text("No Blueprints Yet")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Text("Upload your first blueprint to start managing tasks spatially on your project site")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            
            // Add Blueprint Button
            Button(action: onAddBlueprint) {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                    Text("Add Blueprint")
                        .fontWeight(.semibold)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(
                    LinearGradient(
                        gradient: Gradient(colors: [Color.blue, Color.blue.opacity(0.8)]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .cornerRadius(16)
                .shadow(color: .blue.opacity(0.3), radius: 8, x: 0, y: 4)
            }
            .padding(.horizontal, 40)
        }
    }
}

// MARK: - Loading Blueprint View
struct LoadingBlueprintView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            
            Text("Loading blueprints...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - Error Blueprint View
struct ErrorBlueprintView: View {
    let message: String
    let onRetry: () -> Void
    let onAddBlueprint: () -> Void
    
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 60))
                .foregroundColor(.orange)
            
            VStack(spacing: 8) {
                Text("Error Loading Blueprints")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Text(message)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            
            HStack(spacing: 16) {
                Button("Retry", action: onRetry)
                    .foregroundColor(.blue)
                
                Button("Add Blueprint", action: onAddBlueprint)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .frame(height: 44)
                    .frame(maxWidth: .infinity)
                    .background(Color.blue)
                    .cornerRadius(12)
            }
            .padding(.horizontal, 40)
        }
    }
}

// MARK: - Active Blueprint View
struct ActiveBlueprintView: View {
    let blueprint: Blueprint
    @ObservedObject var viewModel: ProjectDetailViewModel
    @State private var pdfURL: URL?
    @State private var isLoadingPDF = false
    @State private var showRotationHint = true
    @State private var loadingProgress: Double = 0.0
    @State private var isOptimizing = false
    
    var body: some View {
        ZStack {
            if let url = pdfURL {
                // Critical fix: Ensure proper view routing based on blueprint type
                if blueprint.isPDF && !url.absoluteString.lowercased().contains(".jpg") && !url.absoluteString.lowercased().contains(".jpeg") && !url.absoluteString.lowercased().contains(".png") {
                    PDFKitView(url: url)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.white)
                        .cornerRadius(8)
                        .shadow(radius: 2)
                        .id("pdf-\(blueprint.id)") // Force recreation when blueprint changes
                } else if blueprint.isImage || url.absoluteString.lowercased().contains(".jpg") || url.absoluteString.lowercased().contains(".jpeg") || url.absoluteString.lowercased().contains(".png") || url.absoluteString.lowercased().contains(".dng") {
                    ImageKitView(url: url)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.white)
                        .cornerRadius(8)
                        .shadow(radius: 2)
                        .id("image-\(blueprint.id)") // Force recreation when blueprint changes
                } else {
                    // Fallback for unknown types
                    VStack(spacing: 16) {
                        Image(systemName: "doc.questionmark")
                            .font(.system(size: 60))
                            .foregroundColor(.orange)
                        
                        Text("Unsupported file type")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        
                        Text("Cannot display: \(blueprint.fileType)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                // Rotation hint overlay
                if showRotationHint {
                    VStack {
                        HStack {
                            Spacer()
                            VStack(spacing: 4) {
                                Image(systemName: "rotate.right")
                                    .font(.caption)
                                    .foregroundColor(.white)
                                    .padding(8)
                                    .background(Color.black.opacity(0.6))
                                    .clipShape(Circle())
                                    .rotationEffect(.degrees(showRotationHint ? 0 : 360))
                                    .animation(.easeInOut(duration: 2.0).repeatForever(autoreverses: false), value: showRotationHint)
                                
                                Text("Pinch to rotate")
                                    .font(.caption2)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.black.opacity(0.6))
                                    .cornerRadius(8)
                            }
                            .padding(.top, 10)
                            .padding(.trailing, 10)
                            .opacity(showRotationHint ? 1.0 : 0.0)
                            .animation(.easeInOut(duration: 0.5), value: showRotationHint)
                        }
                        Spacer()
                    }
                    .allowsHitTesting(false)
                    .onAppear {
                        // Hide hint after 5 seconds
                        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                            showRotationHint = false
                        }
                    }
                }
                
            } else if isLoadingPDF || isOptimizing {
                VStack(spacing: 16) {
                    if isOptimizing {
                        ProgressView(value: loadingProgress)
                            .frame(width: 200)
                            .scaleEffect(1.2)
                        
                        Text("Optimizing \(blueprint.displayName)...")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        Text("\(Int(loadingProgress * 100))%")
                            .font(.caption)
                            .foregroundColor(.blue)
                    } else {
                        ProgressView()
                            .scaleEffect(1.5)
                        
                        Text("Loading \(blueprint.displayName)...")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
            } else {
                // Fallback placeholder
                RoundedRectangle(cornerRadius: 15)
                    .stroke(Color.blue, lineWidth: 3)
                    .fill(Color.blue.opacity(0.05))
                    .frame(width: 350, height: 350)
                    .overlay(
                        VStack {
                            Image(systemName: "doc.text.image")
                                .font(.system(size: 40))
                                .foregroundColor(.blue)
                            
                            Text(blueprint.displayName)
                                .font(.headline)
                                .foregroundColor(.blue)
                                .padding(.top, 8)
                            
                            Text("Tap to load PDF")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    )
                    .onTapGesture {
                        loadPDF()
                    }
            }
        }
        .onAppear {
            loadPDF()
        }
        .onChange(of: blueprint.id) { oldValue, newValue in
            // Reset and reload when blueprint changes
            print("🔄 DEBUG: Blueprint changed from \(oldValue) to: \(blueprint.name) (ID: \(newValue))")
            pdfURL = nil
            isLoadingPDF = false
            showRotationHint = true
            loadingProgress = 0.0
            isOptimizing = false
            
            // Immediately start loading the new blueprint
            loadPDF()
        }
    }
    
    private func loadPDF() {
        guard pdfURL == nil && !isLoadingPDF else { return }
        
        print("📄 DEBUG: Starting to load file for blueprint: \(blueprint.name) (Type: \(blueprint.fileType))")
        isLoadingPDF = true
        
        // Show optimization progress for large images
        if blueprint.isImage && blueprint.fileSize > 2_000_000 { // 2MB+
            isOptimizing = true
            loadingProgress = 0.1
        }
        
        Task {
            do {
                if isOptimizing {
                    await MainActor.run { loadingProgress = 0.3 }
                }
                
                let url = try await viewModel.blueprintServiceAccess.getSignedURL(for: blueprint)
                print("📄 DEBUG: Got signed URL for \(blueprint.name): \(url)")
                
                if isOptimizing {
                    await MainActor.run { loadingProgress = 0.7 }
                }
                
                await MainActor.run {
                    // Double-check we're still loading the same blueprint
                    if self.blueprint.id == blueprint.id {
                        if self.isOptimizing {
                            self.loadingProgress = 1.0
                        }
                        self.pdfURL = url
                        self.isLoadingPDF = false
                        self.isOptimizing = false
                        print("📄 DEBUG: Successfully set URL for \(blueprint.name)")
                    } else {
                        print("📄 DEBUG: Blueprint changed during loading, discarding URL")
                        self.isLoadingPDF = false
                        self.isOptimizing = false
                    }
                }
            } catch {
                print("❌ Error loading file for \(blueprint.name): \(error)")
                await MainActor.run {
                    self.isLoadingPDF = false
                    self.isOptimizing = false
                }
            }
        }
    }
}

// MARK: - Task Dots Overlay (Existing Mock Implementation)
struct TaskDotsOverlay: View {
    @ObservedObject var viewModel: ProjectDetailViewModel
    
    var body: some View {
        VStack {
                HStack {
                    Spacer()
                    ZStack {
                        TaskDotView(
                            taskNumber: 3,
                            isSelected: viewModel.selectedTask == 3,
                            onTap: { viewModel.handleTaskTap(3) }
                        )
                        
                        // Card for Task 3 - positioned directly on the dot
                        if viewModel.selectedTask == 3 || viewModel.showAllTasks {
                            TaskPreviewCard(
                                taskNumber: 3,
                                taskData: viewModel.taskData[3]!,
                                onSeeMore: {
                                    viewModel.openTaskDetail(taskNumber: 3)
                                },
                                onDismiss: {
                                    viewModel.dismissTaskCard()
                                }
                            )
                            .offset(x: 0, y: 80) // Below the dot
                            .transition(.asymmetric(
                                insertion: .scale(scale: 0.8).combined(with: .opacity),
                                removal: .scale(scale: 0.8).combined(with: .opacity)
                            ))
                        }
                    }
                    Spacer()
                }
                .padding(.top, -140)
                
                HStack {
                    ZStack {
                        TaskDotView(
                            taskNumber: 1,
                            isSelected: viewModel.selectedTask == 1,
                            onTap: { viewModel.handleTaskTap(1) }
                        )
                        
                        // Card for Task 1 - positioned directly on the dot
                        if viewModel.selectedTask == 1 || viewModel.showAllTasks {
                            TaskPreviewCard(
                                taskNumber: 1,
                                taskData: viewModel.taskData[1]!,
                                onSeeMore: {
                                    viewModel.openTaskDetail(taskNumber: 1)
                                },
                                onDismiss: {
                                    viewModel.dismissTaskCard()
                                }
                            )
                            .offset(x: 100, y: -70) // Right and up from dot
                            .transition(.asymmetric(
                                insertion: .scale(scale: 0.8).combined(with: .opacity),
                                removal: .scale(scale: 0.8).combined(with: .opacity)
                            ))
                        }
                    }
                    
                    Spacer()
                    
                    ZStack {
                        TaskDotView(
                            taskNumber: 2,
                            isSelected: viewModel.selectedTask == 2,
                            onTap: { viewModel.handleTaskTap(2) }
                        )
                        
                        // Card for Task 2 - positioned directly on the dot
                        if viewModel.selectedTask == 2 || viewModel.showAllTasks {
                            TaskPreviewCard(
                                taskNumber: 2,
                                taskData: viewModel.taskData[2]!,
                                onSeeMore: {
                                    viewModel.openTaskDetail(taskNumber: 2)
                                },
                                onDismiss: {
                                    viewModel.dismissTaskCard()
                                }
                            )
                            .offset(x: -100, y: -70) // Left and up from dot
                            .transition(.asymmetric(
                                insertion: .scale(scale: 0.8).combined(with: .opacity),
                                removal: .scale(scale: 0.8).combined(with: .opacity)
                            ))
                        }
                    }
                }
                .padding(.horizontal, 50)
                .padding(.top, 60)
            }
            
            // Floating Action Buttons - positioned elegantly over the map
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    VStack(spacing: 16) {
                        // Level Button (Floating)
                        Menu {
                            Button("Level 1") {
                                // Handle level 1 selection
                            }
                            Button("Level 2") {
                                // Handle level 2 selection
                            }
                            Button("Level 3") {
                                // Handle level 3 selection
                            }
                            Divider()
                            Button("Add Level") {
                                viewModel.showingAddLevelSheet = true
                            }
                        } label: {
                            Image(systemName: "building.columns")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(width: 56, height: 56)
                                .background(
                                    LinearGradient(
                                        gradient: Gradient(colors: [Color.blue, Color.blue.opacity(0.8)]),
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .clipShape(Circle())
                                .shadow(color: .black.opacity(0.25), radius: 8, x: 0, y: 4)
                        }
                        
                        // Add Task Button (Floating)
                        Button {
                            viewModel.showingAddTaskSheet = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 56, height: 56)
                                .background(
                                    LinearGradient(
                                        gradient: Gradient(colors: [Color.green, Color.green.opacity(0.8)]),
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .clipShape(Circle())
                                .shadow(color: .black.opacity(0.25), radius: 8, x: 0, y: 4)
                        }
                    }
                    .padding(.trailing, 20)
                    .padding(.bottom, 20)
                                 }
             }
     }
 }

// MARK: - Floating Action Buttons
struct FloatingActionButtons: View {
    @ObservedObject var viewModel: ProjectDetailViewModel
    @State private var showLayersMenu = false
    @State private var showEditMode = false
    
    // Get available blueprints
    private var availableBlueprints: [Blueprint] {
        switch viewModel.blueprintState {
        case .loaded(let blueprints):
            return blueprints.sorted { $0.name < $1.name }
        default:
            return []
        }
    }
    
    // Extract display name for blueprint
    private func displayName(for blueprint: Blueprint) -> String {
        // Use blueprint name if available
        if !blueprint.name.isEmpty {
            return blueprint.name
        }
        
        // Fallback to filename without extension
        let fileNameWithoutExtension = blueprint.fileName.components(separatedBy: ".").first ?? "Blueprint"
        return fileNameWithoutExtension
    }
    
    // Select a specific blueprint
    private func selectBlueprint(_ blueprint: Blueprint) {
        print("🎯 DEBUG: Selecting blueprint: \(blueprint.name) (ID: \(blueprint.id))")
        print("🎯 DEBUG: Current blueprint before selection: \(viewModel.currentBlueprint?.name ?? "nil")")
        viewModel.blueprintServiceAccess.selectBlueprint(blueprint)
        
        // Add a small delay to check the update
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            print("🎯 DEBUG: Current blueprint after delay: \(viewModel.currentBlueprint?.name ?? "nil")")
        }
    }
    
    // Check if the given blueprint is currently selected
    private func isCurrentBlueprint(_ blueprint: Blueprint) -> Bool {
        return viewModel.currentBlueprint?.id == blueprint.id
    }
    
    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                VStack(spacing: 16) {
                    // Layer Menu (Fall out menu)
                    Menu {
                        // Layer selection options
                        Section {
                            ForEach(availableBlueprints, id: \.id) { blueprint in
                                Button {
                                    selectBlueprint(blueprint)
                                } label: {
                                    HStack {
                                        Text(displayName(for: blueprint))
                                        if isCurrentBlueprint(blueprint) {
                                            Spacer()
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                        }
                        
                        if !availableBlueprints.isEmpty {
                            Divider()
                        }
                        
                        // Management options
                        Section {
                            Button {
                                showEditMode = true
                            } label: {
                                Label("Edit Layers", systemImage: "pencil")
                            }
                            
                            Button {
                                viewModel.addBlueprintTapped()
                            } label: {
                                Label("Add Layer", systemImage: "plus")
                            }
                        }
                    } label: {
                        Image(systemName: "building.columns")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 56, height: 56)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.blue, Color.blue.opacity(0.8)]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .clipShape(Circle())
                            .shadow(color: .black.opacity(0.25), radius: 8, x: 0, y: 4)
                    }
                    
                    // Add Task Button (Floating)
                    Button {
                        viewModel.showingAddTaskSheet = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 56, height: 56)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.green, Color.green.opacity(0.8)]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .clipShape(Circle())
                            .shadow(color: .black.opacity(0.25), radius: 8, x: 0, y: 4)
                    }
                }
                .padding(.trailing, 20)
                .padding(.bottom, 20)
            }
        }
        .sheet(isPresented: $showEditMode) {
            LayerManagerView(viewModel: viewModel)
        }
    }
}

// MARK: - Layer Manager View
struct LayerManagerView: View {
    @ObservedObject var viewModel: ProjectDetailViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var editMode: EditMode = .inactive
    @State private var blueprints: [Blueprint] = []
    
    var body: some View {
        NavigationView {
            List {
                if blueprints.isEmpty {
                    ContentUnavailableView(
                        "No Layers",
                        systemImage: "square.stack.3d.up.slash",
                        description: Text("Add your first layer to get started")
                    )
                } else {
                    ForEach(blueprints, id: \.id) { blueprint in
                        LayerRowView(
                            blueprint: blueprint,
                            isSelected: viewModel.currentBlueprint?.id == blueprint.id,
                            onTap: {
                                viewModel.blueprintServiceAccess.selectBlueprint(blueprint)
                                dismiss()
                            },
                            onDelete: {
                                deleteBlueprint(blueprint)
                            }
                        )
                    }
                    .onMove(perform: editMode == .active ? moveBlueprints : nil)
                    .onDelete(perform: deleteBlueprints)
                }
            }
            .navigationTitle("Manage Layers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack {
                        if !blueprints.isEmpty {
                            EditButton()
                                .environment(\.editMode, $editMode)
                        }
                        
                        Button("Add Layer") {
                            viewModel.addBlueprintTapped()
                            dismiss()
                        }
                    }
                }
            }
        }
        .onAppear {
            loadBlueprints()
        }
        .onChange(of: viewModel.blueprintState) { _ in
            loadBlueprints()
        }
    }
    
    private func loadBlueprints() {
        switch viewModel.blueprintState {
        case .loaded(let loadedBlueprints):
            blueprints = loadedBlueprints
        default:
            blueprints = []
        }
    }
    
    private func moveBlueprints(from source: IndexSet, to destination: Int) {
        blueprints.move(fromOffsets: source, toOffset: destination)
        // TODO: Persist the new order
    }
    
    private func deleteBlueprints(at offsets: IndexSet) {
        for index in offsets {
            let blueprint = blueprints[index]
            deleteBlueprint(blueprint)
        }
    }
    
    private func deleteBlueprint(_ blueprint: Blueprint) {
        Task {
            // Convert Blueprint to ProjectDrawing for deletion
            let projectDrawing = ProjectDrawing(
                id: blueprint.id,
                projectId: blueprint.projectId,
                name: blueprint.name,
                description: blueprint.description,
                filePath: blueprint.filePath,
                fileName: blueprint.fileName,
                fileSize: blueprint.fileSize,
                fileType: blueprint.fileType,
                uploadedBy: blueprint.uploadedBy,
                createdAt: blueprint.createdAt,
                updatedAt: blueprint.updatedAt ?? blueprint.createdAt,
                isActive: blueprint.isActive
            )
            
            // Delete using ProjectDrawingService
            do {
                try await ProjectDrawingService.shared.deleteDrawing(id: blueprint.id)
                
                await MainActor.run {
                    // Refresh blueprints
                    viewModel.refreshBlueprints()
                    
                    // If deleted blueprint was current, select first available
                    if viewModel.currentBlueprint?.id == blueprint.id {
                        if let firstBlueprint = blueprints.first(where: { $0.id != blueprint.id }) {
                            viewModel.blueprintServiceAccess.selectBlueprint(firstBlueprint)
                        }
                    }
                }
            } catch {
                print("Error deleting blueprint: \(error)")
            }
        }
    }
}

// MARK: - Layer Row View
struct LayerRowView: View {
    let blueprint: Blueprint
    let isSelected: Bool
    let onTap: () -> Void
    let onDelete: () -> Void
    
    @State private var showingDeleteAlert = false
    
    var body: some View {
        HStack(spacing: 12) {
            // Layer preview thumbnail
            VStack(spacing: 4) {
                Image(systemName: blueprint.isPDF ? "doc.text.image" : "photo")
                    .font(.title2)
                    .foregroundColor(blueprint.isPDF ? .blue : .green)
                    .frame(width: 40, height: 40)
                    .background(Color(.systemGray6))
                    .cornerRadius(8)
                
                Text(blueprint.fileExtension)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            // Layer info
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(blueprint.displayName)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.blue)
                            .font(.title3)
                    }
                }
                
                if let description = blueprint.description, !description.isEmpty {
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                
                HStack {
                    Text(blueprint.formattedFileSize)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Text(blueprint.createdAt, format: .dateTime.month().day().year())
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            onTap()
        }
        .contextMenu {
            Button {
                onTap()
            } label: {
                Label("Select Layer", systemImage: "checkmark.circle")
            }
            
            Button(role: .destructive) {
                showingDeleteAlert = true
            } label: {
                Label("Delete Layer", systemImage: "trash")
            }
        }
        .alert("Delete Layer", isPresented: $showingDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                onDelete()
            }
        } message: {
            Text("Are you sure you want to delete '\(blueprint.displayName)'? This action cannot be undone.")
        }
    }
}

// MARK: - PDFKit View
struct PDFKitView: UIViewRepresentable {
    let url: URL
    
    func makeUIView(context: Context) -> UIView {
        let containerView = UIView()
        let pdfView = PDFView()
        
        containerView.addSubview(pdfView)
        pdfView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            pdfView.topAnchor.constraint(equalTo: containerView.topAnchor),
            pdfView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            pdfView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            pdfView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
        ])
        
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .horizontal
        pdfView.interpolationQuality = .high
        pdfView.backgroundColor = UIColor.systemBackground
        pdfView.isUserInteractionEnabled = true
        
        // Prevent CoreGraphics errors during PDF rendering
        pdfView.pageShadowsEnabled = false
        pdfView.pageBreakMargins = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
        
        // Add rotation gesture
        let rotationGesture = UIRotationGestureRecognizer(target: context.coordinator, action: #selector(context.coordinator.handleRotation(_:)))
        containerView.addGestureRecognizer(rotationGesture)
        
        // Store references
        context.coordinator.pdfView = pdfView
        context.coordinator.containerView = containerView
        
        // Load the PDF
        loadPDFDocument(into: pdfView, from: url)
        
        return containerView
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        guard let pdfView = context.coordinator.pdfView else { return }
        
        // Update if needed
        if pdfView.document?.documentURL != url {
            loadPDFDocument(into: pdfView, from: url)
        }
    }
    
    private func loadPDFDocument(into pdfView: PDFView, from url: URL) {
        print("📄 DEBUG: PDFKitView attempting to load from URL: \(url)")
        
        // Check if URL looks like a PDF
        let urlString = url.absoluteString.lowercased()
        if urlString.contains(".jpg") || urlString.contains(".jpeg") || urlString.contains(".png") || urlString.contains(".dng") {
            print("❌ ERROR: PDFKitView received image URL instead of PDF: \(url)")
            return
        }
        
        // Show loading indicator while maintaining current document
        DispatchQueue.global(qos: .userInitiated).async {
            // Attempt to create PDF document with error handling
            guard let document = PDFDocument(url: url) else {
                DispatchQueue.main.async {
                    print("❌ Failed to load PDF from: \(url)")
                    pdfView.document = nil
                }
                return
            }
            
            // Validate PDF document
            guard document.pageCount > 0 else {
                DispatchQueue.main.async {
                    print("❌ PDF document has no pages: \(url)")
                    pdfView.document = nil
                }
                return
            }
            
            DispatchQueue.main.async {
                // Use smooth transition with error protection
                UIView.transition(with: pdfView, duration: 0.2, options: .transitionCrossDissolve) {
                    pdfView.document = document
                    
                    // Safely set scale factor
                    let targetScale = pdfView.scaleFactorForSizeToFit
                    if targetScale > 0 && targetScale.isFinite {
                        pdfView.scaleFactor = targetScale
                    } else {
                        pdfView.scaleFactor = 1.0
                    }
                }
                print("✅ PDF loaded successfully from: \(url)")
            }
        }
    }
    
    func makeCoordinator() -> PDFCoordinator {
        PDFCoordinator()
    }
    
    class PDFCoordinator: NSObject {
        var pdfView: PDFView?
        var containerView: UIView?
        private var currentRotation: CGFloat = 0
        
        @objc func handleRotation(_ gesture: UIRotationGestureRecognizer) {
            guard let pdfView = pdfView else { return }
            
            switch gesture.state {
            case .began, .changed:
                let rotation = currentRotation + gesture.rotation
                pdfView.transform = CGAffineTransform(rotationAngle: rotation)
            case .ended:
                currentRotation += gesture.rotation
                // Normalize rotation to prevent accumulation
                currentRotation = currentRotation.truncatingRemainder(dividingBy: 2 * .pi)
                gesture.rotation = 0
            default:
                break
            }
        }
    }
}

// MARK: - ImageKit View for DNG and other images
struct ImageKitView: UIViewRepresentable {
    let url: URL
    
    func makeUIView(context: Context) -> UIView {
        let containerView = UIView()
        let scrollView = UIScrollView()
        let imageView = UIImageView()
        
        containerView.addSubview(scrollView)
        scrollView.addSubview(imageView)
        scrollView.delegate = context.coordinator
        
        // Setup container constraints
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: containerView.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
        ])
        
        // Configure scroll view for zooming
        scrollView.minimumZoomScale = 0.1
        scrollView.maximumZoomScale = 10.0
        scrollView.showsVerticalScrollIndicator = false
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.backgroundColor = UIColor.systemBackground
        scrollView.bouncesZoom = true
        
        // Add rotation gesture to container
        let rotationGesture = UIRotationGestureRecognizer(target: context.coordinator, action: #selector(context.coordinator.handleRotation(_:)))
        containerView.addGestureRecognizer(rotationGesture)
        
        // Store references
        context.coordinator.imageView = imageView
        context.coordinator.scrollView = scrollView
        context.coordinator.containerView = containerView
        
        // Load image
        loadImage(into: imageView, from: url)
        
        return containerView
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        if let imageView = context.coordinator.imageView {
            loadImage(into: imageView, from: url)
        }
    }
    
    func makeCoordinator() -> ImageCoordinator {
        ImageCoordinator()
    }
    
    private func loadImage(into imageView: UIImageView, from url: URL) {
        Task {
            do {
                // Show loading placeholder
                await MainActor.run {
                    imageView.backgroundColor = UIColor.systemGray6
                    imageView.image = UIImage(systemName: "photo")?.withTintColor(.systemGray3, renderingMode: .alwaysOriginal)
                    imageView.contentMode = .center
                }
                
                let (data, _) = try await URLSession.shared.data(from: url)
                let identifier = url.lastPathComponent
                
                // Use optimization service for large images (especially DNG)
                let optimizationService = ImageOptimizationService.shared
                let results = await optimizationService.processImageData(data, identifier: identifier)
                
                await MainActor.run {
                    // Use optimized image if available, fallback to thumbnail, then original
                    var finalImage: UIImage?
                    
                    if let optimized = results.optimized {
                        finalImage = optimized
                        print("📸 Using optimized image for display")
                    } else if let thumbnail = results.thumbnail {
                        finalImage = thumbnail
                        print("📸 Using thumbnail for display")
                    } else if let original = UIImage(data: data) {
                        finalImage = original
                        print("📸 Using original image (fallback)")
                    }
                    
                    if let image = finalImage {
                        imageView.backgroundColor = .clear
                        imageView.image = image
                        imageView.contentMode = .scaleAspectFit
                        
                        // Configure image view frame and scroll view
                        if let scrollView = imageView.superview as? UIScrollView {
                            setupImageViewInScrollView(imageView: imageView, scrollView: scrollView, image: image)
                        }
                    } else {
                        // Show error state
                        imageView.image = UIImage(systemName: "photo.badge.exclamationmark")?.withTintColor(.systemRed, renderingMode: .alwaysOriginal)
                        imageView.contentMode = .center
                    }
                }
            } catch {
                print("Error loading image: \(error)")
                await MainActor.run {
                    imageView.image = UIImage(systemName: "photo.badge.exclamationmark")?.withTintColor(.systemRed, renderingMode: .alwaysOriginal)
                    imageView.contentMode = .center
                }
            }
        }
    }
    
    private func setupImageViewInScrollView(imageView: UIImageView, scrollView: UIScrollView, image: UIImage) {
        // Set image view frame to match image size
        imageView.frame = CGRect(origin: .zero, size: image.size)
        scrollView.contentSize = image.size
        
        // Wait for scroll view to have proper bounds
        DispatchQueue.main.async {
            let scrollViewSize = scrollView.bounds.size
            guard scrollViewSize.width > 0 && scrollViewSize.height > 0 else { return }
            
            let imageSize = image.size
            let widthScale = scrollViewSize.width / imageSize.width
            let heightScale = scrollViewSize.height / imageSize.height
            let fitScale = min(widthScale, heightScale)
            
            // Set zoom scales - allow zooming out much further and in much closer
            scrollView.minimumZoomScale = min(0.1, fitScale * 0.5)
            scrollView.maximumZoomScale = max(5.0, fitScale * 10.0)
            
            // Set initial zoom to fit the image in the view
            scrollView.setZoomScale(fitScale, animated: false)
            
            // Center the image
            centerImageInScrollView(scrollView: scrollView)
        }
    }
    
    private func centerImageInScrollView(scrollView: UIScrollView) {
        let scrollViewSize = scrollView.bounds.size
        let contentSize = scrollView.contentSize
        
        let horizontalInset = max(0, (scrollViewSize.width - contentSize.width) / 2)
        let verticalInset = max(0, (scrollViewSize.height - contentSize.height) / 2)
        
        scrollView.contentInset = UIEdgeInsets(
            top: verticalInset,
            left: horizontalInset,
            bottom: verticalInset,
            right: horizontalInset
        )
    }
    
    class ImageCoordinator: NSObject, UIScrollViewDelegate {
        var imageView: UIImageView?
        var scrollView: UIScrollView?
        var containerView: UIView?
        private var currentRotation: CGFloat = 0
        
        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            return imageView
        }
        
        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            centerImageInScrollView(scrollView: scrollView)
        }
        
        private func centerImageInScrollView(scrollView: UIScrollView) {
            let scrollViewSize = scrollView.bounds.size
            let contentSize = scrollView.contentSize
            
            let horizontalInset = max(0, (scrollViewSize.width - contentSize.width) / 2)
            let verticalInset = max(0, (scrollViewSize.height - contentSize.height) / 2)
            
            scrollView.contentInset = UIEdgeInsets(
                top: verticalInset,
                left: horizontalInset,
                bottom: verticalInset,
                right: horizontalInset
            )
        }
        
        @objc func handleRotation(_ gesture: UIRotationGestureRecognizer) {
            guard let scrollView = scrollView else { return }
            
            switch gesture.state {
            case .began, .changed:
                let rotation = currentRotation + gesture.rotation
                scrollView.transform = CGAffineTransform(rotationAngle: rotation)
            case .ended:
                currentRotation += gesture.rotation
                // Normalize rotation to prevent accumulation
                currentRotation = currentRotation.truncatingRemainder(dividingBy: 2 * .pi)
                gesture.rotation = 0
            default:
                break
            }
        }
    }
} 