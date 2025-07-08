import SwiftUI
import PDFKit
// Added for alignment pins feature
import Combine

struct InteractiveFloorPlanView: View {
    @ObservedObject var viewModel: ProjectDetailViewModel
    var phaseId: UUID?
    
    init(viewModel: ProjectDetailViewModel, phaseId: UUID? = nil) {
        self.viewModel = viewModel
        self.phaseId = phaseId
    }
    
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
                    EmptyBlueprintView(onAddBlueprint: viewModel.addBlueprintTapped, currentPhase: viewModel.currentPhase)
                case .loading:
                    LoadingBlueprintView()
                case .loaded(let blueprints):
                    if let currentBlueprint = viewModel.currentBlueprint {
                        DocumentViewerWithPins(
                            blueprint: currentBlueprint,
                            viewModel: viewModel
                        )
                        .id(currentBlueprint.id)
                    } else {
                        EmptyBlueprintView(onAddBlueprint: viewModel.addBlueprintTapped, currentPhase: viewModel.currentPhase)
                    }
                case .error(let message):
                    ErrorBlueprintView(
                        message: message,
                        onRetry: { /* TODO: Add retry logic */ },
                        onAddBlueprint: viewModel.addBlueprintTapped
                    )
                }
            }
            
            // Pin creation indicator overlay (draggable)
            if viewModel.showingPinCreation {
                GeometryReader { geo in
                    let defaultPosition = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)

                    PinCreationIndicator(
                        location: Binding(
                            get: { viewModel.pendingPinLocation ?? defaultPosition },
                            set: { newLocation in viewModel.pendingPinLocation = newLocation }
                        ),
                        onDragEnd: {
                            // presenting the task-creation sheet.
                            viewModel.confirmPinPlacement()
                        }
                    )
                    .position(viewModel.pendingPinLocation ?? defaultPosition)
                    .allowsHitTesting(true)
                }
            }
            
            // Floating Action Buttons - always visible
            FloatingActionButtons(viewModel: viewModel)
            
            // Task Pin Preview Popup
            if viewModel.showingPinPreview, let selectedPin = viewModel.selectedPin {
                TaskPinPreviewPopup(
                    pin: selectedPin,
                    position: viewModel.previewPinLocation,
                    onTap: viewModel.handlePreviewTap,
                    onDismiss: viewModel.dismissPreview
                )
                .transition(.scale.combined(with: .opacity))
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: viewModel.showingPinPreview)
            }
        }
        .coordinateSpace(name: "canvas")
        .frame(maxHeight: .infinity)
        .clipped(antialiased: false)
        .allowsHitTesting(true)
    }
}

// MARK: - Empty Blueprint View
struct EmptyBlueprintView: View {
    let onAddBlueprint: () -> Void
    let currentPhase: ProjectPhase?
    
    private var title: String {
        if let phase = currentPhase {
            return "No Blueprints in \(phase.name)"
        } else {
            return "No Blueprints Yet"
        }
    }
    
    private var description: String {
        if let phase = currentPhase {
            return "This phase doesn't have any blueprints yet. Upload blueprints to organize your project documents by phase."
        } else {
            return "Upload your first blueprint to start managing tasks spatially on your project site"
        }
    }
    
    var body: some View {
        VStack(spacing: 24) {
            // Icon
            Image(systemName: currentPhase != nil ? "folder" : "doc.text.image")
                .font(.system(size: 80, weight: .light))
                .foregroundColor(.secondary)
            
            // Title & Description
            VStack(spacing: 8) {
                Text(title)
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Text(description)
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
// MARK: - Document Viewer with Integrated Pins
struct DocumentViewerWithPins: View {
    let blueprint: Blueprint
    @ObservedObject var viewModel: ProjectDetailViewModel
    @State private var documentURL: URL?
    @State private var isLoadingDocument = false
    @State private var loadingError: String?
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                if let url = documentURL {
                    // Simplified document viewer
                    if blueprint.isPDF {
                        SimplePDFView(
                            url: url,
                            blueprint: blueprint,
                            viewModel: viewModel,
                            containerSize: geometry.size
                        )
                    } else {
                        SimpleImageView(
                            url: url,
                            blueprint: blueprint,
                            viewModel: viewModel,
                            containerSize: geometry.size
                        )
                    }
                } else if isLoadingDocument {
                    LoadingDocumentView()
                } else if let error = loadingError {
                    ErrorDocumentView(error: error) {
                        loadDocument()
                    }
                } else {
                    EmptyDocumentView()
                }
            }
            .onAppear {
                loadDocument()
            }
            .onChange(of: blueprint.id) { _ in
                // Clear current document URL and load the new blueprint's file
                documentURL = nil
                loadDocument()
            }
        }
    }
    
    private func loadDocument() {
        isLoadingDocument = true
        loadingError = nil
        
        Task {
            do {
                let url = try await viewModel.blueprintServiceAccess.getSignedURL(for: blueprint)
                await MainActor.run {
                    documentURL = url
                    isLoadingDocument = false
                }
            } catch {
                await MainActor.run {
                    isLoadingDocument = false
                    loadingError = error.localizedDescription
                }
            }
        }
    }
}

// MARK: - Simple PDF View
struct SimplePDFView: UIViewRepresentable {
    let url: URL
    let blueprint: Blueprint
    @ObservedObject var viewModel: ProjectDetailViewModel
    let containerSize: CGSize
    
