import SwiftUI
import PDFKit

/// A standardized PDF preview component that provides consistent behavior across the app.
/// 
/// Key Features:
/// - Zooms to fill top and bottom on initial load
/// - Allows zoom out to see full width for horizontal documents
/// - Handles both local and remote PDF files
/// - Provides proper error handling and loading states
/// - No conflicting gestures - uses native PDFKit zoom/pan
/// - Consistent behavior across all preview contexts
struct StandardizedPDFPreview: View {
    let data: Data?
    let url: URL?
    let fileName: String
    
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var pdfDocument: PDFDocument?
    
    init(data: Data, fileName: String = "Document") {
        self.data = data
        self.url = nil
        self.fileName = fileName
    }
    
    init(url: URL, fileName: String = "Document") {
        self.data = nil
        self.url = url
        self.fileName = fileName
    }
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                if let pdfDocument = pdfDocument {
                    PDFViewRepresentable(
                        document: pdfDocument,
                        containerSize: geometry.size
                    )
                } else if isLoading {
                    VStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.2)
                        Text("Loading PDF...")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                } else if let errorMessage = errorMessage {
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 40))
                            .foregroundColor(.orange)
                        Text("Failed to load PDF")
                            .font(.headline)
                        Text(errorMessage)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                        Button("Retry") {
                            loadPDF()
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding()
                } else {
                    VStack(spacing: 16) {
                        Image(systemName: "doc.text")
                            .font(.system(size: 40))
                            .foregroundColor(.gray)
                        Text("No PDF content")
                            .font(.headline)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .onAppear {
            loadPDF()
        }
    }
    
    private func loadPDF() {
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                let document: PDFDocument
                
                if let data = data {
                    // Load from data
                    guard let doc = PDFDocument(data: data) else {
                        throw PDFError.invalidData
                    }
                    document = doc
                } else if let url = url {
                    // Load from URL
                    if url.isFileURL {
                        guard let doc = PDFDocument(url: url) else {
                            throw PDFError.invalidFile
                        }
                        document = doc
                    } else {
                        // Remote URL - download first
                        let (data, _) = try await URLSession.shared.data(from: url)
                        guard let doc = PDFDocument(data: data) else {
                            throw PDFError.invalidData
                        }
                        document = doc
                    }
                } else {
                    throw PDFError.noSource
                }
                
                await MainActor.run {
                    self.pdfDocument = document
                    self.isLoading = false
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                }
            }
        }
    }
}

// MARK: - PDF View Representable
private struct PDFViewRepresentable: UIViewRepresentable {
    let document: PDFDocument
    let containerSize: CGSize
    
    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        
        // Configure PDF view for standardized behavior
        pdfView.document = document
        pdfView.autoScales = false // We'll handle scaling manually
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.backgroundColor = UIColor.systemBackground
        pdfView.isUserInteractionEnabled = true
        
        // Disable PDFKit's built-in page shadows and margins
        pdfView.pageShadowsEnabled = false
        pdfView.pageBreakMargins = UIEdgeInsets.zero
        pdfView.displaysPageBreaks = false
        pdfView.displaysAsBook = false
        
        // Configure zoom behavior
        pdfView.minScaleFactor = 0.1 // Allow zoom out to see full width
        pdfView.maxScaleFactor = 10.0 // Reasonable max zoom
        
        // Set initial scale to fill height while preserving aspect ratio
        if let firstPage = document.page(at: 0) {
            let pageBounds = firstPage.bounds(for: .mediaBox)
            let pageAspectRatio = pageBounds.width / pageBounds.height
            let containerAspectRatio = containerSize.width / containerSize.height
            
            let initialScale: CGFloat
            if pageAspectRatio > containerAspectRatio {
                // Wide document - scale to fit height
                initialScale = containerSize.height / pageBounds.height
            } else {
                // Tall document - scale to fit width
                initialScale = containerSize.width / pageBounds.width
            }
            
            pdfView.scaleFactor = initialScale
        }
        
        // Hide scroll indicators for cleaner look
        if let scrollView = pdfView.subviews.first as? UIScrollView {
            scrollView.showsHorizontalScrollIndicator = false
            scrollView.showsVerticalScrollIndicator = false
        }
        
        return pdfView
    }
    
    func updateUIView(_ uiView: PDFView, context: Context) {
        // Update if document changes
        if uiView.document != document {
            uiView.document = document
        }
    }
}

// MARK: - PDF Errors
private enum PDFError: LocalizedError {
    case noSource
    case invalidData
    case invalidFile
    case downloadFailed
    
    var errorDescription: String? {
        switch self {
        case .noSource:
            return "No PDF source provided"
        case .invalidData:
            return "Invalid PDF data"
        case .invalidFile:
            return "Invalid PDF file"
        case .downloadFailed:
            return "Failed to download PDF"
        }
    }
}

// MARK: - Preview
#if DEBUG
struct StandardizedPDFPreview_Previews: PreviewProvider {
    static var previews: some View {
        StandardizedPDFPreview(data: Data(), fileName: "Test.pdf")
    }
}
#endif 