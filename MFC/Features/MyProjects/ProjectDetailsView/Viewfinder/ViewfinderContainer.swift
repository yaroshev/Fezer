import SwiftUI

/// SwiftUI bridge for the UIKit-based `ViewfinderViewController`.
public struct ViewfinderContainer: UIViewControllerRepresentable {
    public let file: ProjectFile

    public init(file: ProjectFile) {
        self.file = file
    }

    public func makeUIViewController(context: Context) -> UIViewController {
        return ViewfinderViewController(file: file)
    }

    public func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        guard let vc = uiViewController as? ViewfinderViewController else { return }
        vc.updateFile(file)
    }
} 