    func makeUIView(context: Context) -> UIView {
        let containerView = UIView()
        let pdfView = PDFView()
        
        // Configure PDF view with optimized settings
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .horizontal
        pdfView.interpolationQuality = .high
        pdfView.backgroundColor = UIColor.systemBackground
        pdfView.isUserInteractionEnabled = true
        pdfView.pageShadowsEnabled = false
        
        // Add PDF view to container
        containerView.addSubview(pdfView)
        pdfView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            pdfView.topAnchor.constraint(equalTo: containerView.topAnchor),
            pdfView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            pdfView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            pdfView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
        ])
        
        // Add pin overlay
        let pinOverlay = TaskPinOverlayView(
            blueprint: blueprint,
            viewModel: viewModel,
            containerSize: containerSize
        )
        let hostingController = UIHostingController(rootView: pinOverlay)
        hostingController.view.backgroundColor = UIColor.clear
        
        containerView.addSubview(hostingController.view)
        hostingController.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            hostingController.view.topAnchor.constraint(equalTo: containerView.topAnchor),
            hostingController.view.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            hostingController.view.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            hostingController.view.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
        ])
        
        // Store references
        context.coordinator.pdfView = pdfView
        context.coordinator.pinOverlay = hostingController
        context.coordinator.loadedURL = nil // nothing loaded yet
        
        // Load PDF
        loadPDF(into: pdfView, from: url, coordinator: context.coordinator)
        
        let tapGesture = UITapGestureRecognizer(target: context.coordinator, action: #selector(context.coordinator.handleTap(_:)))
        tapGesture.cancelsTouchesInView = false
        tapGesture.delegate = context.coordinator
        containerView.addGestureRecognizer(tapGesture)
        
        return containerView
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        // Update pin overlay if needed
        if let pinOverlay = context.coordinator.pinOverlay {
            pinOverlay.rootView = TaskPinOverlayView(
                blueprint: blueprint,
                viewModel: viewModel,
                containerSize: containerSize
            )
            // Ensure overlay does NOT intercept gestures
            pinOverlay.view.isUserInteractionEnabled = false
        }
        
        // Reload PDF only if we haven't loaded this exact URL yet
        if let pdfView = context.coordinator.pdfView,
           context.coordinator.loadedURL != url {
            loadPDF(into: pdfView, from: url, coordinator: context.coordinator)
        }
    }
    
    func makeCoordinator() -> PDFCoordinator {
        PDFCoordinator(self)
    }
    
    class PDFCoordinator: NSObject, UIGestureRecognizerDelegate {
        let parent: SimplePDFView
        var pdfView: PDFView?
        var pinOverlay: UIHostingController<TaskPinOverlayView>?
        var loadedURL: URL?
        
        init(_ parent: SimplePDFView) {
            self.parent = parent
        }
        
        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            let location = gesture.location(in: gesture.view)
            Task { @MainActor in
                // Normalise the tap location against the *container view* size so that the
                // stored coordinates are relative to the blueprint rather than the full screen.
                let viewSize = gesture.view?.bounds.size ?? UIScreen.main.bounds.size
                let normalized = CGPoint(x: location.x / viewSize.width,
                                         y: location.y / viewSize.height)
                parent.viewModel.handleDocumentTap(at: normalized)
            }
        }
        
        // Allow tap recognizer to work alongside PDFView's gestures (pinch, pan)
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            return true
        }
    }
    
    // MARK: - Helper to load PDF from local or remote URL
    private func loadPDF(into pdfView: PDFView, from url: URL, coordinator: PDFCoordinator) {
        // If it's a local file, load directly
        if url.isFileURL {
            pdfView.document = PDFDocument(url: url)
            coordinator.loadedURL = url
            return
        }

        // For remote URLs, download the data first (background thread)
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let document = PDFDocument(data: data) {
                    await MainActor.run {
                        pdfView.document = document
                        coordinator.loadedURL = url
                    }
                }
            } catch {
                // Silently fail for now; consider exposing error UI
                print("❌ SimplePDFView: Failed to download PDF – \(error)")
            }
        }
    }
}

