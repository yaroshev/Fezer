import SwiftUI

/// Coordinates scanner presentation from QR/deep links. Presents `ScannerSlideOverlay` (slide-in from trailing).
@MainActor
final class ScanDeepLinkCoordinator: ObservableObject {
    @Published var scannerDestination: ScannerDeepLinkDestination?

    func presentScanner(withCode code: String) {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) {
            scannerDestination = ScannerDeepLinkDestination(code: code)
        }
    }

    func clear() {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) {
            scannerDestination = nil
        }
    }
}

struct ScannerDeepLinkDestination: Identifiable, Hashable {
    let id = UUID()
    let code: String
}
