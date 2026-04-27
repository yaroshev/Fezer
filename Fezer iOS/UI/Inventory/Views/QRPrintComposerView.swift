import SwiftUI

// MARK: - Print Row Style Source

enum QRPrintStyleSource: Hashable {
    case template(QRDesignTemplate)
    case custom

    var displayName: String {
        switch self {
        case .template(let t): return t.rawValue
        case .custom: return "Current Design"
        }
    }

    var icon: String {
        switch self {
        case .template(let t): return t.icon
        case .custom: return "paintbrush.fill"
        }
    }
}

// MARK: - Print Row

struct QRPrintRow: Identifiable {
    let id = UUID()
    var quantity: Int = 3
    var styleSource: QRPrintStyleSource = .template(.assetTag)
}

// MARK: - ViewModel

@MainActor
final class QRPrintComposerViewModel: ObservableObject {
    let code: String
    let itemName: String?
    let itemCode: String?
    let customStyle: QRDesignStyle?

    @Published var rows: [QRPrintRow]
    @Published var pagePreview: UIImage?

    private var matrix: [[Bool]]?

    var hasCustomStyle: Bool { customStyle != nil }

    var totalLabels: Int { rows.reduce(0) { $0 + $1.quantity } }

    init(code: String, itemName: String? = nil, itemCode: String? = nil,
         initialStyle: QRDesignStyle? = nil) {
        self.code = code
        self.itemName = itemName
        self.itemCode = itemCode
        self.customStyle = initialStyle

        let first: QRPrintStyleSource = initialStyle != nil ? .custom : .template(.assetTag)
        self.rows = [QRPrintRow(quantity: 3, styleSource: first)]

        let url = QRCodeService.url(for: code).absoluteString
        self.matrix = QRCodeDesignEngine.extractModuleMatrix(from: url)
        renderPreview()
    }

    func resolveStyle(for source: QRPrintStyleSource) -> QRDesignStyle {
        switch source {
        case .template(let t): return t.style
        case .custom: return customStyle ?? QRDesignStyle()
        }
    }

    func addRow() {
        guard rows.count < 8 else { return }
        rows.append(QRPrintRow())
        renderPreview()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func removeRow(_ id: UUID) {
        guard rows.count > 1 else { return }
        rows.removeAll { $0.id == id }
        renderPreview()
    }

    func updateQuantity(_ id: UUID, delta: Int) {
        guard let idx = rows.firstIndex(where: { $0.id == id }) else { return }
        let next = rows[idx].quantity + delta
        guard (1...6).contains(next) else { return }
        rows[idx].quantity = next
        renderPreview()
    }

    func updateStyleSource(_ id: UUID, _ source: QRPrintStyleSource) {
        guard let idx = rows.firstIndex(where: { $0.id == id }) else { return }
        rows[idx].styleSource = source
        renderPreview()
    }

    // MARK: - Page Constants

    private let pageW: CGFloat = 612
    private let pageH: CGFloat = 792
    private let pageMargin: CGFloat = 36
    private let hSpace: CGFloat = 12
    private let vSpace: CGFloat = 16

    private var contentW: CGFloat { pageW - pageMargin * 2 }

    // MARK: - Preview Rendering

    func renderPreview() {
        guard let matrix else { return }

        let scale: CGFloat = 0.5
        let pw = pageW * scale, ph = pageH * scale
        let m = pageMargin * scale
        let hs = hSpace * scale, vs = vSpace * scale
        let cw = contentW * scale

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: pw, height: ph))
        pagePreview = renderer.image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: pw, height: ph))

            UIColor(white: 0.82, alpha: 1).setStroke()
            let border = UIBezierPath(rect: CGRect(x: 0.5, y: 0.5, width: pw - 1, height: ph - 1))
            border.lineWidth = 0.5
            border.stroke()

            var y = m

            for row in rows {
                let qty = CGFloat(row.quantity)
                let labelW = (cw - (qty - 1) * hs) / qty
                let qrSz = labelW * 0.7
                let style = resolveStyle(for: row.styleSource)

                guard let label = QRCodeDesignEngine.render(
                    matrix: matrix, style: style, qrSize: qrSz,
                    itemName: itemName, itemCode: itemCode
                ) else { continue }

                let labelH = labelW * (label.size.height / label.size.width)
                guard y + labelH <= ph - m else { break }

                for i in 0..<row.quantity {
                    let x = m + CGFloat(i) * (labelW + hs)
                    label.draw(in: CGRect(x: x, y: y, width: labelW, height: labelH))
                }

                y += labelH + vs
            }
        }
    }

    // MARK: - PDF Generation

    func generatePDF() -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: pageW, height: pageH)

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        return renderer.pdfData { ctx in
            ctx.beginPage()
            var y = pageMargin

            for row in rows {
                let qty = CGFloat(row.quantity)
                let labelW = (contentW - (qty - 1) * hSpace) / qty
                let qrSz = labelW * 0.7
                let style = resolveStyle(for: row.styleSource)

                guard let matrix, let label = QRCodeDesignEngine.render(
                    matrix: matrix, style: style, qrSize: qrSz * 2,
                    itemName: itemName, itemCode: itemCode
                ) else { continue }

                let labelH = labelW * (label.size.height / label.size.width)

                if y + labelH > pageRect.height - pageMargin {
                    ctx.beginPage()
                    y = pageMargin
                }

                for i in 0..<row.quantity {
                    let x = pageMargin + CGFloat(i) * (labelW + hSpace)
                    label.draw(in: CGRect(x: x, y: y, width: labelW, height: labelH))
                }

                y += labelH + vSpace
            }
        }
    }
}