// MARK: - Simple Image View
struct SimpleImageView: View {
    let url: URL
    let blueprint: Blueprint
    @ObservedObject var viewModel: ProjectDetailViewModel
    let containerSize: CGSize
    
    @State private var scale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var rotation: Angle = .zero
    @State private var lastRotation: Angle = .zero
    @State private var lastScale: CGFloat = 1.0
    
    var body: some View {
        ZStack {
            // Background
            Color(.systemBackground)
            
            // Image with pins
            ZStack {
                AsyncImage(url: url) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .scaleEffect(scale)
                        .offset(offset)
                        .rotationEffect(rotation)
                } placeholder: {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                
                // Task pins overlay
                TaskPinOverlayView(
                    blueprint: blueprint,
                    viewModel: viewModel,
                    containerSize: containerSize,
                    contentScale: scale
                )
                .scaleEffect(scale)
                .offset(offset)
                .rotationEffect(rotation)
            }
        }
        .gesture(
            MagnificationGesture()
                .onChanged { value in
                    scale = max(0.5, min(4.0, lastScale * value))
                }
                .onEnded { value in
                    // Commit scale
                    lastScale = scale
                }
        )
        .simultaneousGesture(
            DragGesture()
                .onChanged { value in
                    offset = CGSize(width: lastOffset.width + value.translation.width, height: lastOffset.height + value.translation.height)
                }
                .onEnded { _ in
                    lastOffset = offset
                }
        )
        .simultaneousGesture(
            RotationGesture()
                .onChanged { value in
                    rotation = lastRotation + value
                }
                .onEnded { value in
                    lastRotation += value
                }
        )
        // Update viewport after any gesture ends (using onEnded closures above)
        .onChange(of: scale) { _ in
            viewModel.updateViewport(centerPoint: CGPoint(x: offset.width, y: offset.height), zoomLevel: Double(scale))
        }
        .onChange(of: offset) { _ in
            viewModel.updateViewport(centerPoint: CGPoint(x: offset.width, y: offset.height), zoomLevel: Double(scale))
        }
        .onTapGesture { location in
            Task { @MainActor in
                // Use the container size so the pin anchors correctly on the blueprint image.
                let normalized = CGPoint(x: location.x / containerSize.width,
                                         y: location.y / containerSize.height)
                print("🖱️ Document tap detected:")
                print("   - Raw tap location: \(location)")
                print("   - Container size: \(containerSize)")
                print("   - Normalized coordinates: \(normalized)")
                viewModel.handleDocumentTap(at: normalized)
            }
        }
    }
}

// MARK: - Task Pin Overlay View
struct TaskPinOverlayView: View {
    let blueprint: Blueprint
    @ObservedObject var viewModel: ProjectDetailViewModel
    let containerSize: CGSize
    var contentScale: CGFloat = 1.0 // incoming zoom level from parent (1 by default)
    
