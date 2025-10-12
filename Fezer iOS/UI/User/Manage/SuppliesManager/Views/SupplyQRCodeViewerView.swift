import SwiftUI
import CoreImage.CIFilterBuiltins

// MARK: - QR Code Viewer View
struct SupplyQRCodeViewerView: View {
    let tool: Supply
    @Environment(\.dismiss) private var dismiss
    @State private var showingPrintOptions = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Header
                headerSection
                
                // QR Code Display
                qrCodeSection
                
                // Supply Information
                toolInfoSection
                
                Spacer()
                
                // Action Buttons
                actionButtonsSection
            }
            .padding(20)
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
            SupplyQRCodePrintOptionsView(tool: tool)
        }
    }
    
    // MARK: - View Components
    
    private var headerSection: some View {
        VStack(spacing: 8) {
            Image(systemName: "qrcode")
                .font(.system(size: 40))
                .foregroundColor(.blue)
            
            Text("Supply QR Code")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.primary)
            
            Text("Scan this code to quickly access supply information")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }
    
    private var qrCodeSection: some View {
        VStack(spacing: 16) {
            // Large QR Code
            QRCodeImageView(qrCode: tool.qrCode ?? "SUPPLY-\(tool.id.uuidString.prefix(8))")
                .frame(width: 250, height: 250)
                .background(Color.white)
                .cornerRadius(20)
                .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
            
            // QR Code Text
            Text(tool.qrCode ?? "SUPPLY-\(tool.id.uuidString.prefix(8))")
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
                Text("Supply Information")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            VStack(spacing: 8) {
                SupplyInfoRowCompact(title: "Name", value: tool.name)
                
                if let category = tool.category {
                    SupplyInfoRowCompact(title: "Category", value: category)
                }
                
                if let serialNumber = tool.serialNumber {
                    SupplyInfoRowCompact(title: "Serial Number", value: serialNumber)
                }
                
                SupplyInfoRowCompact(title: "Status", value: tool.status.displayName)
                
                if let projectName = tool.projectName {
                    SupplyInfoRowCompact(title: "Project", value: projectName)
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }
    
    private var actionButtonsSection: some View {
        VStack(spacing: 12) {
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
        guard let qrImage = generateHighResQRCode(from: tool.qrCode ?? "SUPPLY-\(tool.id.uuidString.prefix(8))") else {
            return
        }
        
        let activityVC = UIActivityViewController(activityItems: [qrImage], applicationActivities: nil)
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController?.present(activityVC, animated: true)
        }
    }
    
    private func generateHighResQRCode(from string: String) -> UIImage? {
        let data = string.data(using: String.Encoding.ascii)
        
        if let filter = CIFilter(name: "CIQRCodeGenerator") {
            filter.setValue(data, forKey: "inputMessage")
            let transform = CGAffineTransform(scaleX: 10, y: 10) // High resolution for printing
            
            if let output = filter.outputImage?.transformed(by: transform) {
                let context = CIContext()
                if let cgImage = context.createCGImage(output, from: output.extent) {
                    return UIImage(cgImage: cgImage)
                }
            }
        }
        
        return nil
    }
}

// MARK: - QR Code Print Options View
struct SupplyQRCodePrintOptionsView: View {
    let tool: Supply
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPrintSize: PrintSize = .standard
    @State private var includeSupplyInfo = true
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
                    
                    // Include Supply Info Toggle
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Options")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Toggle("Include tool information", isOn: $includeSupplyInfo)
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
        // TODO: Implement actual printing functionality
        print("🖨️ Printing \(printQuantity) QR code(s) for tool: \(tool.name)")
        print("📏 Size: \(selectedPrintSize.rawValue)")
        print("📋 Include tool info: \(includeSupplyInfo)")
        
        // For now, just dismiss the sheet
        dismiss()
    }
}

// MARK: - Supporting Views

struct SupplyInfoRowCompact: View {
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