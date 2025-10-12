import SwiftUI

/// SwiftUI bridge for the UIKit-based `ViewfinderViewController`.
public struct ViewfinderContainer: UIViewControllerRepresentable {
    public let file: ProjectFile

    public init(file: ProjectFile) {
        self.file = file
    }

    public func makeUIViewController(context: Context) -> UIViewController {
        return FileViewerViewController(file: file)
    }

    public func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        if let viewer = uiViewController as? FileViewerViewController {
            viewer.updateFile(file)
        }
    }
} 