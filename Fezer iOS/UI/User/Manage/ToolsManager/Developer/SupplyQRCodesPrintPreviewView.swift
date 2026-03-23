import SwiftUI
import CoreImage.CIFilterBuiltins

// MARK: - Supply QR Codes Print Preview View
struct SupplyQRCodesPrintPreviewView: View {
    let supplies: [Supply]
    @Environment(\.dismiss) private var dismiss
    @State private var codesPerPage = 6
    @State private var showingPrintOptions = false

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            ScrollView {
                LazyVStack(spacing: 20) {
                    ForEach(pageGroups.indices, id: \.self) { pageIndex in
                        SupplyPrintPageView(
                            supplies: pageGroups[pageIndex],
                            pageNumber: pageIndex + 1,
                            totalPages: pageGroups.count
                        )
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
            bottomActionBar
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Print Preview")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Options") { showingPrintOptions = true }
            }
        }
        .sheet(isPresented: $showingPrintOptions) {
            PrintOptionsView(codesPerPage: $codesPerPage)
        }
    }

    private var headerSection: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(supplies.count) QR Codes")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    Text("\(pageGroups.count) page\(pageGroups.count == 1 ? "" : "s") • \(codesPerPage) codes per page")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Image(systemName: "printer.fill")
                    .font(.title2)
                    .foregroundColor(.orange)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 1)
    }

    private var bottomActionBar: some View {
        VStack(spacing: 12) {
            Button {
                printQRCodes()
            } label: {
                HStack {
                    Image(systemName: "printer.fill")
                        .font(.title3)
                    Text("Print QR Codes")
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(Color.orange)
                .cornerRadius(16)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: -2)
    }

    private var pageGroups: [[Supply]] {
        supplies.chunked(into: codesPerPage)
    }

    private func printQRCodes() {
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 36
        let cols = 2
        let rows = max(codesPerPage / cols, 1)
        let cellW = (pageRect.width - margin * 2) / CGFloat(cols)
        let cellH = (pageRect.height - margin * 2) / CGFloat(rows)

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        let pdfData = renderer.pdfData { ctx in
            for page in pageGroups {
                ctx.beginPage()
                for (i, supply) in page.enumerated() {
                    let col = i % cols
                    let row = i / cols
                    let origin = CGPoint(x: margin + CGFloat(col) * cellW,
                                         y: margin + CGFloat(row) * cellH)
                    drawLabel(supply: supply, at: origin, size: CGSize(width: cellW, height: cellH))
                }
            }
        }

        let printInfo = UIPrintInfo(dictionary: nil)
        printInfo.jobName = "QR Codes (\(supplies.count) supplies)"
        printInfo.outputType = .general

        let controller = UIPrintInteractionController.shared
        controller.printInfo = printInfo
        controller.printingItem = pdfData
        controller.present(animated: true) { _, completed, _ in
            if completed { dismiss() }
        }
    }

    private func drawLabel(supply: Supply, at origin: CGPoint, size: CGSize) {
        let inset = CGRect(origin: origin, size: size).insetBy(dx: 8, dy: 8)
        let qrString = supply.qrCode ?? "SPLY-\(supply.id.uuidString.prefix(8))"
        let qrSide = min(inset.width - 16, inset.height - 52)

        if let img = generatePrintQR(from: qrString) {
            img.draw(in: CGRect(x: inset.midX - qrSide / 2,
                                y: inset.minY + 4,
                                width: qrSide, height: qrSide))
        }

        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        centered.lineBreakMode = .byTruncatingTail

        let nameAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10, weight: .semibold),
            .paragraphStyle: centered
        ]
        let codeAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8),
            .foregroundColor: UIColor.gray,
            .paragraphStyle: centered
        ]

        let ty = inset.minY + qrSide + 10
        (supply.name as NSString).draw(in: CGRect(x: inset.minX, y: ty, width: inset.width, height: 14),
                                       withAttributes: nameAttrs)
        (supply.quantityDisplay as NSString).draw(in: CGRect(x: inset.minX, y: ty + 14, width: inset.width, height: 12),
                                                  withAttributes: codeAttrs)
    }

    private func generatePrintQR(from string: String) -> UIImage? {
        guard let data = string.data(using: .ascii),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

// MARK: - Supply Print Page View
struct SupplyPrintPageView: View {
    let supplies: [Supply]
    let pageNumber: Int
    let totalPages: Int

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Page \(pageNumber) of \(totalPages)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Text("\(supplies.count) codes")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(supplies) { supply in
                    SupplyQRCodePrintCard(supply: supply)
                }
            }
        }
        .padding(20)
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
    }
}

// MARK: - Supply QR Code Print Card
struct SupplyQRCodePrintCard: View {
    let supply: Supply

    var body: some View {
        VStack(spacing: 12) {
            let qrString = supply.qrCode ?? "SPLY-\(supply.id.uuidString.prefix(8))"
            if let qrImage = generateQRCode(from: qrString) {
                Image(uiImage: qrImage)
                    .interpolation(.none)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 120, height: 120)
                    .background(Color.white)
                    .cornerRadius(8)
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemGray5))
                    .frame(width: 120, height: 120)
                    .overlay(Image(systemName: "qrcode").font(.title).foregroundColor(.secondary))
            }
            VStack(spacing: 4) {
                Text(supply.name)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                Text(supply.quantityDisplay)
                    .font(.caption)
                    .foregroundColor(.orange)
                    .lineLimit(1)
                if let cat = supply.category {
                    Text(cat)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(12)
        .background(Color(.systemGray6))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(.systemGray4), lineWidth: 0.5))
    }

    private func generateQRCode(from string: String) -> UIImage? {
        guard let data = string.data(using: .ascii),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        let transform = CGAffineTransform(scaleX: 10, y: 10)
        guard let output = filter.outputImage?.transformed(by: transform),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