    var body: some View {
        ZStack {
            // Task pins
            ForEach(viewModel.getTaskPins(), id: \.id) { pin in
                // Support both normalized (0-1) and absolute pixel coordinates
                let screenPosition = CGPoint(
                    x: pin.projectCoordinate.x <= 1 ?
                        pin.projectCoordinate.x * containerSize.width :
                        pin.projectCoordinate.x,
                    y: pin.projectCoordinate.y <= 1 ?
                        pin.projectCoordinate.y * containerSize.height :
                        pin.projectCoordinate.y
                )
                
                TaskPinView(
                    pin: pin,
                    onTap: { pinId in
                        viewModel.handlePinTap(pinId, containerSize: containerSize)
                    },
                    onLongPress: viewModel.handlePinLongPress
                )
                .scaleEffect(CGFloat(1.0) / contentScale)
                .position(screenPosition)
                .transition(.scale.combined(with: .opacity))
            }
            // Alignment pins (visible only in alignment mode)
            if viewModel.isAlignmentMode {
                ForEach(viewModel.alignmentPins, id: \.id) { alignPin in
                    AlignmentDraggablePinView(
                        pin: alignPin,
                        containerSize: containerSize,
                        onMove: { newLoc in
                            viewModel.updateAlignmentPinLocation(
                                pinId: alignPin.id,
                                location: newLoc,
                                containerSize: containerSize
                            )
                        }
                    )
                    .scaleEffect(CGFloat(1.0) / contentScale)
                    .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .allowsHitTesting(true)
        .onAppear {
            let pins = viewModel.getTaskPins()
            print("📱 TaskPinOverlayView.onAppear: Container size: \(containerSize)")
            print("📱 TaskPinOverlayView.onAppear: Content scale: \(contentScale)")
            print("📱 TaskPinOverlayView.onAppear: Rendering \(pins.count) pins")
            for (index, pin) in pins.enumerated() {
                let screenPosition = CGPoint(
                    x: pin.projectCoordinate.x <= 1 ?
                        pin.projectCoordinate.x * containerSize.width :
                        pin.projectCoordinate.x,
                    y: pin.projectCoordinate.y <= 1 ?
                        pin.projectCoordinate.y * containerSize.height :
                        pin.projectCoordinate.y
                )
                print("   Pin \(index + 1): '\(pin.task.title)'")
                print("     Project coord: \(pin.projectCoordinate)")
                print("     Screen position: \(screenPosition)")
                print("     Is normalized? x: \(pin.projectCoordinate.x <= 1), y: \(pin.projectCoordinate.y <= 1)")
                print("     Container width: \(containerSize.width), height: \(containerSize.height)")
            }
        }
    }
}

// MARK: - Loading and Empty States
struct LoadingDocumentView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading document...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

struct EmptyDocumentView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.text")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            Text("No document available")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

struct ErrorDocumentView: View {
    let error: String
    let onRetry: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 60))
                .foregroundColor(.orange)
            
            Text("Error loading document")
                .font(.headline)
                .foregroundColor(.primary)
            
            Text(error)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button("Retry", action: onRetry)
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

struct SkeletonDocumentView: View {
    @State private var isAnimating = false
    
    var body: some View {
        Rectangle()
            .fill(Color.gray.opacity(0.3))
            .overlay(
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [Color.clear, Color.white.opacity(0.4), Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .rotationEffect(.degrees(45))
                    .offset(x: isAnimating ? 400 : -400)
            )
            .clipped()
            .onAppear {
                withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                    isAnimating = true
                }
            }
    }
}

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

// MARK: - Floating Action Buttons
struct FloatingActionButtons: View {
    @ObservedObject var viewModel: ProjectDetailViewModel
    
    // Menu state
    @State private var isExpanded = false
    @State private var showLayerManager = false
    @State private var showEditMode = false // for internal layer edit sheet
    @State private var showLayersDialog = false
    
    // Convenience – all available blueprints
    private var availableBlueprints: [Blueprint] {
        if case let .loaded(blueprints) = viewModel.blueprintState {
            return blueprints.sorted { $0.name < $1.name }
        }
        return []
    }
    
    // Helper to render the growing background circle
    @ViewBuilder
    private func expandingBackground(proxy: GeometryProxy) -> some View {
        // Circle starts the same size/position as the main FAB and scales up to cover the screen
        let diameter: CGFloat = 56
        // Shrink travel distance by 70% (final scale 30% of previous)
        let baseScale: CGFloat = max(proxy.size.height, proxy.size.width) / diameter * 2
        let scale: CGFloat = isExpanded ? baseScale * 0.3 : 1
        Circle()
            .fill(
                LinearGradient(
                    gradient: Gradient(colors: [Color.accentColor.opacity(0.35), Color.accentColor.opacity(0.15)]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: diameter, height: diameter)
            .scaleEffect(scale)
            .position(x: proxy.size.width - 20 - diameter/2, y: proxy.size.height - 20 - diameter/2)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: isExpanded)
            .ignoresSafeArea()
    }
    
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                // Expanding gradient backdrop
                expandingBackground(proxy: proxy)
                    .allowsHitTesting(false)
                
                // Thin blur overlay when expanded for subtle desaturation
                if isExpanded {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .ignoresSafeArea()
                        .transition(.opacity)
                        .onTapGesture { withAnimation { isExpanded = false } }
                }
                
                // Floating action stack
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        VStack(alignment: .trailing, spacing: 14) {
                            if isExpanded {
                                // Manage Phases
                                ActionMenuButton(title: "Manage Phases", systemImage: "calendar", color: .teal) {
                                    viewModel.presentedSheet = .createPhase
                                    isExpanded = false
                                }
                                
                                // Align Layers
                                ActionMenuButton(title: viewModel.isAlignmentMode ? "Exit Align" : "Align Layers", systemImage: "mappin.and.ellipse", color: .orange) {
                                    viewModel.toggleAlignmentMode()
                                    isExpanded = false
                                }
                                
                                // Add / Cancel Task Pin
                                ActionMenuButton(title: viewModel.showingPinCreation ? "Cancel Task Pin" : "Add Task Pin", systemImage: "plus", color: .green) {
                                    if viewModel.showingPinCreation {
                                        viewModel.exitPinCreationMode()
                                    } else {
                                        viewModel.startPinPlacement()
                                    }
                                    isExpanded = false
                                }
                                
                                // Layers row – opens confirmation dialog
                                ActionMenuButton(title: "Layers", systemImage: "square.3.stack.3d", color: .blue) {
                                    showLayersDialog = true
                                }
                                
                                // Edit Project
                                ActionMenuButton(title: "Edit Project", systemImage: "pencil", color: .purple) {
                                    viewModel.presentedSheet = .editProject
                                    isExpanded = false
                                }
                            }
                            
                            // Main FAB – stays a plus icon
                            Button {
                                withAnimation { isExpanded.toggle() }
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(Color.accentColor)
                                        .frame(width: 56, height: 56)
                                        .shadow(color: .black.opacity(0.25), radius: 8, x: 0, y: 4)
                                        .scaleEffect(isExpanded ? 0.01 : 1)
                                        .opacity(isExpanded ? 0 : 1)
                                    Image(systemName: "plus")
                                        .font(.system(size: 22, weight: .bold))
                                        .foregroundColor(.white)
                                        .scaleEffect(isExpanded ? 0.01 : 1)
                                        .opacity(isExpanded ? 0 : 1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.trailing, 20)
                        .padding(.bottom, 20)
                    }
                }
            }
        }
        // Extra sheets
        .sheet(isPresented: $showLayerManager) {
            LayerManagerView(viewModel: viewModel)
        }
        // Layers confirmation dialog
        .confirmationDialog("Layers", isPresented: $showLayersDialog, titleVisibility: .visible) {
            if !availableBlueprints.isEmpty {
                ForEach(availableBlueprints, id: \..id) { blueprint in
                    Button(blueprint.name.isEmpty ? (blueprint.fileName.components(separatedBy: ".").first ?? "Blueprint") : blueprint.name) {
                        viewModel.switchToLayer(blueprint)
                    }
                }
            }
            Button("Edit Layers") { showEditMode = true }
            Button("Add Layer") { viewModel.addBlueprintTapped() }
        }
    }
}

