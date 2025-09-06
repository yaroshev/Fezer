import SwiftUI
import AVFoundation

struct ToolReturnScannerView: View {
    @StateObject private var userToolsService = UserToolsService.shared
    @StateObject private var scannerLogic = ToolReturnScannerLogic()
    @Environment(\.dismiss) private var dismiss
    @State private var showingSuccessAlert = false
    @State private var successMessage = ""
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header
                VStack(spacing: 16) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 60))
                        .foregroundColor(.red)
                    
                    Text("Return Tools")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("Scan the QR code on each tool you want to return")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                .padding(.top, 20)
                .padding(.bottom, 30)
                
                // Scanner View
                ZStack {
                    QRCodeScannerView { qrCode in
                        scannerLogic.scanToolForReturn(qrCode: qrCode)
                    }
                    .cornerRadius(16)
                    .padding(.horizontal)
                    
                    // Scanning overlay
                    if scannerLogic.isLoading {
                        Color.black.opacity(0.3)
                            .cornerRadius(16)
                            .padding(.horizontal)
                        
                        VStack {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(1.5)
                            Text("Processing...")
                                .foregroundColor(.white)
                                .font(.headline)
                                .padding(.top)
                        }
                    }
                }
                .frame(height: 300)
                
                // Scanned Tools List
                if !scannerLogic.scannedTools.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Scanned Tools (\(scannerLogic.scannedTools.count))")
                            .font(.headline)
                            .padding(.horizontal)
                        
                        ScrollView {
                            LazyVStack(spacing: 8) {
                                ForEach(scannerLogic.scannedTools) { tool in
                                    ScannedToolReturnRow(tool: tool) {
                                        scannerLogic.removeScannedTool(tool)
                                    }
                                }
                            }
                            .padding(.horizontal)
                        }
                        .frame(maxHeight: 200)
                    }
                    .padding(.top, 20)
                }
                
                Spacer()
                
                // Action Buttons
                VStack(spacing: 12) {
                    if !scannerLogic.scannedTools.isEmpty {
                        Button(action: {
                            Task {
                                await scannerLogic.returnAllScannedTools()
                                if scannerLogic.errorMessage == nil {
                                    successMessage = "Successfully returned \(scannerLogic.scannedTools.count) tools"
                                    showingSuccessAlert = true
                                    await userToolsService.refreshAssignedTools()
                                }
                            }
                        }) {
                            HStack {
                                Image(systemName: "checkmark.circle")
                                Text("Return \(scannerLogic.scannedTools.count) Tools")
                            }
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(Color.red)
                            .cornerRadius(16)
                        }
                        .disabled(scannerLogic.isLoading)
                    }
                    
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(.secondary)
                }
                .padding(.horizontal)
                .padding(.bottom, 30)
            }
            .navigationTitle("Return Tools")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(trailing: Button("Done") {
                dismiss()
            })
        }
        .alert("Error", isPresented: .constant(scannerLogic.errorMessage != nil)) {
            Button("OK") {
                scannerLogic.clearError()
            }
        } message: {
            Text(scannerLogic.errorMessage ?? "")
        }
        .alert("Success", isPresented: $showingSuccessAlert) {
            Button("OK") {
                dismiss()
            }
        } message: {
            Text(successMessage)
        }
    }
}

// MARK: - Scanned Tool Return Row
struct ScannedToolReturnRow: View {
    let tool: Tool
    let onRemove: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Tool Icon
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .foregroundColor(.green)
            
            // Tool Info
            VStack(alignment: .leading, spacing: 2) {
                Text(tool.name)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                if let category = tool.category {
                    Text(category)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            // Value
            if let price = tool.purchasePrice {
                Text("$\(Int(price))")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.green)
            }
            
            // Remove Button
            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundColor(.red)
            }
        }
        .padding(12)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(8)
    }
}

// MARK: - Tool Return Scanner Logic
@MainActor
class ToolReturnScannerLogic: ObservableObject {
    @Published var scannedTools: [Tool] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let userToolsService = UserToolsService.shared
    
    func scanToolForReturn(qrCode: String) {
        guard !isLoading else { return }
        
        // Check if tool is already scanned
        if scannedTools.contains(where: { $0.qrCode == qrCode }) {
            errorMessage = "Tool already scanned"
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        Task {
            // Find the tool by QR code in user's assigned tools
            if let tool = userToolsService.assignedTools.first(where: { $0.qrCode == qrCode }) {
                scannedTools.append(tool)
            } else {
                errorMessage = "This tool is not assigned to you or not found"
            }
            
            isLoading = false
        }
    }
    
    func removeScannedTool(_ tool: Tool) {
        scannedTools.removeAll { $0.id == tool.id }
    }
    
    func returnAllScannedTools() async {
        guard !scannedTools.isEmpty else { return }
        
        isLoading = true
        errorMessage = nil
        
        do {
            try await userToolsService.returnTools(scannedTools)
            scannedTools.removeAll()
        } catch {
            errorMessage = "Failed to return tools: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    func clearError() {
        errorMessage = nil
    }
}

struct ToolReturnScannerView_Previews: PreviewProvider {
    static var previews: some View {
        ToolReturnScannerView()
    }
} 