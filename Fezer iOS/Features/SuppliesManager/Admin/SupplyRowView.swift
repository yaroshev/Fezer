import SwiftUI

// MARK: - Supply Row View
struct SupplyRowView: View {
    let tool: Supply
    let onUpdate: () async -> Void
    @State private var showingQRCode = false
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(tool.name)
                    .font(.headline)
                
                if let serialNumber = tool.serialNumber {
                    Text("S/N: \(serialNumber)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    Text("ID: \(tool.id.uuidString.prefix(8))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                // Project Information
                HStack {
                    Image(systemName: "building.2")
                        .font(.caption)
                        .foregroundColor(.blue)
                    
                    Text(tool.displayProjectInfo)
                        .font(.caption)
                        .foregroundColor(tool.projectName != nil ? .blue : .secondary)
                        .lineLimit(1)
                }
                
                HStack {
                    Text(tool.status.displayName)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(statusColor(for: tool.status))
                        .foregroundColor(.white)
                        .cornerRadius(4)
                    
                    if let category = tool.category {
                        Text(category)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    if tool.purchasePrice != nil {
                        Text(tool.formattedPrice)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            Spacer()
            
            Button {
                showingQRCode = true
            } label: {
                VStack {
                    Image(systemName: "qrcode")
                        .font(.title2)
                        .foregroundColor(.blue)
                    
                    Text("QR")
                        .font(.caption)
                        .foregroundColor(.blue)
                }
            }
        }
        .padding(.vertical, 4)
        .sheet(isPresented: $showingQRCode) {
            SupplyDetailView(tool: tool, onUpdate: onUpdate)
        }
    }
    
    private func statusColor(for status: SupplyStatus) -> Color {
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