// MARK: - Helper views
private struct ActionMenuLabel: View {
    let title: String
    let systemImage: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.headline)
                .foregroundColor(.primary)
            ZStack {
                Circle().fill(color).frame(width: 36, height: 36)
                Image(systemName: systemImage)
                    .foregroundColor(.white)
                    .font(.system(size: 16, weight: .bold))
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(.regularMaterial)
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.1), radius: 3, x: 0, y: 2)
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }
}

private struct ActionMenuButton: View {
    let title: String
    let systemImage: String
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(.primary)
                ZStack {
                    Circle().fill(color).frame(width: 36, height: 36)
                    Image(systemName: systemImage)
                        .foregroundColor(.white)
                        .font(.system(size: 16, weight: .bold))
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(.regularMaterial)
            .clipShape(Capsule())
            .shadow(color: .black.opacity(0.1), radius: 3, x: 0, y: 2)
        }
        .buttonStyle(.plain)
        .transition(.move(edge: .trailing).combined(with: .opacity))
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
                isActive: blueprint.isActive, phaseId: nil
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
        
        // Store references
        context.coordinator.pdfView = pdfView
        
        // Load the PDF
        loadPDF(into: pdfView, from: url)
        
        let tapGesture = UITapGestureRecognizer(target: context.coordinator, action: #selector(context.coordinator.handleTap(_:)))
        tapGesture.cancelsTouchesInView = false
        tapGesture.delegate = context.coordinator
        containerView.addGestureRecognizer(tapGesture)
        
        return containerView
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        guard let pdfView = context.coordinator.pdfView else { return }
        
        // Update if needed
        if pdfView.document?.documentURL != url {
            loadPDF(into: pdfView, from: url)
        }
    }
    
