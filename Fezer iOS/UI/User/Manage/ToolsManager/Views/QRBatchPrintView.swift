import SwiftUI

// MARK: - Batch Print Item

struct QRBatchItem: Identifiable {
    let id: UUID
    let code: String
    let name: String
    let subtitle: String?
}

extension Tool {
    var batchItem: QRBatchItem {
        QRBatchItem(
            id: id,
            code: qrCode ?? "TOOL-\(id.uuidString.prefix(8))",
            name: name,
            subtitle: category)
    }
}

extension Supply {
    var batchItem: QRBatchItem {
        QRBatchItem(
            id: id,
            code: qrCode ?? "SPLY-\(id.uuidString.prefix(8))",
            name: name,
            subtitle: quantityDisplay)
    }
}

// MARK: - ViewModel

@MainActor
final class QRBatchPrintViewModel: ObservableObject {
    let items: [QRBatchItem]

    @Published var selectedTemplate: QRDesignTemplate = .assetTag
    @Published var columns: Int
    @Published var pageImages: [UIImage] = []

    private var matrices: [UUID: [[Bool]]] = [:]

    private let pageW: CGFloat = 612
    private let pageH: CGFloat = 792
    private let margin: CGFloat = 36
    private let hSpace: CGFloat = 12
    private let vSpace: CGFloat = 16

    private var contentW: CGFloat { pageW - margin * 2 }
    private var contentH: CGFloat { pageH - margin * 2 }

    var pageCount: Int { pageImages.count }

    init(items: [QRBatchItem]) {
        self.items = items
        self.columns = min(max(items.count, 1), 3)

        for item in items {
            let url = QRCodeService.url(for: item.code).absoluteString
            matrices[item.id] = QRCodeDesignEngine.extractModuleMatrix(from: url)
        }
        renderPages()
    }

    func setTemplate(_ template: QRDesignTemplate) {
        selectedTemplate = template
        renderPages()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func setColumns(_ n: Int) {
        columns = max(1, min(n, 4))
        renderPages()
    }

    // MARK: - Preview Rendering

    func renderPages() {
        let scale: CGFloat = 0.5
        let style = selectedTemplate.style
        let cols = columns

        let pw = pageW * scale, ph = pageH * scale
        let m = margin * scale
        let hs = hSpace * scale, vs = vSpace * scale
        let cw = contentW * scale

        let labelW = (cw - CGFloat(cols - 1) * hs) / CGFloat(cols)
        let qrSz = labelW * 0.65

        var labels: [UIImage] = []
        for item in items {
            guard let matrix = matrices[item.id],
                  let img = QRCodeDesignEngine.render(
                    matrix: matrix, style: style, qrSize: qrSz,
                    itemName: item.name, itemCode: item.code)
            else { continue }
            labels.append(img)
        }

        guard !labels.isEmpty else { pageImages = []; return }

        let sampleAR = labels[0].size.height / labels[0].size.width
        let labelH = labelW * sampleAR
        let rowsPerPage = max(1, Int((ph - 2 * m + vs) / (labelH + vs)))
        let perPage = rowsPerPage * cols
        let total = max(1, (labels.count + perPage - 1) / perPage)

        var pages: [UIImage] = []
        for p in 0..<total {
            let start = p * perPage
            let end = min(start + perPage, labels.count)
            let slice = labels[start..<end]

            let renderer = UIGraphicsImageRenderer(size: CGSize(width: pw, height: ph))
            let img = renderer.image { _ in
                UIColor.white.setFill()
                UIRectFill(CGRect(x: 0, y: 0, width: pw, height: ph))

                UIColor(white: 0.82, alpha: 1).setStroke()
                let border = UIBezierPath(rect: CGRect(x: 0.5, y: 0.5, width: pw - 1, height: ph - 1))
                border.lineWidth = 0.5
                border.stroke()

                for (i, label) in slice.enumerated() {
                    let col = i % cols
                    let row = i / cols
                    let x = m + CGFloat(col) * (labelW + hs)
                    let y = m + CGFloat(row) * (labelH + vs)
                    label.draw(in: CGRect(x: x, y: y, width: labelW, height: labelH))
                }
            }
            pages.append(img)
        }
        pageImages = pages
    }

    // MARK: - PDF

    func generatePDF() -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: pageW, height: pageH)
        let style = selectedTemplate.style
        let cols = columns

        let labelW = (contentW - CGFloat(cols - 1) * hSpace) / CGFloat(cols)
        let qrSz = labelW * 0.7

        var labels: [UIImage] = []
        for item in items {
            guard let matrix = matrices[item.id],
                  let img = QRCodeDesignEngine.render(
                    matrix: matrix, style: style, qrSize: qrSz * 2,
                    itemName: item.name, itemCode: item.code)
            else { continue }
            labels.append(img)
        }

