import UIKit

/// A high-quality, Apple-style scroll/zoom/rotate container that replaces the custom
/// `PanHandler`/`ZoomHandler` solution.  It embeds a single `UIScrollView` with
/// appropriate delegate hooks and exposes an API identical to `ViewfinderView`
/// so that existing renderers can keep working.
public final class ScrollableViewfinder: UIView, UIScrollViewDelegate {

    // MARK: - Fit behaviour
    /// Determines how the content is initially fitted inside the viewport.
    public enum FitMode {
        /// Preserve entire content, potentially leaving gutters (legacy behaviour).
        case contain
        /// Fill the vertical dimension; might require horizontal scrolling.
        case coverHeight
        /// Fill the horizontal dimension; might require vertical scrolling.
        case coverWidth
    }

    /// Current fit mode. Changing this triggers a fresh fit on next layout pass.
    public var fitMode: FitMode = .contain {
        didSet { needsInitialFit = true; setNeedsLayout() }
    }

    // MARK: - Subviews
    private let scrollView = UIScrollView()
    private let contentContainer = UIView() // Hosts the renderer's view

    // MARK: - State
    private var rotationAngle: CGFloat = 0 // Radians
    private var needsInitialFit = false

    // MARK: - Init
    override init(frame: CGRect) {
        super.init(frame: frame)
        commonInit()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        commonInit()
    }

