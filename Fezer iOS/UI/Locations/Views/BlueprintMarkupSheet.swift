import SwiftUI
import UIKit

struct BlueprintMarkupSheet: View {
    let projectId: UUID
    @ObservedObject var locationViewModel: LocationViewModel
    @Environment(\.dismiss) private var dismiss

    @StateObject private var blueprintService = LocationBlueprintService()
    @State private var selectedBlueprint: LocationDrawing?
    @State private var blueprintImage: UIImage?
    @State private var isLoadingImage = false
    @State private var imageError: String?

    @State private var pendingNormalized: CGPoint?
    @State private var newName = ""
    @State private var newType: LocationType = .zone
    @State private var isSaving = false
    @State private var lastSavedName: String?
    @State private var showPinInfo = false
    @State private var tappedPin: LocationWithProgress?
    @FocusState private var isNameFocused: Bool

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    if blueprintService.availableBlueprints.count > 1 {
                        blueprintPicker
                        Divider()
                    }
                    canvas
                }

                if pendingNormalized != nil {
                    nameInputBar
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.85), value: pendingNormalized != nil)
            .background(Color(.systemGroupedBackground))
            .navigationTitle(selectedBlueprint?.displayName ?? "Blueprint")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.medium)
                }
            }
            .task {
                await blueprintService.loadBlueprints(for: projectId)
                if let first = blueprintService.availableBlueprints.first {
                    selectedBlueprint = first
                    await loadImage(for: first)
                }
            }
            .confirmationDialog(
                tappedPin?.name ?? "",
                isPresented: $showPinInfo,
                titleVisibility: .visible
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(tappedPin?.locationTypeEnum.displayName ?? "")
            }
        }
    }

    // MARK: - Blueprint Picker

    private var blueprintPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(blueprintService.availableBlueprints) { bp in
                    Button {
                        selectedBlueprint = bp
                        pendingNormalized = nil
                        newName = ""
                        Task { await loadImage(for: bp) }
                    } label: {
                        Text(bp.displayName)
                            .font(.system(size: 13, weight: selectedBlueprint?.id == bp.id ? .semibold : .regular))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                selectedBlueprint?.id == bp.id
                                    ? Color.accentColor.opacity(0.12)
                                    : Color(.systemGray6),
                                in: Capsule()
                            )
                            .foregroundStyle(selectedBlueprint?.id == bp.id ? Color.accentColor : .secondary)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    // MARK: - Canvas

    @ViewBuilder
    private var canvas: some View {
        if blueprintService.isEmpty {
            emptyState
        } else if isLoadingImage {
            Spacer()
            ProgressView()
            Spacer()
        } else if let error = imageError {
            Spacer()
            Text(error).foregroundStyle(.secondary).font(.subheadline)
            Spacer()
        } else if let image = blueprintImage, let blueprint = selectedBlueprint {
            ZoomableBlueprintView(
                image: image,
                locations: locationViewModel.locations,
                drawingId: blueprint.id,
                pendingPin: pendingNormalized,
                onTap: { normalized in
                    pendingNormalized = normalized
                    if let last = lastSavedName {
                        newName = nextName(after: last)
                    } else {
                        newName = ""
                    }
                    isNameFocused = true
                },
                onTapPin: { loc in
                    tappedPin = loc
                    showPinInfo = true
                }
            )
        } else {
            Spacer()
            ProgressView()
            Spacer()
        }
    }

    // MARK: - Name Input Bar

    private var nameInputBar: some View {
        VStack(spacing: 0) {
            Divider()
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: newType.icon)
                        .font(.system(size: 14))
                        .foregroundStyle(newType.color)
                        .frame(width: 28, height: 28)
                        .background(newType.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))

                    TextField("Name this location", text: $newName)
                        .font(.system(size: 16))
                        .textFieldStyle(.plain)
                        .focused($isNameFocused)
                        .submitLabel(.done)
                        .onSubmit { save() }

                    if isSaving {
                        ProgressView().scaleEffect(0.8)
                    } else {
                        Button(action: save) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 28))
                                .foregroundStyle(newName.trimmingCharacters(in: .whitespaces).isEmpty ? Color(.systemGray4) : .green)
                        }
                        .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }

                    Button {
                        withAnimation {
                            pendingNormalized = nil
                            newName = ""
                            lastSavedName = nil
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(.secondary)
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach([LocationType.room, .zone, .unit, .area, .level, .building], id: \.self) { type in
                            Button {
                                newType = type
                            } label: {
                                Text(type.displayName)
                                    .font(.system(size: 12, weight: newType == type ? .semibold : .regular))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        newType == type
                                            ? type.color.opacity(0.15)
                                            : Color(.systemGray6),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(newType == type ? type.color : .secondary)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.regularMaterial)
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "doc.on.doc")
                .font(.system(size: 44, weight: .thin))
                .foregroundStyle(.quaternary)
            Text("No Blueprints")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
            Text("Upload floor plans in the project first.")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
            Spacer()
        }
    }

    // MARK: - Actions

    private func save() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, let point = pendingNormalized, let blueprint = selectedBlueprint else { return }
        isSaving = true

        Task {
            await locationViewModel.createLocation(
                name: name,
                type: newType,
                drawingId: blueprint.id,
                geometryX: Double(point.x),
                geometryY: Double(point.y)
            )
            lastSavedName = name
            newName = nextName(after: name)
            pendingNormalized = nil
            isSaving = false
        }
    }

    private func nextName(after name: String) -> String {
        let pattern = /^(.*?)(\d+)$/
        if let match = name.wholeMatch(of: pattern),
           let number = Int(match.2) {
            return "\(match.1)\(number + 1)"
        }
        return "\(name) 2"
    }

    // MARK: - Image Loading

    private func loadImage(for blueprint: LocationDrawing) async {
        isLoadingImage = true
        imageError = nil
        blueprintImage = nil

        do {
            let url = try await blueprintService.getCachedFileURL(for: blueprint)
            if blueprint.isPDF {
                blueprintImage = renderPDFToImage(url: url)
                if blueprintImage == nil { imageError = "Could not render PDF" }
            } else {
                if let data = try? Data(contentsOf: url), let img = UIImage(data: data) {
                    blueprintImage = img
                } else {
                    imageError = "Could not load image"
                }
            }
        } catch {
            imageError = error.localizedDescription
        }
        isLoadingImage = false
    }

    private func renderPDFToImage(url: URL) -> UIImage? {
        guard let doc = CGPDFDocument(url as CFURL), let page = doc.page(at: 1) else { return nil }
        let rect = page.getBoxRect(.mediaBox)
        let s = min(2048 / rect.width, 2048 / rect.height, 2.0)
        let size = CGSize(width: rect.width * s, height: rect.height * s)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            ctx.cgContext.translateBy(x: 0, y: size.height)
            ctx.cgContext.scaleBy(x: s, y: -s)
            ctx.cgContext.drawPDFPage(page)
        }
    }
}

