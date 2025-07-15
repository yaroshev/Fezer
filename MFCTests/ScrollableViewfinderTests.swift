import XCTest
@testable import MFC

final class ScrollableViewfinderTests: XCTestCase {

    func testFitZoomScaleCalculation() {
        // Container 1000×1000
        let containerFrame = CGRect(x: 0, y: 0, width: 1000, height: 1000)
        let viewfinder = ScrollableViewfinder(frame: containerFrame)

        // Content 2000×1000 (wider than container)
        let content = UIView(frame: CGRect(origin: .zero, size: CGSize(width: 2000, height: 1000)))
        viewfinder.displayContent(content)

        // Minimum zoom scale should be 0.5 to fit width
        let minZoom = viewfinder._testScrollView.minimumZoomScale
        XCTAssertEqual(minZoom, 0.5, accuracy: 0.001)

        // Current zoom scale should match minimum after display
        XCTAssertEqual(viewfinder._testScrollView.zoomScale, minZoom, accuracy: 0.001)
    }

    func testMaximumZoomScaleIsTwenty() {
        let viewfinder = ScrollableViewfinder(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        let content = UIView(frame: CGRect(origin: .zero, size: CGSize(width: 100, height: 100)))
        viewfinder.displayContent(content)

        XCTAssertEqual(viewfinder._testScrollView.maximumZoomScale, 20.0, accuracy: 0.001)
    }
} 