import UIKit
import PDFKit
import SceneKit
import ModelIO
import SceneKit.ModelIO

/// A dead-simple, single-responsibility viewer that renders one `ProjectFile`.
/// – Images get a pinch-to-zoom `UIScrollView`.
/// – PDFs use `PDFView` with built-in navigation.
/// – 3-D models use `SCNView` with SceneKit’s default camera control.
final class FileViewerViewController: UIViewController {
    private var file: ProjectFile

    // Image-specific refs for better interaction
    private var scrollView: UIScrollView?
    private var imageView: UIImageView?
    private var hasCalculatedFit = false

    // PDF-specific
    private var pdfViewRef: PDFView?
    private var hasSetPDFMin = false
    
    // MARK: – Init
    init(file: ProjectFile) {
        self.file = file
        super.init(nibName: nil, bundle: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleMarkupActive(_:)), name: NotificationNames.markupInteractionActive, object: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    
    // MARK: – Lifecycle
    override func loadView() {
        view = buildView(for: file)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let scroll = scrollView, let imgView = imageView, !hasCalculatedFit else {
            // Still propagate viewport updates on layout
            notifyViewportChanged()
            return
        }
        calculateFitZoom(for: scroll, imageView: imgView)
        hasCalculatedFit = true

        // Ensure min zoom for PDF after layout when scaleFactor is known.
        if let pdf = pdfViewRef, !hasSetPDFMin {
            pdf.minScaleFactor = pdf.scaleFactor * 0.5 // allow zoom-out to half the fit size
            hasSetPDFMin = true
        }

        // Initial viewport broadcast after first layout
        notifyViewportChanged()
    }

    // MARK: - Public
    func updateFile(_ newFile: ProjectFile) {
        guard newFile.url != file.url else { return }
        // Reset state holders
        scrollView = nil
        imageView = nil
        pdfViewRef = nil
        hasCalculatedFit = false
        hasSetPDFMin = false

        file = newFile
        view = buildView(for: newFile)
        view.setNeedsLayout()
    }

    // MARK: – Markup interaction toggle
    @objc private func handleMarkupActive(_ note: Foundation.Notification) {
        guard let active = note.userInfo?["active"] as? Bool else { return }
        if let scroll = scrollView {
            scroll.isScrollEnabled = !active // pinch still works
        }
        if let pdf = pdfViewRef {
            pdf.isUserInteractionEnabled = !active // disables pan & selection
            // Re-enable pinch-to-zoom when locked by adding dummy recognizer
            if active {
                let pinch = UIPinchGestureRecognizer()
                pdf.addGestureRecognizer(pinch)
            } else {
                // Clean up – keep only PDFKit gestures
                pdf.gestureRecognizers?.removeAll(where: { $0 is UIPinchGestureRecognizer && $0.view === pdf })
            }
        }
    }
}

// MARK: – View builder
private extension FileViewerViewController {
    func buildView(for file: ProjectFile) -> UIView {
        switch file.type {
        case .image:    return makeImageView()
        case .document: return makePDFView()
        case .model3D:  return make3DView()
        case .unknown:  return UIView()
        }
    }

    func makeImageView() -> UIView {
        let scroll = UIScrollView()
        scroll.backgroundColor = .systemBackground
        scroll.delegate = self
        scroll.showsVerticalScrollIndicator = false
        scroll.showsHorizontalScrollIndicator = false

        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFit
        scroll.addSubview(imageView)

        if let img = UIImage(contentsOfFile: file.url.path) {
            imageView.image = img
            imageView.frame = CGRect(origin: .zero, size: img.size)
            scroll.contentSize = img.size
        }

        // Double-tap recogniser to toggle zoom states
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scroll.addGestureRecognizer(doubleTap)

        // Store refs for later fit calc
        self.scrollView = scroll
        self.imageView = imageView
        return scroll
    }
    
    func makePDFView() -> UIView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.backgroundColor = .systemBackground
        pdfView.document = PDFDocument(url: file.url)
        self.pdfViewRef = pdfView
        return pdfView
    }
    
    func make3DView() -> UIView {
        let sceneView = SCNView()
        sceneView.backgroundColor = .systemBackground
        sceneView.allowsCameraControl = true
        let scene = SCNScene()
        sceneView.scene = scene
        
        let asset = MDLAsset(url: file.url)
        let mdlScene = SCNScene(mdlAsset: asset)
        mdlScene.rootNode.childNodes.forEach { scene.rootNode.addChildNode($0) }
        return sceneView
    }
}

// MARK: – UIScrollViewDelegate
extension FileViewerViewController: UIScrollViewDelegate {
    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        return imageView
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        centerImage(in: scrollView)
        notifyViewportChanged()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        notifyViewportChanged()
    }
}

// MARK: – Image helpers
private extension FileViewerViewController {
    func calculateFitZoom(for scroll: UIScrollView, imageView: UIImageView) {
        guard imageView.bounds.size != .zero, scroll.bounds.size != .zero else { return }
        let widthScale  = scroll.bounds.width  / imageView.bounds.width
        let heightScale = scroll.bounds.height / imageView.bounds.height
        let fitScale = min(widthScale, heightScale)

        scroll.minimumZoomScale = fitScale
        scroll.maximumZoomScale = max(fitScale * 5, 10)
        scroll.zoomScale = fitScale
        centerImage(in: scroll)
    }

    func centerImage(in scroll: UIScrollView) {
        guard let imgView = imageView else { return }
        let offsetX = max((scroll.bounds.size.width  - scroll.contentSize.width)  * 0.5, 0)
        let offsetY = max((scroll.bounds.size.height - scroll.contentSize.height) * 0.5, 0)
        imgView.center = CGPoint(x: scroll.contentSize.width * 0.5 + offsetX,
                                 y: scroll.contentSize.height * 0.5 + offsetY)
    }

    @objc func handleDoubleTap(_ recognizer: UITapGestureRecognizer) {
        guard let scroll = scrollView else { return }
        let newScale: CGFloat
        if abs(scroll.zoomScale - scroll.minimumZoomScale) < 0.01 {
            newScale = min(scroll.maximumZoomScale, scroll.minimumZoomScale * 2)
        } else {
            newScale = scroll.minimumZoomScale
        }
        let tapPoint = recognizer.location(in: imageView)
        let size = CGSize(width: scroll.bounds.width / newScale, height: scroll.bounds.height / newScale)
        let origin = CGPoint(x: tapPoint.x - size.width/2, y: tapPoint.y - size.height/2)
        scroll.zoom(to: CGRect(origin: origin, size: size), animated: true)
    }

    // MARK: – Viewport Notification
    private func notifyViewportChanged() {
        var contentFrame: CGRect = .zero
        if let imgView = imageView {
            contentFrame = imgView.convert(imgView.bounds, to: nil)
        } else if let pdf = pdfViewRef {
            contentFrame = pdf.convert(pdf.bounds, to: nil)
        }
        NotificationCenter.default.post(
            name: NotificationNames.blueprintViewportChanged,
            object: nil,
            userInfo: ["contentFrame": contentFrame]
        )
    }
} 