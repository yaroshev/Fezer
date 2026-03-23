import SwiftUI

/// Coordinates scanner presentation from QR/deep links. Pushes scanner into the home nav stack
/// instead of presenting as a sheet, so it behaves like tapping Scanner on the home grid.
@MainActor
final class ScanDeepLinkCoordinator: ObservableObject {
    @Published var scannerDestination: ScannerDeepLinkDestination?

    func presentScanner(withCode code: String) {
        scannerDestination = ScannerDeepLinkDestination(code: code)
    }

    func clear() {
        scannerDestination = nil
    }
}

struct ScannerDeepLinkDestination: Identifiable, Hashable {
    let id = UUID()
    let code: String
}
