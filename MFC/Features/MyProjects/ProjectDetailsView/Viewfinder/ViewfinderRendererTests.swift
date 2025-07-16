import XCTest
@testable import MFC

final class ViewfinderRendererTests: XCTestCase {
    
    // MARK: - Test Properties
    private var mockContainer: MockScrollableViewfinder!
    private var testImageURL: URL!
    private var testPDFURL: URL!
    private var test3DModelURL: URL!
    private var testUnknownFileURL: URL!
    
    // MARK: - Setup and Teardown
    override func setUpWithError() throws {
        try super.setUpWithError()
        
        mockContainer = MockScrollableViewfinder()
        
        // Create test URLs
        let bundle = Bundle(for: type(of: self))
        testImageURL = bundle.url(forResource: "test_image", withExtension: "png") ?? 
                      URL(fileURLWithPath: "/tmp/test_image.png")
        testPDFURL = bundle.url(forResource: "test_document", withExtension: "pdf") ?? 
                    URL(fileURLWithPath: "/tmp/test_document.pdf")
        test3DModelURL = bundle.url(forResource: "test_model", withExtension: "usdz") ?? 
                        URL(fileURLWithPath: "/tmp/test_model.usdz")
        testUnknownFileURL = URL(fileURLWithPath: "/tmp/test_unknown.xyz")
    }
    
    override func tearDownWithError() throws {
        mockContainer = nil
        testImageURL = nil
        testPDFURL = nil
        test3DModelURL = nil
        testUnknownFileURL = nil
        try super.tearDownWithError()
    }
    
    // MARK: - RendererFactory Tests
    func testRendererFactoryCreatesCorrectRenderers() {
        // Test image renderer
        let imageFile = ProjectFile(url: testImageURL)
        let imageRenderer = RendererFactory.createRenderer(for: imageFile)
        XCTAssertTrue(imageRenderer is ImageRenderer)
        
        // Test document renderer
        let documentFile = ProjectFile(url: testPDFURL)
        let documentRenderer = RendererFactory.createRenderer(for: documentFile)
        XCTAssertTrue(documentRenderer is DocumentRenderer)
        
        // Test 3D model renderer
        let modelFile = ProjectFile(url: test3DModelURL)
        let modelRenderer = RendererFactory.createRenderer(for: modelFile)
        XCTAssertTrue(modelRenderer is Model3DRenderer)
        
        // Test unknown file renderer
        let unknownFile = ProjectFile(url: testUnknownFileURL)
        let unknownRenderer = RendererFactory.createRenderer(for: unknownFile)
        XCTAssertTrue(unknownRenderer is FallbackRenderer)
    }
    
    func testRendererFactoryFallbackForUnknownExtensions() {
        // Test PDF fallback
        let pdfFile = ProjectFile(url: URL(fileURLWithPath: "/tmp/test.pdf"))
        let pdfRenderer = RendererFactory.createRenderer(for: pdfFile)
        XCTAssertTrue(pdfRenderer is DocumentRenderer)
        
        // Test image fallback
        let imageFile = ProjectFile(url: URL(fileURLWithPath: "/tmp/test.jpg"))
        let imageRenderer = RendererFactory.createRenderer(for: imageFile)
        XCTAssertTrue(imageRenderer is ImageRenderer)
    }
    
    // MARK: - BaseRenderer Tests
    func testBaseRendererStateManagement() {
        let renderer = MockRenderer()
        
        // Test initial state
        XCTAssertEqual(renderer.state, .idle)
        
        // Test state transitions
        renderer.updateState(.loading)
        XCTAssertEqual(renderer.state, .loading)
        
        renderer.updateState(.loaded)
        XCTAssertEqual(renderer.state, .loaded)
        
        renderer.updateState(.error("Test error"))
        XCTAssertEqual(renderer.state, .error("Test error"))
    }
    
    func testBaseRendererCleanup() {
        let renderer = MockRenderer()
        renderer.container = mockContainer
        
        renderer.updateState(.loading)
        XCTAssertEqual(renderer.state, .loading)
        
        renderer.cleanUp()
        XCTAssertEqual(renderer.state, .idle)
        XCTAssertNil(renderer.container)
    }
    
