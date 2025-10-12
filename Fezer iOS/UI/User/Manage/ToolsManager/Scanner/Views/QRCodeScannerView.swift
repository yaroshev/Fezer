import SwiftUI

struct QRCodeScannerView: View {
    let onQRCodeScanned: (String) -> Void
 
    var body: some View {
        QRCameraView(onQRCodeScanned: onQRCodeScanned)
    }
} 