// MARK: - Zoomable Blueprint (UIKit-backed)

private struct ZoomableBlueprintView: UIViewRepresentable {
    let image: UIImage
    let locations: [LocationWithProgress]
    let drawingId: UUID
    let pendingPin: CGPoint?
    let onTap: (CGPoint) -> Void
    let onTapPin: (LocationWithProgress) -> Void

    func makeUIView(context: Context) -> UIScrollView {
        let scrollView = UIScrollView()
        scrollView.delegate = context.coordinator
        scrollView.minimumZoomScale = 1.0
        scrollView.maximumZoomScale = 5.0
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.bouncesZoom = true
        scrollView.backgroundColor = .systemGray6

        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleAspectFit
        imageView.isUserInteractionEnabled = true
        imageView.tag = 100
        scrollView.addSubview(imageView)

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        imageView.addGestureRecognizer(tap)

        let doubleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        imageView.addGestureRecognizer(doubleTap)
        tap.require(toFail: doubleTap)

        context.coordinator.imageView = imageView
        context.coordinator.scrollView = scrollView

        return scrollView
    }

    func updateUIView(_ scrollView: UIScrollView, context: Context) {
        guard let imageView = scrollView.viewWithTag(100) as? UIImageView else { return }

        let containerSize = scrollView.bounds.size
        guard containerSize.width > 0 && containerSize.height > 0 else { return }

        let imageSize = image.size
        let fitScale = min(containerSize.width / imageSize.width, containerSize.height / imageSize.height)
        let displayW = imageSize.width * fitScale
        let displayH = imageSize.height * fitScale

        if imageView.frame.size != CGSize(width: displayW, height: displayH) {
            imageView.frame = CGRect(x: 0, y: 0, width: displayW, height: displayH)
            scrollView.contentSize = CGSize(width: displayW, height: displayH)
            centerImage(in: scrollView)
        }

        context.coordinator.onTap = onTap
        context.coordinator.onTapPin = onTapPin
        context.coordinator.locations = locations
        context.coordinator.drawingId = drawingId

        imageView.subviews.forEach { $0.removeFromSuperview() }

        let pinnedLocations = locations.filter { $0.drawingId == drawingId && $0.geometryX != nil && $0.geometryY != nil }
        for loc in pinnedLocations {
            let x = CGFloat(loc.geometryX!) * displayW
            let y = CGFloat(loc.geometryY!) * displayH
            let pinView = makePinUIView(for: loc, at: CGPoint(x: x, y: y), coordinator: context.coordinator)
            imageView.addSubview(pinView)
        }

        if let pending = pendingPin {
            let x = pending.x * displayW
            let y = pending.y * displayH
            let dot = UIView(frame: CGRect(x: x - 8, y: y - 8, width: 16, height: 16))
            dot.backgroundColor = UIColor.tintColor
            dot.layer.cornerRadius = 8
            dot.layer.borderWidth = 2
            dot.layer.borderColor = UIColor.white.cgColor
            dot.layer.shadowColor = UIColor.black.cgColor
            dot.layer.shadowOpacity = 0.3
            dot.layer.shadowRadius = 3
            dot.layer.shadowOffset = CGSize(width: 0, height: 1)
            imageView.addSubview(dot)
        }
    }

