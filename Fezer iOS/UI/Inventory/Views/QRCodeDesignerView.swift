import SwiftUI

// MARK: - ViewModel

@MainActor
final class QRCodeDesignerViewModel: ObservableObject {
    let code: String
    let itemName: String?
    let itemCode: String?

    @Published var style: QRDesignStyle
    @Published var selectedTemplate: QRDesignTemplate? = .assetTag
    @Published var renderedPreview: UIImage?

    private var matrix: [[Bool]]?

    init(code: String, itemName: String? = nil, itemCode: String? = nil) {
        self.code = code
        self.itemName = itemName
        self.itemCode = itemCode
        self.style = QRDesignTemplate.assetTag.style

        let url = QRCodeService.url(for: code).absoluteString
        self.matrix = QRCodeDesignEngine.extractModuleMatrix(from: url)
        renderPreview()
    }

    func applyTemplate(_ template: QRDesignTemplate) {
        selectedTemplate = template
        style = template.style
        renderPreview()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func styleChanged() {
        selectedTemplate = nil
        renderPreview()
    }

    func renderPreview() {
        guard let matrix else { return }
        renderedPreview = QRCodeDesignEngine.render(
            matrix: matrix, style: style, qrSize: 300,
            itemName: itemName, itemCode: itemCode)
    }

    func renderHighRes() -> UIImage? {
        guard let matrix else { return nil }
        return QRCodeDesignEngine.render(
            matrix: matrix, style: style, qrSize: 1024,
            itemName: itemName, itemCode: itemCode)
    }

    var hasGoodContrast: Bool {
        QRCodeDesignEngine.hasGoodContrast(
            foreground: style.foregroundColor,
            background: style.backgroundColor)
    }
}

// MARK: - Designer View

struct QRCodeDesignerView: View {
    @StateObject private var vm: QRCodeDesignerViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showingSaveConfirmation = false
    @State private var showingPrintComposer = false

    init(code: String, itemName: String? = nil, itemCode: String? = nil) {
        _vm = StateObject(wrappedValue: QRCodeDesignerViewModel(
            code: code, itemName: itemName, itemCode: itemCode))
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                previewSection
                    .frame(height: 250)

                if !vm.hasGoodContrast {
                    contrastWarning
                }

                Divider()

                ScrollView {
                    VStack(spacing: 28) {
                        templateSection
                        shapeSection
                        colorSection
                        textSection
                        styleSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 24)
                }

                actionBar
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("QR Designer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Reset") { vm.applyTemplate(.assetTag) }
                        .font(.subheadline)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .alert("Saved", isPresented: $showingSaveConfirmation) {
            Button("OK") {}
        } message: {
            Text("QR code saved to your photo library.")
        }
    }

    // MARK: - Preview

    private var previewSection: some View {
        ZStack {
            Color(.secondarySystemGroupedBackground)

            if let img = vm.renderedPreview {
                Image(uiImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .padding(20)
                    .shadow(color: .black.opacity(0.14), radius: 12, x: 0, y: 4)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "qrcode")
                        .font(.system(size: 40))
                        .foregroundColor(.secondary)
                    Text("Unable to generate QR code")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    // MARK: - Templates

    private var templateSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Templates")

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
        return Button { vm.applyTemplate(template) } label: {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(template.style.backgroundColor))
                        .frame(width: 52, height: 52)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color(.systemGray4), lineWidth: 0.5)
                        )

                    Image(systemName: template.icon)
                        .font(.title3)
                        .foregroundColor(Color(template.style.foregroundColor))
                }

                Text(template.rawValue)
                    .font(.caption2)
                    .fontWeight(isSelected ? .bold : .medium)
                    .foregroundColor(isSelected ? .blue : .primary)

