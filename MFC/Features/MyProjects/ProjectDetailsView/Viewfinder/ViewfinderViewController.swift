import UIKit

/// A view controller that chooses the proper renderer based on a `ProjectFile` and manages the lifecycle of a `ViewfinderView`.
final class ViewfinderViewController: UIViewController {
    // MARK: - Properties
    private var projectFile: ProjectFile
    private var renderer: ViewfinderRenderer?
    private var viewfinder: ScrollableViewfinder!

    // MARK: - Init
    init(file: ProjectFile) {
        self.projectFile = file
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Lifecycle
    override func loadView() {
        viewfinder = ScrollableViewfinder()
        view = viewfinder
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.systemBackground
        configureRenderer()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        renderer?.cleanUp()
    }

    // MARK: - Helpers
    private func configureRenderer() {
        switch projectFile.type {
        case .image:
            renderer = ImageRenderer()
        case .document:
            renderer = DocumentRenderer()
        case .model3D:
            renderer = Model3DRenderer()
        case .unknown:
            // Fallback: inspect URL string for common patterns
            let lower = projectFile.url.lastPathComponent.lowercased()
            if lower.hasSuffix(".pdf") {
                renderer = DocumentRenderer()
            } else if [".png", ".jpg", ".jpeg", ".heic", ".tiff", ".bmp", ".gif"].contains(where: { lower.hasSuffix($0) }) {
                renderer = ImageRenderer()
            } else {
                // Default to ImageRenderer – it'll attempt to load whatever data it gets
                renderer = ImageRenderer()
            }
        }

        #if DEBUG
        print("[ViewfinderVC] Rendering file: \(projectFile.url.lastPathComponent) type: \(projectFile.type)")
        #endif
        renderer?.render(in: viewfinder, with: projectFile)
    }

    // MARK: - Public
    func updateFile(_ newFile: ProjectFile) {
        guard newFile.url != projectFile.url else { return }
        renderer?.cleanUp()
        self.projectFile = newFile
        configureRenderer()
    }
}
