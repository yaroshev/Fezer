import SwiftUI

struct ToolReturnWarningView: View {
    @StateObject private var userToolsService = UserToolsService.shared
    @StateObject private var clockInOutManager = ClockInOutManager.shared
    @Environment(\.dismiss) private var dismiss
    let onReturnToolsTap: (() -> Void)?
    
    init(onReturnToolsTap: (() -> Void)? = nil) {
        self.onReturnToolsTap = onReturnToolsTap
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Warning Icon
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 80))
                    .foregroundColor(.orange)
                    .padding(.top, 40)
                
                // Warning Message
                VStack(spacing: 12) {
                    Text("Tools Not Returned")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    Text("You have \(userToolsService.assignedToolCount) tools assigned to you. Please return them before clocking out.")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                
                // Tools List
                if userToolsService.hasAssignedTools {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Assigned Tools:")
                            .font(.headline)
                            .padding(.horizontal)
                        
                        ScrollView {
                            LazyVStack(spacing: 8) {
                                ForEach(userToolsService.assignedTools) { tool in
                                    WarningToolRow(tool: tool)
                                }
                            }
                            .padding(.horizontal)
                        }
                        .frame(maxHeight: 200)
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                        .padding(.horizontal)
                    }
                }
                
                Spacer()
                
                // Action Buttons
                VStack(spacing: 12) {
                    // Return Tools Button
                    Button(action: {
                        dismiss()
                        onReturnToolsTap?()
                    }) {
                        HStack {
                            Image(systemName: "qrcode.viewfinder")
                                .font(.title3)
                            Text("Return Tools")
                                .font(.headline)
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color.red)
                        .cornerRadius(16)
                    }
                    
                    // Contact Management Message
                    VStack(spacing: 8) {
                        Text("Unable to return tools?")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        
                        Text("Contact your supervisor or management to explain the situation. Only management can clock you out with unreturned tools.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                    }
                    .padding(.vertical, 12)
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                    
                    // Cancel Button
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(.secondary)
                }
                .padding(.horizontal)
                .padding(.bottom, 30)
            }
            .navigationTitle("Warning")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(trailing: Button("Cancel") {
                dismiss()
            })
        }
        .onAppear {
            Task {
                await userToolsService.refreshAssignedTools()
            }
        }
    }
}

// MARK: - Warning Tool Row
struct WarningToolRow: View {
    let tool: Tool
    
    var body: some View {
        HStack(spacing: 12) {
            // Tool Icon
            Image(systemName: "wrench.fill")
                .font(.title3)
                .foregroundColor(.orange)
                .frame(width: 32, height: 32)
                .background(Color.orange.opacity(0.1))
                .cornerRadius(6)
            
            // Tool Info
            VStack(alignment: .leading, spacing: 2) {
                Text(tool.name)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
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
                    .foregroundColor(.orange)
            }
        }
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(8)
    }
}

struct ToolReturnWarningView_Previews: PreviewProvider {
    static var previews: some View {
        ToolReturnWarningView()
    }
} 