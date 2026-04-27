import SwiftUI

// MARK: - Tool Row View
struct ToolRowView: View {
    let tool: Tool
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
                    Text(tool.itemStatus.displayName)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(tool.itemStatus.color)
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
            ToolDetailView(toolId: tool.id, onUpdate: { Task { await onUpdate() } })
        }
    }
} 
