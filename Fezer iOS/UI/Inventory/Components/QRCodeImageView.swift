import SwiftUI

struct QRCodeImageView: View {
    let qrCode: String
    var includeLogo: Bool = true

    var body: some View {
        if let img = QRCodeService.generateImage(for: qrCode, size: 200, includeLogo: includeLogo) {
            Image(uiImage: img).interpolation(.none).resizable().aspectRatio(contentMode: .fit)
        } else {
            RoundedRectangle(cornerRadius: 8).fill(Color(.systemGray4))
                .overlay(VStack {
                    Image(systemName: "qrcode").font(.system(size: 40)).foregroundColor(.secondary)
                    Text("QR Code").font(.caption).foregroundColor(.secondary)
                })
        }
    }
}
