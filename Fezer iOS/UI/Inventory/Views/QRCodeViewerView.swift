import SwiftUI

// MARK: - QR Code Viewer View
struct QRCodeViewerView: View {
    let tool: Tool
    @Environment(\.dismiss) private var dismiss
    @State private var showingPrintOptions = false
    @State private var showingDesigner = false
    @State private var showingPrintComposer = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    headerSection
                    
                    // QR Code Display
                    qrCodeSection
                    
                    // Tool Information
                    toolInfoSection
                    
                    // Action Buttons
                    actionButtonsSection
                }
                .padding(20)
                .padding(.bottom, 20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("QR Code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .sheet(isPresented: $showingPrintOptions) {
            QRCodePrintOptionsView(tool: tool)
        }
        .sheet(isPresented: $showingDesigner) {
            QRCodeDesignerView(
                code: tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))",
                itemName: tool.name,
                itemCode: tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))"
            )
        }
        .sheet(isPresented: $showingPrintComposer) {
            QRPrintComposerView(
                code: tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))",
                itemName: tool.name,
                itemCode: tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))"
            )
        }
    }
    
    // MARK: - View Components
    
    private var headerSection: some View {
        VStack(spacing: 8) {
            Image(systemName: "qrcode")
                .font(.system(size: 40))
                .foregroundColor(.blue)
            
            Text("Tool QR Code")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.primary)
            
            Text("Scan this code to quickly access tool information")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }
    
    private var qrCodeSection: some View {
        VStack(spacing: 16) {
            // Large QR Code
            QRCodeImageView(qrCode: tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))", includeLogo: true)
                .frame(width: 250, height: 250)
                .background(Color.white)
                .cornerRadius(20)
                .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
            
            // QR Code Text
            Text(tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))")
                .font(.headline)
                .fontWeight(.medium)
                .foregroundColor(.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(8)
        }
    }
    
    private var toolInfoSection: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Tool Information")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            VStack(spacing: 8) {
                InfoRowCompact(title: "Name", value: tool.name)
                
                if let category = tool.category {
                    InfoRowCompact(title: "Category", value: category)
                }
                
                if let serialNumber = tool.serialNumber {
                    InfoRowCompact(title: "Serial Number", value: serialNumber)
                }
                
                InfoRowCompact(title: "Status", value: tool.itemStatus.displayName)
                
                if let projectName = tool.projectName {
                    InfoRowCompact(title: "Project", value: projectName)
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }
    
    private var actionButtonsSection: some View {
        VStack(spacing: 12) {
            // Customize Design Button
            Button {
                showingDesigner = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "paintbrush.fill")
                        .font(.title3)

                    Text("Customize Design")
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(Color.blue)
                .cornerRadius(16)
            }
            .buttonStyle(PlainButtonStyle())

            // Print QR Code Button
            Button {
                showingPrintOptions = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "printer.fill")
                        .font(.title3)
                    
                    Text("Print QR Code")
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(Color.blue)
                .cornerRadius(16)
            }
            .buttonStyle(PlainButtonStyle())
            
            // Print Custom Layout Button
            Button {
                showingPrintComposer = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "rectangle.grid.1x2.fill")
                        .font(.title3)

                    Text("Print Custom Layout")
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                .foregroundColor(.blue)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(16)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.blue, lineWidth: 1)
                )
            }
            .buttonStyle(PlainButtonStyle())

            // Share QR Code Button
            Button {
                shareQRCode()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.title3)
                    
                    Text("Share QR Code")
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                .foregroundColor(.blue)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(16)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.blue, lineWidth: 1)
                )
            }
            .buttonStyle(PlainButtonStyle())
        }
    }
    
    // MARK: - Actions
    
    private func shareQRCode() {
        guard let qrImage = QRCodeService.generateImage(for: tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))", size: 400, includeLogo: true) else {
            return
        }
        
        let activityVC = UIActivityViewController(activityItems: [qrImage], applicationActivities: nil)
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController?.present(activityVC, animated: true)
        }
    }
    
}

// MARK: - QR Code Print Options View
struct QRCodePrintOptionsView: View {
    let tool: Tool
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPrintSize: PrintSize = .standard
    @State private var includeToolInfo = true
    @State private var printQuantity = 1
    
    enum PrintSize: String, CaseIterable {
        case small = "Small (1x1 inch)"
        case standard = "Standard (2x2 inch)"
        case large = "Large (3x3 inch)"
        