        guard !labels.isEmpty else { return Data() }

        let sampleAR = labels[0].size.height / labels[0].size.width
        let labelH = labelW * sampleAR
        let rowsPerPage = max(1, Int((contentH + vSpace) / (labelH + vSpace)))
        let perPage = rowsPerPage * cols

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        return renderer.pdfData { ctx in
            var i = 0
            while i < labels.count {
                ctx.beginPage()
                let end = min(i + perPage, labels.count)
                for j in i..<end {
                    let idx = j - i
                    let col = idx % cols
                    let row = idx / cols
                    let x = margin + CGFloat(col) * (labelW + hSpace)
                    let y = margin + CGFloat(row) * (labelH + vSpace)
                    labels[j].draw(in: CGRect(x: x, y: y, width: labelW, height: labelH))
                }
                i = end
            }
        }
    }
}

// MARK: - Batch Print View

struct QRBatchPrintView: View {
    @StateObject private var vm: QRBatchPrintViewModel
    @Environment(\.dismiss) private var dismiss

    init(items: [QRBatchItem]) {
        _vm = StateObject(wrappedValue: QRBatchPrintViewModel(items: items))
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 24) {
                        pagePreviewSection
                        templateSection
                        columnsSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 24)
                }
                bottomBar
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Print \(vm.items.count) QR Code\(vm.items.count == 1 ? "" : "s")")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    // MARK: - Page Preview

    private var pagePreviewSection: some View {
        VStack(spacing: 12) {
            ForEach(vm.pageImages.indices, id: \.self) { idx in
                VStack(spacing: 4) {
                    Image(uiImage: vm.pageImages[idx])
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: 4)

                    if vm.pageCount > 1 {
                        Text("Page \(idx + 1) of \(vm.pageCount)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }

            Text("\(vm.items.count) label\(vm.items.count == 1 ? "" : "s") • \(vm.columns) per row • \(vm.pageCount) page\(vm.pageCount == 1 ? "" : "s")")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 20)
    }

    // MARK: - Template

    private var templateSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Style")
                .font(.headline)
                .fontWeight(.semibold)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(QRDesignTemplate.allCases) { template in
                        templateCard(template)
                    }
                }
            }
        }
    }

    private func templateCard(_ template: QRDesignTemplate) -> some View {
        let isSelected = vm.selectedTemplate == template
        return Button { vm.setTemplate(template) } label: {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(template.style.backgroundColor))
                        .frame(width: 48, height: 48)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color(.systemGray4), lineWidth: 0.5)
                        )
                    Image(systemName: template.icon)
                        .font(.body)
                        .foregroundColor(Color(template.style.foregroundColor))
                }
                Text(template.rawValue)
                    .font(.caption2)
                    .fontWeight(isSelected ? .bold : .medium)
                    .foregroundColor(isSelected ? .blue : .primary)
            }
            .frame(width: 72)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? Color.blue.opacity(0.08) : Color(.secondarySystemGroupedBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: - Columns

    private var columnsSection: some View {
        HStack {
            Text("Columns per row")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Spacer()

            HStack(spacing: 8) {
                Button { vm.setColumns(vm.columns - 1) } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.title3)
                        .foregroundColor(vm.columns > 1 ? .blue : Color(.systemGray4))
                }
                .disabled(vm.columns <= 1)

                Text("\(vm.columns)")
                    .font(.headline)
                    .monospacedDigit()
                    .frame(width: 20)

                Button { vm.setColumns(vm.columns + 1) } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundColor(vm.columns < 4 ? .blue : Color(.systemGray4))
                }
                .disabled(vm.columns >= 4)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Button { sharePDF() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "square.and.arrow.up")
                    Text("Share")
                        .fontWeight(.medium)
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundColor(.blue)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(12)
            }
            .buttonStyle(PlainButtonStyle())

            Button { printPDF() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "printer.fill")
                    Text("Print")
                        .fontWeight(.semibold)
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundColor(.white)
                .background(Color.blue)
                .cornerRadius(12)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(
            Color(.systemBackground)
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: -4)
        )
    }

    // MARK: - Actions

    private func printPDF() {
        let data = vm.generatePDF()
        let info = UIPrintInfo(dictionary: nil)
        info.jobName = "QR Codes (\(vm.items.count) items)"
        info.outputType = .general

        let controller = UIPrintInteractionController.shared
        controller.printInfo = info
        controller.printingItem = data
        controller.present(animated: true) { _, completed, _ in
            if completed { dismiss() }
        }
    }

    private func sharePDF() {
        let data = vm.generatePDF()
        let vc = UIActivityViewController(activityItems: [data], applicationActivities: nil)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first else { return }
        window.rootViewController?.present(vc, animated: true)
    }
}