                Text(template.subtitle)
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
            }
            .frame(width: 78)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? Color.blue.opacity(0.08) : Color(.secondarySystemGroupedBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: - Shape

    private var shapeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Shape")

            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Module Style")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    HStack(spacing: 8) {
                        ForEach(QRModuleShape.allCases) { shape in
                            shapeButton(icon: shape.icon, label: shape.rawValue,
                                        isSelected: vm.style.moduleShape == shape) {
                                vm.style.moduleShape = shape
                                vm.styleChanged()
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Eye Style")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    HStack(spacing: 8) {
                        ForEach(QREyeStyle.allCases) { style in
                            shapeButton(icon: style.icon, label: style.rawValue,
                                        isSelected: vm.style.eyeOuterStyle == style) {
                                vm.style.eyeOuterStyle = style
                                vm.style.eyeInnerStyle = style
                                vm.styleChanged()
                            }
                        }
                    }
                }
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground))
            .cornerRadius(12)
        }
    }

    private func shapeButton(icon: String, label: String, isSelected: Bool,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.title3)
                Text(label)
                    .font(.caption2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(isSelected ? Color.blue.opacity(0.12) : Color(.tertiarySystemGroupedBackground))
            .foregroundColor(isSelected ? .blue : .primary)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: - Colors

    private var colorSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Colors")

            VStack(spacing: 16) {
                colorRow("Foreground", presets: QRPresetColor.foregrounds,
                         current: vm.style.foregroundColor) { color in
                    vm.style.foregroundColor = color
                    vm.styleChanged()
                }

                colorRow("Background", presets: QRPresetColor.backgrounds,
                         current: vm.style.backgroundColor) { color in
                    vm.style.backgroundColor = color
                    vm.styleChanged()
                }
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground))
            .cornerRadius(12)
        }
    }

    private func colorRow(_ label: String, presets: [QRPresetColor],
                          current: UIColor, onSelect: @escaping (UIColor) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)

            HStack(spacing: 8) {
                ForEach(presets) { preset in
                    let selected = colorsMatch(preset.color, current)
                    Circle()
                        .fill(preset.swiftUI)
                        .frame(width: 32, height: 32)
                        .overlay(Circle().stroke(Color(.systemGray3), lineWidth: 1))
                        .overlay(
                            Circle().stroke(Color.blue, lineWidth: 2.5)
                                .padding(-2)
                                .opacity(selected ? 1 : 0)
                        )
                        .overlay(
                            Image(systemName: "checkmark")
                                .font(.caption2.bold())
                                .foregroundColor(isLightColor(preset.color) ? .black : .white)
                                .opacity(selected ? 1 : 0)
                        )
                        .onTapGesture { onSelect(preset.color) }
                }

                Spacer()

                ColorPicker("", selection: Binding(
                    get: { Color(current) },
                    set: { onSelect(UIColor($0)) }
                ))
                .labelsHidden()
            }
        }
    }

    // MARK: - Text & Labels

    private var textSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Labels")

            VStack(spacing: 0) {
                toggleRow("Show Label", isOn: Binding(
                    get: { vm.style.showLabel },
                    set: { vm.style.showLabel = $0; vm.styleChanged() }
                ))

                if vm.style.showLabel {
                    Divider().padding(.leading, 16)

                    HStack {
                        Text("Text")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                        TextField("Label text", text: Binding(
                            get: { vm.style.labelText },
                            set: { vm.style.labelText = $0; vm.styleChanged() }
                        ))
                        .font(.subheadline)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 180)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                    Divider().padding(.leading, 16)

                    HStack {
                        Text("Position")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                        Picker("", selection: Binding(
                            get: { vm.style.labelPosition },
                            set: { vm.style.labelPosition = $0; vm.styleChanged() }
                        )) {
                            ForEach(QRLabelPosition.allCases) { pos in
                                Text(pos.rawValue).tag(pos)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 140)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }

                Divider().padding(.leading, 16)

                toggleRow("Show Item Name", isOn: Binding(
                    get: { vm.style.showItemName },
                    set: { vm.style.showItemName = $0; vm.styleChanged() }
                ))

                Divider().padding(.leading, 16)

                toggleRow("Show Item Code", isOn: Binding(
                    get: { vm.style.showItemCode },
                    set: { vm.style.showItemCode = $0; vm.styleChanged() }
                ))
            }
            .background(Color(.secondarySystemGroupedBackground))
            .cornerRadius(12)
        }
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(title, isOn: isOn)
            .font(.subheadline)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
    }

    // MARK: - Style (Logo, Border, Corner Radius)

    private var styleSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Style")

            VStack(spacing: 0) {
                toggleRow("Fezer Logo", isOn: Binding(
                    get: { vm.style.showLogo },
                    set: { vm.style.showLogo = $0; vm.styleChanged() }
                ))

                Divider().padding(.leading, 16)

                toggleRow("Border", isOn: Binding(
                    get: { vm.style.showBorder },
                    set: { vm.style.showBorder = $0; vm.styleChanged() }
                ))

                if vm.style.showBorder {
                    Divider().padding(.leading, 16)

                    HStack {
                        Text("Thickness")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Slider(value: Binding(
                            get: { vm.style.borderWidth },
                            set: { vm.style.borderWidth = $0; vm.styleChanged() }
                        ), in: 1...8, step: 0.5)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }

                Divider().padding(.leading, 16)

                HStack {
                    Text("Corner Radius")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Slider(value: Binding(
                        get: { vm.style.outerCornerRadius },
                        set: { vm.style.outerCornerRadius = $0; vm.styleChanged() }
                    ), in: 0...30, step: 1)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.secondarySystemGroupedBackground))
            .cornerRadius(12)
        }
    }

    // MARK: - Action Bar

    private var actionBar: some View {
        HStack(spacing: 8) {
            actionButton("Share", icon: "square.and.arrow.up") { shareQR() }
            actionButton("Print", icon: "printer.fill") { printQR() }
            actionButton("Save", icon: "square.and.arrow.down") { saveToPhotos() }
            actionButton("Layout", icon: "rectangle.grid.1x2") { showingPrintComposer = true }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(
            Color(.systemBackground)
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: -4)
        )
        .sheet(isPresented: $showingPrintComposer) {
            QRPrintComposerView(
                code: vm.code, itemName: vm.itemName, itemCode: vm.itemCode,
                initialStyle: vm.style)
        }
    }

    private func actionButton(_ title: String, icon: String,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.subheadline)
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .foregroundColor(.blue)
            .background(Color.blue.opacity(0.1))
            .cornerRadius(10)
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: - Contrast Warning

    private var contrastWarning: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.orange)
            Text("Low contrast — QR may not scan reliably")
                .font(.caption)
                .foregroundColor(.primary)
            Spacer()
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground))
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .fontWeight(.semibold)
    }

    private func colorsMatch(_ a: UIColor, _ b: UIColor) -> Bool {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return abs(r1 - r2) < 0.02 && abs(g1 - g2) < 0.02 && abs(b1 - b2) < 0.02
    }

    private func isLightColor(_ color: UIColor) -> Bool {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (0.299 * r + 0.587 * g + 0.114 * b) > 0.6
    }

    // MARK: - Actions

    private func shareQR() {
        guard let image = vm.renderHighRes() else { return }
        let vc = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        presentVC(vc)
    }

    private func printQR() {
        guard let image = vm.renderHighRes() else { return }
        let info = UIPrintInfo(dictionary: nil)
        info.jobName = "QR Code – \(vm.itemName ?? vm.code)"
        info.outputType = .photo
        let controller = UIPrintInteractionController.shared
        controller.printInfo = info
        controller.printingItem = image
        controller.present(animated: true)
    }

    private func saveToPhotos() {
        guard let image = vm.renderHighRes() else { return }
        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
        showingSaveConfirmation = true
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private func presentVC(_ vc: UIViewController) {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first else { return }
        window.rootViewController?.present(vc, animated: true)
    }
}