    // MARK: - ImageRenderer Tests
    func testImageRendererInitialization() {
        let renderer = ImageRenderer()
        XCTAssertEqual(renderer.state, .idle)
        XCTAssertNil(renderer.container)
    }
    
    func testImageRendererWithInvalidFileType() {
        let renderer = ImageRenderer()
        let documentFile = ProjectFile(url: testPDFURL)
        
        let expectation = XCTestExpectation(description: "Renderer completion")
        
        renderer.render(in: mockContainer, with: documentFile) { state in
            XCTAssertEqual(state, .error("Invalid file type for image renderer"))
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 1.0)
    }
    
    // MARK: - DocumentRenderer Tests
    func testDocumentRendererInitialization() {
        let renderer = DocumentRenderer()
        XCTAssertEqual(renderer.state, .idle)
        XCTAssertNil(renderer.container)
    }
    
    func testDocumentRendererWithInvalidFileType() {
        let renderer = DocumentRenderer()
        let imageFile = ProjectFile(url: testImageURL)
        
        let expectation = XCTestExpectation(description: "Renderer completion")
        
        renderer.render(in: mockContainer, with: imageFile) { state in
            XCTAssertEqual(state, .error("Invalid file type for document renderer"))
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 1.0)
    }
    
    // MARK: - Model3DRenderer Tests
    func testModel3DRendererInitialization() {
        let renderer = Model3DRenderer()
        XCTAssertEqual(renderer.state, .idle)
        XCTAssertNil(renderer.container)
    }
    
    func testModel3DRendererWithInvalidFileType() {
        let renderer = Model3DRenderer()
        let imageFile = ProjectFile(url: testImageURL)
        
        let expectation = XCTestExpectation(description: "Renderer completion")
        
        renderer.render(in: mockContainer, with: imageFile) { state in
            XCTAssertEqual(state, .error("Invalid file type for 3D model renderer"))
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 1.0)
    }
    
    // MARK: - FallbackRenderer Tests
    func testFallbackRendererInitialization() {
        let renderer = FallbackRenderer()
        XCTAssertEqual(renderer.state, .idle)
        XCTAssertNil(renderer.container)
    }
    
    func testFallbackRendererRendersSuccessfully() {
        let renderer = FallbackRenderer()
        let unknownFile = ProjectFile(url: testUnknownFileURL)
        
        let expectation = XCTestExpectation(description: "Renderer completion")
        
        renderer.render(in: mockContainer, with: unknownFile) { state in
            XCTAssertEqual(state, .loaded)
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 2.0)
    }
    
    // MARK: - ViewfinderViewController Tests
    func testViewfinderViewControllerInitialization() {
        let file = ProjectFile(url: testImageURL)
        let viewController = ViewfinderViewController(file: file)
        
        XCTAssertEqual(viewController.currentRendererState, .idle)
    }
    
    func testViewfinderViewControllerFileUpdate() {
        let file = ProjectFile(url: testImageURL)
        let viewController = ViewfinderViewController(file: file)
        
        let newFile = ProjectFile(url: testPDFURL)
        viewController.updateFile(newFile)
        
        // State should be loading after update
        XCTAssertEqual(viewController.currentRendererState, .loading)
    }
    
    func testViewfinderViewControllerReset() {
        let file = ProjectFile(url: testImageURL)
        let viewController = ViewfinderViewController(file: file)
        
        viewController.resetRenderer()
        
        // State should be loading after reset
        XCTAssertEqual(viewController.currentRendererState, .loading)
    }
}

// MARK: - Mock Classes
private class MockScrollableViewfinder: ScrollableViewfinder {
    var displayContentCalled = false
    var updateContentSizeCalled = false
    var lastContentSize: CGSize = .zero
    
    override func displayContent(_ view: UIView) {
        displayContentCalled = true
        super.displayContent(view)
    }
    
    override func updateContentSize(to newSize: CGSize) {
        updateContentSizeCalled = true
        lastContentSize = newSize
        super.updateContentSize(to: newSize)
    }
}

private class MockRenderer: BaseRenderer {
    override func render(in view: ScrollableViewfinder, with file: ProjectFile, completion: @escaping (RendererState) -> Void) {
        super.render(in: view, with: file) { _ in }
        updateState(.loaded)
        completion(.loaded)
    }
} 