// MARK: - Composer View

struct QRPrintComposerView: View {
    @StateObject private var vm: QRPrintComposerViewModel
    @Environment(\.dismiss) private var dismiss

    init(code: String, itemName: String? = nil, itemCode: String? = nil,
         initialStyle: QRDesignStyle? = nil) {
        _vm = StateObject(wrappedValue: QRPrintComposerViewModel(
            code: code, itemName: itemName, itemCode: itemCode,
            initialStyle: initialStyle))
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 24) {
                        pagePreviewSection
                        rowsSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 24)
                }

                bottomBar
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Print Layout")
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
        VStack(spacing: 8) {
            if let img = vm.pagePreview {
                Image(uiImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: 4)
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white)
                    .aspectRatio(612.0 / 792.0, contentMode: .fit)
                    .shadow(color: .black.opacity(0.1), radius: 4)
            }

            Text("\(vm.totalLabels) label\(vm.totalLabels == 1 ? "" : "s") • \(vm.rows.count) row\(vm.rows.count == 1 ? "" : "s")")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 20)
    }

    // MARK: - Rows

    private var rowsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Rows")
                    .font(.headline)
                    .fontWeight(.semibold)

                Spacer()

                if vm.rows.count < 8 {
                    Button { vm.addRow() } label: {
                        Label("Add Row", systemImage: "plus.circle.fill")
                            .font(.subheadline)
                            .fontWeight(.medium)
                    }
                }
            }

            ForEach(vm.rows) { row in
                rowCard(row)
            }
        }
    }

    private func rowCard(_ row: QRPrintRow) -> some View {
        HStack(spacing: 10) {
            // Style picker
            Picker("", selection: styleSourceBinding(for: row.id)) {
                if vm.hasCustomStyle {
                    Label("Current Design", systemImage: "paintbrush.fill")
                        .tag(QRPrintStyleSource.custom)
                }
                ForEach(QRDesignTemplate.allCases) { t in
                    Label(t.rawValue, systemImage: t.icon)
                        .tag(QRPrintStyleSource.template(t))
                }
            }
            .pickerStyle(.menu)
            .tint(.primary)

            Spacer()

            // Quantity controls
            HStack(spacing: 6) {
                Button { vm.updateQuantity(row.id, delta: -1) } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.title3)
                        .foregroundColor(row.quantity > 1 ? .blue : Color(.systemGray4))
                }
                .disabled(row.quantity <= 1)

                Text("\(row.quantity)")
                    .font(.headline)
                    .monospacedDigit()
                    .frame(width: 20)

                Button { vm.updateQuantity(row.id, delta: 1) } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundColor(row.quantity < 6 ? .blue : Color(.systemGray4))
                }
                .disabled(row.quantity >= 6)
            }

            if vm.rows.count > 1 {
                Button { vm.removeRow(row.id) } label: {
                    Image(systemName: "trash")
                        .font(.subheadline)
                        .foregroundColor(.red.opacity(0.7))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(10)
    }

    private func styleSourceBinding(for id: UUID) -> Binding<QRPrintStyleSource> {
        Binding(
            get: { vm.rows.first(where: { $0.id == id })?.styleSource ?? .template(.assetTag) },
            set: { vm.updateStyleSource(id, $0) }
        )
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
        info.jobName = "QR Codes – \(vm.itemName ?? vm.code)"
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
