import UIKit
import PDFKit

/// Renders PDF construction documents into the `ViewfinderView`.
final class DocumentRenderer: BaseRenderer {
    
    // MARK: - Properties
    private var pdfView: PDFView?
    
    // MARK: - Configuration
    private struct Configuration {
        static let minScaleFactor: CGFloat = 0.1
        static let maxScaleFactor: CGFloat = 10.0
    }
    
    // MARK: - ViewfinderRenderer Implementation
    override func render(in view: ScrollableViewfinder, with file: ProjectFile, completion: @escaping (RendererState) -> Void) {
        super.render(in: view, with: file) { _ in }
        
        guard file.type == .document else {
            updateState(.error("Invalid file type for document renderer"))
            completion(.error("Invalid file type for document renderer"))
            return
        }
        
        log("Starting PDF render for: \(file.fileName)")
        
        // Configure viewfinder for documents
        view.fitMode = .coverHeight
        
        // Create and configure PDF view
        let pdfView = PDFView()
        pdfView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.backgroundColor = .systemBackground
        
        // Let ScrollableViewfinder handle zoom and gestures
        pdfView.autoScales = false
        pdfView.minScaleFactor = Configuration.minScaleFactor
        pdfView.maxScaleFactor = Configuration.maxScaleFactor
        pdfView.usePageViewController(false)
        pdfView.displaysPageBreaks = false
        pdfView.displaysAsBook = false
        
        // Hide scroll indicators since ScrollableViewfinder handles scrolling
        if let scrollView = pdfView.subviews.first as? UIScrollView {
            scrollView.showsHorizontalScrollIndicator = false
            scrollView.showsVerticalScrollIndicator = false
        }
        
        view.displayContent(pdfView)
        self.pdfView = pdfView
        
        // Load PDF document
        loadPDFDocument(from: file.url, completion: completion)
    }
    
    override func cleanUp() {
        log("Cleaning up document renderer")
        pdfView?.document = nil
        pdfView?.removeFromSuperview()
        pdfView = nil
        super.cleanUp()
    }
    
    // MARK: - PDF Loading
    private func loadPDFDocument(from url: URL, completion: @escaping (RendererState) -> Void) {
        executeOnBackgroundQueue { [weak self] in
            guard let self = self else { return }
            
            // Check if file exists and is accessible
            guard FileManager.default.fileExists(atPath: url.path) else {
                self.executeOnMainQueue {
                    self.updateState(.error("PDF file not found"))
                    completion(.error("PDF file not found"))
                }
                return
            }
            
            // Load PDF document
            guard let pdfDocument = PDFDocument(url: url) else {
                self.executeOnMainQueue {
                    self.updateState(.error("Failed to load PDF document"))
                    completion(.error("Failed to load PDF document"))
                }
                return
            }
            
            self.executeOnMainQueue {
                self.pdfView?.document = pdfDocument
                
                // Set initial size based on first page
                if let firstPage = pdfDocument.page(at: 0) {
                    let pageBounds = firstPage.bounds(for: .mediaBox)
                    let size = CGSize(width: pageBounds.width, height: pageBounds.height)
                    
                    // Update the PDF view frame and container content size
                    self.pdfView?.frame = CGRect(origin: .zero, size: size)
                    self.container?.updateContentSize(to: size)
                    
                    self.log("Loaded PDF with \(pdfDocument.pageCount) pages, first page size: \(size)")
                }
                
                self.updateState(.loaded)
                completion(.loaded)
            }
        }
    }
}
