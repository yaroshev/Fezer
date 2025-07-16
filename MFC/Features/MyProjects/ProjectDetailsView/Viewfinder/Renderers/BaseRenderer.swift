import UIKit

/// Base class for all viewfinder renderers providing common functionality
open class BaseRenderer: NSObject, ViewfinderRenderer {
    
    // MARK: - Properties
    public private(set) var state: RendererState = .idle
    public weak var container: ScrollableViewfinder?
    
    private var loadingView: UIActivityIndicatorView?
    private var errorView: UIView?
    
    // MARK: - State Management
    protected func updateState(_ newState: RendererState) {
        state = newState
        updateUIForState(newState)
    }
    
    private func updateUIForState(_ state: RendererState) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            
            switch state {
            case .idle:
                self.hideLoadingView()
                self.hideErrorView()
                
            case .loading:
                self.showLoadingView()
                self.hideErrorView()
                
            case .loaded:
                self.hideLoadingView()
                self.hideErrorView()
                
            case .error(let message):
                self.hideLoadingView()
                self.showErrorView(message: message)
            }
        }
    }
    
    // MARK: - Loading UI
    private func showLoadingView() {
        guard loadingView == nil else { return }
        
        let activityIndicator = UIActivityIndicatorView(style: .large)
        activityIndicator.color = .systemGray
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        activityIndicator.startAnimating()
        
        container?.addSubview(activityIndicator)
        
        NSLayoutConstraint.activate([
            activityIndicator.centerXAnchor.constraint(equalTo: container!.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: container!.centerYAnchor)
        ])
        
        loadingView = activityIndicator
    }
    
    private func hideLoadingView() {
        loadingView?.removeFromSuperview()
        loadingView = nil
    }
    
    // MARK: - Error UI
    private func showErrorView(message: String) {
        guard errorView == nil else { return }
        
        let errorContainer = UIView()
        errorContainer.backgroundColor = .systemBackground
        errorContainer.translatesAutoresizingMaskIntoConstraints = false
        
        let imageView = UIImageView()
        imageView.image = UIImage(systemName: "exclamationmark.triangle")
        imageView.tintColor = .systemOrange
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        
        let label = UILabel()
        label.text = message
        label.textColor = .secondaryLabel
        label.font = .preferredFont(forTextStyle: .body)
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        
        errorContainer.addSubview(imageView)
        errorContainer.addSubview(label)
        
        NSLayoutConstraint.activate([
            imageView.centerXAnchor.constraint(equalTo: errorContainer.centerXAnchor),
            imageView.topAnchor.constraint(equalTo: errorContainer.topAnchor, constant: 20),
            imageView.widthAnchor.constraint(equalToConstant: 48),
            imageView.heightAnchor.constraint(equalToConstant: 48),
            
            label.topAnchor.constraint(equalTo: imageView.bottomAnchor, constant: 16),
            label.leadingAnchor.constraint(equalTo: errorContainer.leadingAnchor, constant: 20),
            label.trailingAnchor.constraint(equalTo: errorContainer.trailingAnchor, constant: -20),
            label.bottomAnchor.constraint(equalTo: errorContainer.bottomAnchor, constant: -20)
        ])
        
        container?.addSubview(errorContainer)
        
        NSLayoutConstraint.activate([
            errorContainer.centerXAnchor.constraint(equalTo: container!.centerXAnchor),
            errorContainer.centerYAnchor.constraint(equalTo: container!.centerYAnchor),
            errorContainer.widthAnchor.constraint(lessThanOrEqualTo: container!.widthAnchor, multiplier: 0.8)
        ])
        
        errorView = errorContainer
    }
    
    private func hideErrorView() {
        errorView?.removeFromSuperview()
        errorView = nil
    }
    
    // MARK: - ViewfinderRenderer Implementation
    open func render(in view: ScrollableViewfinder, with file: ProjectFile, completion: @escaping (RendererState) -> Void) {
        container = view
        updateState(.loading)
        
        // Subclasses should override this method
        fatalError("Subclasses must override render(in:with:completion:)")
    }
    
    open func cleanUp() {
        updateState(.idle)
        hideLoadingView()
        hideErrorView()
        container = nil
    }
    
    open func reset() {
        cleanUp()
    }
    
    open func updateConfiguration() {
        // Subclasses can override to handle configuration updates
    }
    
    // MARK: - Utility Methods
    protected func executeOnMainQueue(_ block: @escaping () -> Void) {
        if Thread.isMainThread {
            block()
        } else {
            DispatchQueue.main.async(execute: block)
        }
    }
    
    protected func executeOnBackgroundQueue(_ block: @escaping () -> Void) {
        DispatchQueue.global(qos: .userInitiated).async(execute: block)
    }
    
    // MARK: - Logging
    protected func log(_ message: String, level: LogLevel = .info) {
        #if DEBUG
        let prefix = "[\(String(describing: type(of: self)))]"
        print("\(prefix) \(level.rawValue): \(message)")
        #endif
    }
    
    private enum LogLevel: String {
        case debug = "DEBUG"
        case info = "INFO"
        case warning = "WARN"
        case error = "ERROR"
    }
} 