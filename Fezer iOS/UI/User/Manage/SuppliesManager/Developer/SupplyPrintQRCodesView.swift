import SwiftUI
import CoreImage.CIFilterBuiltins

// MARK: - Print QR Codes View
struct SupplyPrintQRCodesView: View {
    @StateObject private var toolService = SupplyTrackingService.shared
    @State private var tools: [Supply] = []
    @State private var selectedSupplyIds: Set<UUID> = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var showingPrintPreview = false
    @State private var searchText = ""
    
    var body: some View {
        VStack(spacing: 0) {
            // Header Section
            headerSection
            
            // Content (stable ScrollView to prevent search bar jump)
            contentScrollView
            
            // Bottom Action Bar
            if !selectedSupplyIds.isEmpty {
                bottomActionBar
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Print QR Codes")
        .navigationBarTitleDisplayMode(.large)
        .searchable(text: $searchText, prompt: "Search tools...")
        .onAppear {
            Task {
                await loadSupplies()
            }
        }
        .alert("Error", isPresented: .constant(errorMessage != nil)) {
            Button("OK") {
                errorMessage = nil
            }
        } message: {
            if let errorMessage = errorMessage {
                Text(errorMessage)
            }
        }
        .sheet(isPresented: $showingPrintPreview) {
            SupplyQRCodesPrintPreviewView(tools: selectedSupplies)
        }
    }
    
    // MARK: - View Components
    
    private var headerSection: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Select Supplies")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    Text("Choose tools to print QR codes for")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if !tools.isEmpty {
                    Button(selectedSupplyIds.count == filteredSupplies.count ? "Deselect All" : "Select All") {
                        if selectedSupplyIds.count == filteredSupplies.count {
                            selectedSupplyIds.removeAll()
                        } else {
                            selectedSupplyIds = Set(filteredSupplies.map { $0.id })
                        }
                    }
                    .font(.subheadline)
                    .foregroundColor(.blue)
                }
            }
            
            // Selection Summary
            if !selectedSupplyIds.isEmpty {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    
                    Text("\(selectedSupplyIds.count) tool\(selectedSupplyIds.count == 1 ? "" : "s") selected")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.green.opacity(0.1))
                .cornerRadius(8)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 1)
    }
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading tools...")
                .foregroundColor(.secondary)
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "qrcode")
                .font(.system(size: 60))
                .foregroundColor(.blue)
            
            Text("No Supplies Available")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("Add tools to your inventory to print QR codes")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
    
    private var contentScrollView: some View {
        ZStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(filteredSupplies) { tool in
                        SupplySelectionCard(
                            tool: tool,
                            isSelected: selectedSupplyIds.contains(tool.id)
                        ) {
                            toggleSupplySelection(tool.id)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }

            if isLoading {
                loadingView
                    .padding(.top, 40)
            } else if tools.isEmpty {
                emptyStateView
                    .padding(.top, 40)
            }
        }
    }
    
    private var bottomActionBar: some View {
        VStack(spacing: 12) {
            Button {
                showingPrintPreview = true
            } label: {
                HStack {
                    Image(systemName: "printer.fill")
                        .font(.title3)
                    
                    Text("Print \(selectedSupplyIds.count) QR Code\(selectedSupplyIds.count == 1 ? "" : "s")")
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
    
    private var filteredSupplies: [Supply] {
        if searchText.isEmpty {
            return tools.sorted { $0.name < $1.name }
        } else {
            return tools.filter { tool in
                tool.name.localizedCaseInsensitiveContains(searchText) ||
                (tool.category?.localizedCaseInsensitiveContains(searchText) ?? false) ||
                (tool.serialNumber?.localizedCaseInsensitiveContains(searchText) ?? false)
            }.sorted { $0.name < $1.name }
        }
    }
    
    private var selectedSupplies: [Supply] {
        tools.filter { selectedSupplyIds.contains($0.id) }
    }
    
    // MARK: - Methods
    
    private func loadSupplies() async {
        isLoading = true
        errorMessage = nil
        
        do {
            tools = try await toolService.fetchSupplies()
        } catch {
            errorMessage = "Failed to load tools: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    private func toggleSupplySelection(_ toolId: UUID) {
        if selectedSupplyIds.contains(toolId) {
            selectedSupplyIds.remove(toolId)
        } else {
            selectedSupplyIds.insert(toolId)
        }
    }
}

// MARK: - Supply Selection Card
struct SupplySelectionCard: View {
    let tool: Supply
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Selection Indicator
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundColor(isSelected ? .blue : .secondary)
                
                // QR Code Preview
                SupplySupplyQRCodePreview(qrCode: tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))")
                    .frame(width: 50, height: 50)
                
                // Supply Info
                VStack(alignment: .leading, spacing: 4) {
                    Text(tool.name)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.leading)
                    
                    if let category = tool.category {
                        Text(category)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    Text(tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                
                Spacer()
                
                // Status Badge
                SupplySupplyStatusBadge(status: tool.status)
            }
            .padding(16)
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.blue : Color(.systemGray4), lineWidth: isSelected ? 2 : 0.5)
            )
            .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Supporting Views

struct SupplySupplyQRCodePreview: View {
    let qrCode: String
    
    var body: some View {
        if let qrImage = generateQRCode(from: qrCode) {
            Image(uiImage: qrImage)
                .interpolation(.none)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .background(Color.white)
                .cornerRadius(8)
        } else {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.systemGray5))
                .overlay(
                    Image(systemName: "qrcode")
                        .font(.title3)
                        .foregroundColor(.secondary)
                )
        }
    }
    
    private func generateQRCode(from string: String) -> UIImage? {
        let data = string.data(using: String.Encoding.ascii)
        
        if let filter = CIFilter(name: "CIQRCodeGenerator") {
            filter.setValue(data, forKey: "inputMessage")
            let transform = CGAffineTransform(scaleX: 3, y: 3)
            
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

struct SupplySupplyStatusBadge: View {
    let status: SupplyStatus
    
    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
            
            Text(status.displayName)
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundColor(statusColor)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(statusColor.opacity(0.1))
        .cornerRadius(12)
    }
    
    private var statusColor: Color {
        switch status {
        case .available:
            return .green
        case .checkedOut:
            return .orange
        case .maintenance:
            return .red
        case .lost:
            return .black
        }
    }
} 