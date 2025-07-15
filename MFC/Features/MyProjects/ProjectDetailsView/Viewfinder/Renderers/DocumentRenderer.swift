import UIKit
import PDFKit

/// Renders PDF construction documents into the `ViewfinderView`.
final class DocumentRenderer: ViewfinderRenderer {
    private var pdfView: PDFView?

    func render(in view: ScrollableViewfinder, with file: ProjectFile) {
        guard file.type == .document else { return }

        // PDFs should fill the vertical space so that a single page height fits
        // between the custom header and tab bar.
        view.fitMode = .coverHeight

        let pdfView = PDFView(frame: view.bounds)
        pdfView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.backgroundColor = UIColor.systemBackground
        pdfView.autoScales = false // Let ScrollableViewfinder handle zoom
        pdfView.minScaleFactor = pdfView.scaleFactorForSizeToFit
        pdfView.maxScaleFactor = 20.0
        pdfView.usePageViewController(false)
        pdfView.displaysPageBreaks = false
        pdfView.displaysAsBook = false

        // Hide scroll indicators since ScrollableViewfinder handles scrolling
        if let scrollView = pdfView.subviews.first as? UIScrollView {
            scrollView.showsHorizontalScrollIndicator = false
            scrollView.showsVerticalScrollIndicator = false
        }

        if let pdfDocument = PDFDocument(url: file.url) {
            pdfView.document = pdfDocument

            // Set initial size based on first page
            if let firstPage = pdfDocument.page(at: 0) {
                let pageBounds = firstPage.bounds(for: .cropBox)
                let size = CGSize(width: pageBounds.width, height: pageBounds.height)
                pdfView.frame = CGRect(origin: .zero, size: size)
            }
        }

        view.displayContent(pdfView)
        self.pdfView = pdfView
    }

    func cleanUp() {
        pdfView?.document = nil
        pdfView?.removeFromSuperview()
        pdfView = nil
    }
}