    private func commonInit() {
        backgroundColor = .systemBackground

        // Configure scroll-view first
        scrollView.delegate = self
        scrollView.bounces = true
        scrollView.bouncesZoom = true
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.decelerationRate = .fast
        scrollView.minimumZoomScale = 1.0
        scrollView.maximumZoomScale = 20.0
        addSubview(scrollView)

        // Fill whole bounds – autoresizing for rotation support
        scrollView.frame = bounds
        scrollView.autoresizingMask = [.flexibleWidth, .flexibleHeight]

        // Content container
        scrollView.addSubview(contentContainer)

        // Gestures
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(doubleTap)

        let rotationGesture = UIRotationGestureRecognizer(target: self, action: #selector(handleRotation(_:)))
        addGestureRecognizer(rotationGesture)

        // Accessibility
        isAccessibilityElement = true
        accessibilityTraits = .allowsDirectInteraction
    }

    // MARK: - Public API
    /// Removes any existing content and adds the supplied view.
    /// - Parameter view: View to display. Its intrinsic size is used to compute the
    ///   initial zoom so that the content fits within the container.
    func displayContent(_ view: UIView) {
        // Clean slate
        contentContainer.subviews.forEach { $0.removeFromSuperview() }
        rotationAngle = 0
        contentContainer.transform = .identity

        // Attach new content
        view.frame = contentContainer.bounds
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentContainer.addSubview(view)

        // Determine the content size based on the view's intrinsic size (if any).
        let targetSize: CGSize
        if view.bounds.size != .zero {
            targetSize = view.bounds.size
        } else if view.intrinsicContentSize != .zero {
            targetSize = view.intrinsicContentSize
        } else {
            targetSize = bounds.size
        }
        contentContainer.frame = CGRect(origin: .zero, size: targetSize)
        scrollView.contentSize = targetSize

        needsInitialFit = true
        setNeedsLayout()
    }

    /// Programmatically resets zoom & rotation to the initial “fit” state.
    func resetView(animated: Bool = true) {
        rotationAngle = 0
        contentContainer.transform = .identity
        recalculateFitZoom()
        if animated {
            UIView.animate(withDuration: 0.25) { self.centerContentIfNeeded() }
        } else {
            centerContentIfNeeded()
        }
    }

    // Ensure we calculate fit zoom when bounds are known
    public override func layoutSubviews() {
        super.layoutSubviews()
        if needsInitialFit {
            recalculateFitZoom()
            centerContentIfNeeded()
            needsInitialFit = false
        }
    }

    // MARK: - Gestures
    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        // Toggle between fit and 3× zoom.
        let targetZoom: CGFloat
        if abs(scrollView.zoomScale - scrollView.minimumZoomScale) < 0.01 {
            targetZoom = min(scrollView.maximumZoomScale, scrollView.minimumZoomScale * 3)
        } else {
            targetZoom = scrollView.minimumZoomScale
        }
        let point = gesture.location(in: contentContainer)
        zoom(to: point, scale: targetZoom, animated: true)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    @objc private func handleRotation(_ gesture: UIRotationGestureRecognizer) {
        switch gesture.state {
        case .began:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .changed:
            rotationAngle += gesture.rotation
            gesture.rotation = 0
            contentContainer.transform = CGAffineTransform(rotationAngle: rotationAngle)
            adjustContentSizeAfterRotation()
        case .ended, .cancelled:
            // Optionally snap to 90-degree increments for nicer docs/images.
            let snap = CGFloat.pi / 2
            let remainder = rotationAngle.truncatingRemainder(dividingBy: snap)
            if abs(remainder) > snap / 4 {
                rotationAngle += (rotationAngle > 0 ? snap - remainder : -snap - remainder)
            } else {
                rotationAngle -= remainder
            }
            UIView.animate(withDuration: 0.2) {
                self.contentContainer.transform = CGAffineTransform(rotationAngle: self.rotationAngle)
                self.adjustContentSizeAfterRotation()
            }
        default: break
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    // MARK: - UIScrollViewDelegate
    public func viewForZooming(in scrollView: UIScrollView) -> UIView? { contentContainer }

    public func scrollViewDidZoom(_ scrollView: UIScrollView) {
        centerContentIfNeeded()
        if abs(scrollView.zoomScale - scrollView.minimumZoomScale) < 0.01 ||
           abs(scrollView.zoomScale - scrollView.maximumZoomScale) < 0.01 {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    // MARK: - Helpers
    private func recalculateFitZoom() {
        // Guard against cases where the view hasn’t been laid out yet – bounds may
        // still be .zero during the initial load cycle which would make scale
        // calculations blow up (division by zero → NaN → crash when setting
        // contentOffset). We’ll retry on the next layout pass once bounds are set.
        guard contentContainer.bounds.size != .zero,
              bounds.width > 0, bounds.height > 0 else { return }
        let widthScale = bounds.width / contentContainer.bounds.width
        let heightScale = bounds.height / contentContainer.bounds.height

        // Choose scale based on fit mode.
        let fitScale: CGFloat
        switch fitMode {
        case .contain:
            fitScale = min(widthScale, heightScale, 1.0)
        case .coverHeight:
            // Allow scaling up if content is shorter than viewport
            fitScale = min(heightScale, scrollView.maximumZoomScale)
        case .coverWidth:
            fitScale = min(widthScale, scrollView.maximumZoomScale)
        }
        // Determine how far the user can zoom out. For coverHeight/coverWidth we
        // allow zoom-out to the smaller dimension (so they can see the full
        // width or height respectively).
        let naturalMinScale = min(widthScale, heightScale, 1.0)

        // Prevent pathological values – UIScrollView will crash if we pass 0/NaN.
        let clampedFitScale = max(fitScale, 0.01)
        let clampedMinScale = max(naturalMinScale, 0.01)

        scrollView.minimumZoomScale = clampedMinScale
        scrollView.setZoomScale(clampedFitScale, animated: false)

        // After applying the fit zoom we want to show the centre of the content
        // rather than the top-left corner so that users see the page “framed”
        // instead of an arbitrary edge. We calculate the visible region size in
        // un-scaled (content) coordinates and offset to its midpoint.
        let visibleWidth = bounds.width / clampedFitScale
        let visibleHeight = bounds.height / clampedFitScale
        var offsetX = max((scrollView.contentSize.width - visibleWidth) / 2, 0)
        var offsetY = max((scrollView.contentSize.height - visibleHeight) / 2, 0)

        switch fitMode {
        case .coverHeight:
            // Align top edge when filling height; keep horizontal centring.
            offsetY = 0
        case .coverWidth:
            // Align left edge when filling width; keep vertical centring.
            offsetX = 0
        case .contain:
            break
        }
        scrollView.contentOffset = CGPoint(x: offsetX, y: offsetY)
    }

    private func centerContentIfNeeded() {
        let offsetX = max((bounds.width - scrollView.contentSize.width) * 0.5, 0)
        let offsetY = max((bounds.height - scrollView.contentSize.height) * 0.5, 0)
        contentContainer.center = CGPoint(x: scrollView.contentSize.width * 0.5 + offsetX,
                                          y: scrollView.contentSize.height * 0.5 + offsetY)
    }

    private func zoom(to point: CGPoint, scale: CGFloat, animated: Bool) {
        let size = CGSize(width: bounds.width / scale, height: bounds.height / scale)
        let origin = CGPoint(x: point.x - size.width / 2, y: point.y - size.height / 2)
        let rect = CGRect(origin: origin, size: size)
        scrollView.zoom(to: rect, animated: animated)
    }

    private func adjustContentSizeAfterRotation() {
        // After rotation the bounding box size changes → update scrollView contentSize.
        let rotatedBounds = contentContainer.bounds.applying(contentContainer.transform)
        scrollView.contentSize = CGSize(width: abs(rotatedBounds.size.width),
                                        height: abs(rotatedBounds.size.height))
        centerContentIfNeeded()
    }

    // MARK: - Dynamic content updates
    /// Call this when the underlying content’s dimensions become known *after* the
    /// initial display (e.g. after an image or PDF finishes loading). The view will
    /// resize the container, update the scroll-view content size, and recompute the
    /// fit-to-screen zoom if the user hasn’t interacted yet.
    public func updateContentSize(to newSize: CGSize) {
        guard newSize != .zero, newSize != contentContainer.bounds.size else { return }

        contentContainer.frame.size = newSize
        scrollView.contentSize = newSize

        // If the user hasn’t zoomed yet (we’re still at min scale), update fit zoom.
        if abs(scrollView.zoomScale - scrollView.minimumZoomScale) < 0.01 {
            recalculateFitZoom()
        }
        centerContentIfNeeded()
    }

#if DEBUG
    /// Exposes the underlying scroll view for unit testing purposes.
    var _testScrollView: UIScrollView { scrollView }
#endif
} 