    private func loadPDF(into pdfView: PDFView, from url: URL) {
        // If it's a local file, load directly
        if url.isFileURL {
            pdfView.document = PDFDocument(url: url)
            return
        }

        // For remote URLs, download the data first (background thread)
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let document = PDFDocument(data: data) {
                    await MainActor.run {
                        pdfView.document = document
                    }
                }
            } catch {
                // Silently fail for now; consider exposing error UI
                print("❌ SimplePDFView: Failed to download PDF – \(error)")
            }
        }
    }
    
    func makeCoordinator() -> PDFCoordinator {
        PDFCoordinator()
    }
    
    class PDFCoordinator: NSObject, UIGestureRecognizerDelegate {
        var pdfView: PDFView?
        
        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            let location = gesture.location(in: gesture.view)
            Task { @MainActor in
                // Handle tap gesture
            }
        }
        
        // Allow rotation to work alongside PDFKit's own pinch/pan gestures
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            return true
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
        
        // Store references
        context.coordinator.imageView = imageView
        context.coordinator.scrollView = scrollView
        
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
    }
}

// MARK: - Alignment Draggable Pin View
struct AlignmentDraggablePinView: View {
    let pin: AlignmentPin
    let containerSize: CGSize
    var onMove: (CGPoint) -> Void
    
    @State private var dragOffset: CGSize = .zero
    
    private var basePosition: CGPoint {
        CGPoint(x: pin.x * containerSize.width, y: pin.y * containerSize.height)
    }
    
    var body: some View {
        ZStack {
            Circle()
                .fill(Color.orange)
                .frame(width: 18, height: 18)
                .shadow(color: .black.opacity(0.3), radius: 4, x: 0, y: 2)
            Text(pin.name)
                .font(.caption2)
                .foregroundColor(.white)
                .bold()
                .offset(y: -22)
        }
        .position(
            CGPoint(x: basePosition.x + dragOffset.width, y: basePosition.y + dragOffset.height)
        )
        .gesture(
            DragGesture()
                .onChanged { value in
                    dragOffset = value.translation
                }
                .onEnded { value in
                    let newPoint = CGPoint(
                        x: basePosition.x + value.translation.width,
                        y: basePosition.y + value.translation.height
                    )
                    onMove(newPoint)
                    dragOffset = .zero
                }
        )
        .allowsHitTesting(true)
    }
}

// MARK: - Task Pin Preview Popup
struct TaskPinPreviewPopup: View {
    let pin: TaskPin
    let position: CGPoint
    let onTap: () -> Void
    let onDismiss: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header with priority indicator
            HStack {
                Circle()
                    .fill(priorityColor)
                    .frame(width: 12, height: 12)
                
                Text(pin.task.title)
                    .font(.headline)
                    .foregroundColor(.primary)
                    .lineLimit(2)
                
                Spacer()
                
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                        .font(.title3)
                }
            }
            
            // Status and priority badges
            HStack(spacing: 8) {
                Text(pin.task.status.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(statusColor)
                    .cornerRadius(8)
                
                Text(pin.task.priority.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(priorityColor)
                    .cornerRadius(8)
                
                Spacer()
            }
            
            // Description (if available)
            if !pin.task.description.isEmpty {
                Text(pin.task.description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
            
            // Due date (if available)
            if let dueDate = pin.task.dueDate {
                HStack {
                    Image(systemName: "calendar")
                        .foregroundColor(.secondary)
                        .font(.caption)
                    
                    Text("Due: \(dueDate, style: .date)")
                        .font(.caption)
                        .foregroundColor(pin.task.isOverdue ? .red : .secondary)
                }
            }
            
            // Action button
            Button("View Details") {
                onTap()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding()
        .frame(maxWidth: 280)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.15), radius: 12, x: 0, y: 4)
        )
        .position(
            x: max(140, min(position.x, 400 - 140)), // Use reasonable default width
            y: max(80, position.y - 60)
        )
        .onTapGesture {
            onTap()
        }
    }
    
    private var priorityColor: Color {
        switch pin.task.priority {
        case .low:
            return .green
        case .medium:
            return .blue
        case .high:
            return .orange
        case .urgent:
            return .red
        }
    }
    
    private var statusColor: Color {
        switch pin.task.status {
        case .upcoming:
            return .gray
        case .active:
            return .blue
        case .completed:
            return .green
        case .onHold:
            return .orange
        }
    }
} 
