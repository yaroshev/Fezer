import UIKit

/// Renders unsupported or corrupted files with a consistent fallback experience.
final class FallbackRenderer: BaseRenderer {
    
    // MARK: - Properties
    private var fallbackView: UIView?
    
    // MARK: - Configuration
    private struct Configuration {
        static let iconSize: CGFloat = 64
        static let spacing: CGFloat = 16
        static let cornerRadius: CGFloat = 12
    }
    
    // MARK: - ViewfinderRenderer Implementation
    override func render(in view: ScrollableViewfinder, with file: ProjectFile, completion: @escaping (RendererState) -> Void) {
        super.render(in: view, with: file) { _ in }
        
        log("Starting fallback render for: \(file.fileName)")
        
        // Configure viewfinder for fallback content
        view.fitMode = .contain
        
        // Create fallback view
        let fallbackView = createFallbackView(for: file)
        view.displayContent(fallbackView)
        self.fallbackView = fallbackView
        
        // Simulate loading delay for consistency
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.updateState(.loaded)
            completion(.loaded)
        }
    }
    
    override func cleanUp() {
        log("Cleaning up fallback renderer")
        fallbackView?.removeFromSuperview()
        fallbackView = nil
        super.cleanUp()
    }
    
    // MARK: - Fallback UI Creation
    private func createFallbackView(for file: ProjectFile) -> UIView {
        let containerView = UIView()
        containerView.backgroundColor = .systemBackground
        containerView.translatesAutoresizingMaskIntoConstraints = false
        
        // Create icon
        let iconView = UIImageView()
        iconView.image = iconForFile(file)
        iconView.tintColor = .systemGray
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        
        // Create title label
        let titleLabel = UILabel()
        titleLabel.text = "Unsupported File Type"
        titleLabel.font = .preferredFont(forTextStyle: .title2)
        titleLabel.textColor = .label
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        
        // Create subtitle label
        let subtitleLabel = UILabel()
        subtitleLabel.text = file.fileName
        subtitleLabel.font = .preferredFont(forTextStyle: .body)
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.textAlignment = .center
        subtitleLabel.numberOfLines = 0
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        
        // Create description label
        let descriptionLabel = UILabel()
        descriptionLabel.text = descriptionForFile(file)
        descriptionLabel.font = .preferredFont(forTextStyle: .caption)
        descriptionLabel.textColor = .tertiaryLabel
        descriptionLabel.textAlignment = .center
        descriptionLabel.numberOfLines = 0
        descriptionLabel.translatesAutoresizingMaskIntoConstraints = false
        
        // Create file info view
        let fileInfoView = createFileInfoView(for: file)
        
        // Add subviews
        containerView.addSubview(iconView)
        containerView.addSubview(titleLabel)
        containerView.addSubview(subtitleLabel)
        containerView.addSubview(descriptionLabel)
        containerView.addSubview(fileInfoView)
        
        // Configure constraints
        NSLayoutConstraint.activate([
            // Icon
            iconView.centerXAnchor.constraint(equalTo: containerView.centerXAnchor),
            iconView.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 40),
            iconView.widthAnchor.constraint(equalToConstant: Configuration.iconSize),
            iconView.heightAnchor.constraint(equalToConstant: Configuration.iconSize),
            
            // Title
            titleLabel.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: Configuration.spacing),
            titleLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -20),
            
            // Subtitle
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
            subtitleLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 20),
            subtitleLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -20),
            
            // Description
            descriptionLabel.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: Configuration.spacing),
            descriptionLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 20),
            descriptionLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -20),
            
            // File info
            fileInfoView.topAnchor.constraint(equalTo: descriptionLabel.bottomAnchor, constant: Configuration.spacing),
            fileInfoView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 20),
            fileInfoView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -20),
            fileInfoView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -40)
        ])
        
        return containerView
    }
    
    private func createFileInfoView(for file: ProjectFile) -> UIView {
        let containerView = UIView()
        containerView.backgroundColor = .secondarySystemBackground
        containerView.layer.cornerRadius = Configuration.cornerRadius
        containerView.translatesAutoresizingMaskIntoConstraints = false
        
        let stackView = UIStackView()
        stackView.axis = .vertical
        stackView.spacing = 8
        stackView.translatesAutoresizingMaskIntoConstraints = false
        
        // File type
        let typeRow = createInfoRow(title: "Type", value: file.type.rawValue)
        stackView.addArrangedSubview(typeRow)
        
        // File size
        if let fileSize = file.fileSize {
            let sizeRow = createInfoRow(title: "Size", value: formatFileSize(fileSize))
            stackView.addArrangedSubview(sizeRow)
        }
        
        // Created date
        if let createdDate = file.createdDate {
            let dateRow = createInfoRow(title: "Created", value: formatDate(createdDate))
            stackView.addArrangedSubview(dateRow)
        }
        
        containerView.addSubview(stackView)
        
        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 12),
            stackView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 12),
            stackView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -12),
            stackView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -12)
        ])
        
        return containerView
    }
    
    private func createInfoRow(title: String, value: String) -> UIView {
        let containerView = UIView()
        containerView.translatesAutoresizingMaskIntoConstraints = false
        
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .preferredFont(forTextStyle: .caption)
        titleLabel.textColor = .secondaryLabel
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        
        let valueLabel = UILabel()
        valueLabel.text = value
        valueLabel.font = .preferredFont(forTextStyle: .caption)
        valueLabel.textColor = .label
        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        
        containerView.addSubview(titleLabel)
        containerView.addSubview(valueLabel)
        
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            titleLabel.topAnchor.constraint(equalTo: containerView.topAnchor),
            titleLabel.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
            
            valueLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            valueLabel.topAnchor.constraint(equalTo: containerView.topAnchor),
            valueLabel.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
            
            titleLabel.widthAnchor.constraint(equalTo: containerView.widthAnchor, multiplier: 0.3)
        ])
        
        return containerView
    }
    
    // MARK: - Helper Methods
    private func iconForFile(_ file: ProjectFile) -> UIImage? {
        let ext = file.url.pathExtension.lowercased()
        
        // Try to match common file types
        if ["doc", "docx", "pages"].contains(ext) {
            return UIImage(systemName: "doc.text")
        } else if ["xls", "xlsx", "numbers"].contains(ext) {
            return UIImage(systemName: "tablecells")
        } else if ["ppt", "pptx", "keynote"].contains(ext) {
            return UIImage(systemName: "chart.bar.doc.horizontal")
        } else if ["txt", "rtf", "md"].contains(ext) {
            return UIImage(systemName: "doc.plaintext")
        } else if ["zip", "rar", "7z", "tar", "gz"].contains(ext) {
            return UIImage(systemName: "archivebox")
        } else if ["mp4", "mov", "avi", "mkv"].contains(ext) {
            return UIImage(systemName: "video")
        } else if ["mp3", "wav", "aac", "flac"].contains(ext) {
            return UIImage(systemName: "music.note")
        } else {
            return UIImage(systemName: "doc")
        }
    }
    
    private func descriptionForFile(_ file: ProjectFile) -> String {
        let ext = file.url.pathExtension.lowercased()
        
        if ["doc", "docx", "pages"].contains(ext) {
            return "This document format is not supported in the viewfinder. Please open it in a compatible app."
        } else if ["xls", "xlsx", "numbers"].contains(ext) {
            return "This spreadsheet format is not supported in the viewfinder. Please open it in a compatible app."
        } else if ["ppt", "pptx", "keynote"].contains(ext) {
            return "This presentation format is not supported in the viewfinder. Please open it in a compatible app."
        } else if ["zip", "rar", "7z", "tar", "gz"].contains(ext) {
            return "This archive format is not supported in the viewfinder. Please extract it first."
        } else if ["mp4", "mov", "avi", "mkv"].contains(ext) {
            return "Video files are not supported in the viewfinder. Please use the Photos app to view videos."
        } else if ["mp3", "wav", "aac", "flac"].contains(ext) {
            return "Audio files are not supported in the viewfinder. Please use the Music app to play audio."
        } else {
            return "This file type is not supported in the viewfinder. Please open it in a compatible app."
        }
    }
    
    private func formatFileSize(_ size: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: size)
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - ProjectFileType Extension
private extension ProjectFileType {
    var rawValue: String {
        switch self {
        case .image:
            return "Image"
        case .document:
            return "Document"
        case .model3D:
            return "3D Model"
        case .unknown:
            return "Unknown"
        }
    }
} 