        var size: CGFloat {
            switch self {
            case .small: return 72 // 1 inch at 72 DPI
            case .standard: return 144 // 2 inches at 72 DPI
            case .large: return 216 // 3 inches at 72 DPI
            }
        }
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 8) {
                    Image(systemName: "printer.fill")
                        .font(.system(size: 40))
                        .foregroundColor(.blue)
                    
                    Text("Print QR Code")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("Configure your print settings")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 20)
                
                // Print Options
                VStack(spacing: 20) {
                    // Print Size
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Print Size")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        ForEach(PrintSize.allCases, id: \.self) { size in
                            Button {
                                selectedPrintSize = size
                            } label: {
                                HStack {
                                    Image(systemName: selectedPrintSize == size ? "checkmark.circle.fill" : "circle")
                                        .foregroundColor(selectedPrintSize == size ? .blue : .secondary)
                                    
                                    Text(size.rawValue)
                                        .foregroundColor(.primary)
                                    
                                    Spacer()
                                }
                                .padding(12)
                                .background(Color(.secondarySystemGroupedBackground))
                                .cornerRadius(8)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    
                    // Include Tool Info Toggle
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Options")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Toggle("Include tool information", isOn: $includeToolInfo)
                            .padding(12)
                            .background(Color(.secondarySystemGroupedBackground))
                            .cornerRadius(8)
                    }
                    
                    // Print Quantity
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Quantity")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        HStack {
                            Button {
                                if printQuantity > 1 {
                                    printQuantity -= 1
                                }
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .font(.title2)
                                    .foregroundColor(printQuantity > 1 ? .blue : .secondary)
                            }
                            .disabled(printQuantity <= 1)
                            
                            Text("\(printQuantity)")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .frame(minWidth: 50)
                            
                            Button {
                                if printQuantity < 10 {
                                    printQuantity += 1
                                }
                            } label: {
                                Image(systemName: "plus.circle.fill")
                                    .font(.title2)
                                    .foregroundColor(printQuantity < 10 ? .blue : .secondary)
                            }
                            .disabled(printQuantity >= 10)
                            
                            Spacer()
                        }
                        .padding(12)
                        .background(Color(.secondarySystemGroupedBackground))
                        .cornerRadius(8)
                    }
                }
                
                Spacer()
                
                // Print Button
                Button {
                    printQRCode()
                } label: {
                    HStack {
                        Image(systemName: "printer.fill")
                            .font(.title3)
                        
                        Text("Print \(printQuantity) QR Code\(printQuantity == 1 ? "" : "s")")
                            .font(.headline)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Color.blue)
                    .cornerRadius(16)
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(20)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Print Options")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func printQRCode() {
        guard let label = renderPrintableLabel() else { return }

        let printInfo = UIPrintInfo(dictionary: nil)
        printInfo.jobName = "QR Code – \(tool.name)"
        printInfo.outputType = .photo

        let controller = UIPrintInteractionController.shared
        controller.printInfo = printInfo
        controller.printingItems = Array(repeating: label, count: printQuantity)
        controller.present(animated: true) { _, completed, _ in
            if completed { dismiss() }
        }
    }

    private func renderPrintableLabel() -> UIImage? {
        let qrString = tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))"
        guard let qrImage = QRCodeService.generateImage(for: qrString, size: selectedPrintSize.size, includeLogo: true) else { return nil }

        let qrPx = selectedPrintSize.size
        let pad: CGFloat = 16
        let textBlock: CGFloat = includeToolInfo ? 48 : 0
        let w = qrPx + pad * 2
        let h = qrPx + pad * 2 + textBlock

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h))
        return renderer.image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: w, height: h))
            qrImage.draw(in: CGRect(x: pad, y: pad, width: qrPx, height: qrPx))

            if includeToolInfo {
                let centered = NSMutableParagraphStyle()
                centered.alignment = .center
                centered.lineBreakMode = .byTruncatingTail

                let nameAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 11, weight: .semibold),
                    .paragraphStyle: centered
                ]
                let codeAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 9),
                    .foregroundColor: UIColor.gray,
                    .paragraphStyle: centered
                ]

                let ty = pad + qrPx + 6
                (tool.name as NSString).draw(in: CGRect(x: pad, y: ty, width: qrPx, height: 16), withAttributes: nameAttrs)
                (qrString as NSString).draw(in: CGRect(x: pad, y: ty + 16, width: qrPx, height: 14), withAttributes: codeAttrs)
            }
        }
    }

}

// MARK: - Supporting Views

struct InfoRowCompact: View {
    let title: String
    let value: String
    
    var body: some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Spacer()
            
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)
        }
    }
} 