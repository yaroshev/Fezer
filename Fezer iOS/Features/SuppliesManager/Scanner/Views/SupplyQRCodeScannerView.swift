import SwiftUI

struct SupplyQRCodeScannerView: View {
    let onQRCodeScanned: (String) -> Void
 
    var body: some View {
        SupplyQRCameraView(onQRCodeScanned: onQRCodeScanned)
    }
} 