    private func centerImage(in scrollView: UIScrollView) {
        guard let imageView = scrollView.viewWithTag(100) else { return }
        let boundsSize = scrollView.bounds.size
        let contentSize = imageView.frame.size

        let offsetX = max((boundsSize.width - contentSize.width * scrollView.zoomScale) / 2, 0)
        let offsetY = max((boundsSize.height - contentSize.height * scrollView.zoomScale) / 2, 0)
        imageView.center = CGPoint(
            x: contentSize.width * scrollView.zoomScale / 2 + offsetX,
            y: contentSize.height * scrollView.zoomScale / 2 + offsetY
        )
    }

    private func makePinUIView(for loc: LocationWithProgress, at center: CGPoint, coordinator: Coordinator) -> UIView {
        let container = UIView(frame: CGRect(x: center.x - 30, y: center.y - 30, width: 60, height: 40))
        container.backgroundColor = .clear

        let circle = UIView(frame: CGRect(x: 17, y: 0, width: 26, height: 26))
        circle.backgroundColor = loc.locationTypeEnum.uiColor
        circle.layer.cornerRadius = 13
        circle.layer.shadowColor = UIColor.black.cgColor
        circle.layer.shadowOpacity = 0.25
        circle.layer.shadowRadius = 2
        circle.layer.shadowOffset = CGSize(width: 0, height: 1)

        let icon = UIImageView(image: UIImage(systemName: loc.locationTypeEnum.icon))
        icon.tintColor = .white
        icon.frame = CGRect(x: 5, y: 5, width: 16, height: 16)
        icon.contentMode = .scaleAspectFit
        circle.addSubview(icon)
        container.addSubview(circle)

        let label = UILabel(frame: CGRect(x: 0, y: 27, width: 60, height: 13))
        label.text = loc.name
        label.font = .systemFont(ofSize: 8, weight: .bold)
        label.textAlignment = .center
        label.textColor = .label
        label.backgroundColor = UIColor.systemBackground.withAlphaComponent(0.9)
        label.layer.cornerRadius = 3
        label.layer.masksToBounds = true
        container.addSubview(label)

        container.isUserInteractionEnabled = true
        let tap = PinTapGesture(target: coordinator, action: #selector(Coordinator.handlePinTap(_:)))
        tap.locationId = loc.id
        container.addGestureRecognizer(tap)

        return container
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    class Coordinator: NSObject, UIScrollViewDelegate {
        weak var imageView: UIImageView?
        weak var scrollView: UIScrollView?
        var onTap: ((CGPoint) -> Void)?
        var onTapPin: ((LocationWithProgress) -> Void)?
        var locations: [LocationWithProgress] = []
        var drawingId: UUID?

        func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            guard let imageView = imageView else { return }
            let boundsSize = scrollView.bounds.size
            let contentSize = imageView.frame.size
            let offsetX = max((boundsSize.width - contentSize.width * scrollView.zoomScale) / 2, 0)
            let offsetY = max((boundsSize.height - contentSize.height * scrollView.zoomScale) / 2, 0)
            imageView.center = CGPoint(
                x: contentSize.width * scrollView.zoomScale / 2 + offsetX,
                y: contentSize.height * scrollView.zoomScale / 2 + offsetY
            )
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let imageView = imageView else { return }
            let point = gesture.location(in: imageView)
            let nx = point.x / imageView.bounds.width
            let ny = point.y / imageView.bounds.height
            guard nx >= 0 && nx <= 1 && ny >= 0 && ny <= 1 else { return }
            onTap?(CGPoint(x: nx, y: ny))
        }

        @objc func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
            guard let scrollView = scrollView, let imageView = imageView else { return }
            if scrollView.zoomScale > 1.1 {
                scrollView.setZoomScale(1.0, animated: true)
            } else {
                let point = gesture.location(in: imageView)
                let zoomRect = CGRect(
                    x: point.x - imageView.bounds.width / 6,
                    y: point.y - imageView.bounds.height / 6,
                    width: imageView.bounds.width / 3,
                    height: imageView.bounds.height / 3
                )
                scrollView.zoom(to: zoomRect, animated: true)
            }
        }

        @objc func handlePinTap(_ gesture: PinTapGesture) {
            guard let locId = gesture.locationId,
                  let loc = locations.first(where: { $0.id == locId }) else { return }
            onTapPin?(loc)
        }
    }
}

private class PinTapGesture: UITapGestureRecognizer {
    var locationId: UUID?
}

