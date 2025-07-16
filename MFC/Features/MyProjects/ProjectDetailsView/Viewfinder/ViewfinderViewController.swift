import UIKit

/// A view controller that chooses the proper renderer based on a `ProjectFile` and manages the lifecycle of a `ViewfinderView`.
final class ViewfinderViewController: UIViewController {
    // MARK: - Properties
    private var projectFile: ProjectFile
    private var renderer: ViewfinderRenderer?
    private var viewfinder: ScrollableViewfinder!
    
    // MARK: - State Management
    private var isLoading = false
    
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
        view.backgroundColor = .systemBackground
        configureRenderer()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        cleanupRenderer()
    }
    
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        // Ensure cleanup happens even if viewWillDisappear is not called
        cleanupRenderer()
    }

    // MARK: - Renderer Management
    private func configureRenderer() {
        guard !isLoading else { return }
        isLoading = true
        
        // Clean up existing renderer
        cleanupRenderer()
        
        // Create new renderer using factory
        renderer = RendererFactory.createRenderer(for: projectFile)
        
        #if DEBUG
        print("[ViewfinderVC] Rendering file: \(projectFile.url.lastPathComponent) type: \(projectFile.type)")
        #endif
        
        // Render with completion handling
        renderer?.render(in: viewfinder, with: projectFile) { [weak self] state in
            DispatchQueue.main.async {
                self?.handleRendererStateChange(state)
            }
        }
    }
    
    private func handleRendererStateChange(_ state: RendererState) {
        isLoading = false
        
        switch state {
        case .idle:
            #if DEBUG
            print("[ViewfinderVC] Renderer state: idle")
            #endif
            
        case .loading:
            #if DEBUG
            print("[ViewfinderVC] Renderer state: loading")
            #endif
            
        case .loaded:
            #if DEBUG
            print("[ViewfinderVC] Renderer state: loaded successfully")
            #endif
            
        case .error(let message):
            #if DEBUG
            print("[ViewfinderVC] Renderer state: error - \(message)")
            #endif
            // Error UI is handled by the renderer itself
        }
    }
    
    private func cleanupRenderer() {
        renderer?.cleanUp()
        renderer = nil
        isLoading = false
    }

    // MARK: - Public API
    func updateFile(_ newFile: ProjectFile) {
        guard newFile.url != projectFile.url else { return }
        
        projectFile = newFile
        configureRenderer()
    }
    
    /// Get the current renderer state
    var currentRendererState: RendererState {
        return renderer?.state ?? .idle
    }
    
    /// Reset the current renderer
    func resetRenderer() {
        renderer?.reset()
        configureRenderer()
    }
}
