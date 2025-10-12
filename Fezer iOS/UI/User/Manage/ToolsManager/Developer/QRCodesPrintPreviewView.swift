import SwiftUI
import CoreImage.CIFilterBuiltins

// MARK: - QR Codes Print Preview View
struct QRCodesPrintPreviewView: View {
    let tools: [Tool]
    @Environment(\.dismiss) private var dismiss
    @State private var codesPerPage = 6
    @State private var showingPrintOptions = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerSection
            
            // Print Preview
            ScrollView {
                LazyVStack(spacing: 20) {
                    ForEach(pageGroups.indices, id: \.self) { pageIndex in
                        PrintPageView(
                            tools: pageGroups[pageIndex],
                            pageNumber: pageIndex + 1,
                            totalPages: pageGroups.count
                        )
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
            
            // Bottom Actions
            bottomActionBar
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Print Preview")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Cancel") {
                    dismiss()
                }
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Options") {
                    showingPrintOptions = true
                }
            }
        }
        .sheet(isPresented: $showingPrintOptions) {
            PrintOptionsView(codesPerPage: $codesPerPage)
        }
    }
    
    // MARK: - View Components
    
    private var headerSection: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(tools.count) QR Codes")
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
                    .foregroundColor(.blue)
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
                .background(Color.blue)
                .cornerRadius(16)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: -2)
    }
    
    // MARK: - Computed Properties
    
    private var pageGroups: [[Tool]] {
        tools.chunked(into: codesPerPage)
    }
    
    // MARK: - Methods
    
    private func printQRCodes() {
        // TODO: Implement actual printing functionality
        print("Printing \(tools.count) QR codes across \(pageGroups.count) pages")
        dismiss()
    }
}

// MARK: - Print Page View
struct PrintPageView: View {
    let tools: [Tool]
    let pageNumber: Int
    let totalPages: Int
    
    private let columns = [
        GridItem(.flexible()),
        GridItem(.flexible())
    ]
    
    var body: some View {
        VStack(spacing: 16) {
            // Page Header
            HStack {
                Text("Page \(pageNumber) of \(totalPages)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Text("\(tools.count) codes")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            // QR Codes Grid
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(tools) { tool in
                    QRCodePrintCard(tool: tool)
                }
            }
        }
        .padding(20)
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
    }
}

// MARK: - QR Code Print Card
struct QRCodePrintCard: View {
    let tool: Tool
    
    var body: some View {
        VStack(spacing: 12) {
            // QR Code
            if let qrImage = generateQRCode(from: tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))") {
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
                    .overlay(
                        Image(systemName: "qrcode")
                            .font(.title)
                            .foregroundColor(.secondary)
                    )
            }
            
            // Tool Info
            VStack(spacing: 4) {
                Text(tool.name)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                
                Text(tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                
                if let category = tool.category {
                    Text(category)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(12)
        .background(Color(.systemGray6))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(.systemGray4), lineWidth: 0.5)
        )
    }
    
    private func generateQRCode(from string: String) -> UIImage? {
        let data = string.data(using: String.Encoding.ascii)
        
        if let filter = CIFilter(name: "CIQRCodeGenerator") {
            filter.setValue(data, forKey: "inputMessage")
            let transform = CGAffineTransform(scaleX: 10, y: 10) // Higher scale for printing
            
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

// MARK: - Print Options View
struct PrintOptionsView: View {
    @Binding var codesPerPage: Int
    @Environment(\.dismiss) private var dismiss
    
    private let pageOptions = [2, 4, 6, 8, 9, 12]
    
    var body: some View {
        List {
            Section("Codes Per Page") {
                ForEach(pageOptions, id: \.self) { option in
                    Button {
                        codesPerPage = option
                        dismiss()
                    } label: {
                        HStack {
                            Text("\(option) codes")
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            if codesPerPage == option {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            
            Section {
                Text("Choose how many QR codes to print per page. Fewer codes per page will make them larger and easier to scan.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle("Print Options")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Done") {
                    dismiss()
                }
            }
        }
    }
}

// MARK: - Array Extension
extension Array {
    func chunked(into size: Int) -> [[Element]] {
        return stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
} 