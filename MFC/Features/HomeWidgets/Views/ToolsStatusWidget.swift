import SwiftUI

struct ToolsStatusWidget: View {
    @StateObject private var userToolsService = UserToolsService.shared
    @State private var showingDetailCard = false
    let title: String
    let onReturnToolsTap: (() -> Void)?
    
    init(title: String = "My Tools", onReturnToolsTap: (() -> Void)? = nil) {
        self.title = title
        self.onReturnToolsTap = onReturnToolsTap
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                Image(systemName: userToolsService.hasAssignedTools ? "wrench.and.screwdriver.fill" : "wrench.and.screwdriver")
                    .font(.title2)
                    .foregroundColor(userToolsService.hasAssignedTools ? .orange : .gray)
                
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
            }
            
            // Content
            VStack(spacing: 8) {
                if userToolsService.hasAssignedTools {
                    // Show total value with dollar sign
                    Text("$\(Int(userToolsService.totalAssignedValue))")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.orange)
                    
                    Text("You are responsible for \(userToolsService.assignedToolCount) tools")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                } else {
                    Text("No Tools Assigned")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.gray)
                    
                    Text("Tap to scan tools")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 120)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
        .onTapGesture {
            showingDetailCard = true
        }
        .onAppear {
            Task {
                await userToolsService.refreshAssignedTools()
            }
        }
        .sheet(isPresented: $showingDetailCard) {
            UserToolsDetailCard(onReturnToolsTap: onReturnToolsTap)
        }
    }
}

// MARK: - User Tools Detail Card
struct UserToolsDetailCard: View {
    @StateObject private var userToolsService = UserToolsService.shared
    @StateObject private var authManager = AuthManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var showingToolHistory = false
    let onReturnToolsTap: (() -> Void)?
    
    init(onReturnToolsTap: (() -> Void)? = nil) {
        self.onReturnToolsTap = onReturnToolsTap
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 12) {
                    Image(systemName: "wrench.and.screwdriver.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.orange)
                    
                    Text("My Tools")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    if userToolsService.hasAssignedTools {
                        VStack(spacing: 4) {
                            Text("You are responsible for $\(Int(userToolsService.totalAssignedValue))")
                                .font(.headline)
                                .foregroundColor(.orange)
                                .multilineTextAlignment(.center)
                            
                            Text("\(userToolsService.assignedToolCount) tools assigned")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.top, 20)
                
                if userToolsService.hasAssignedTools {
                    // Tools List
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(userToolsService.assignedTools) { tool in
                                ToolRowCard(tool: tool)
                            }
                        }
                        .padding(.horizontal)
                    }
                    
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
                        
                        // Tool History Button
                        Button(action: {
                            showingToolHistory = true
                        }) {
                            HStack {
                                Image(systemName: "clock.arrow.circlepath")
                                    .font(.title3)
                                Text("Tool History")
                                    .font(.headline)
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
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                
                } else {
                    // No Tools State
                    VStack(spacing: 16) {
                        Image(systemName: "wrench.and.screwdriver")
                            .font(.system(size: 40))
                            .foregroundColor(.gray)
                        
                        Text("No Tools Assigned")
                            .font(.headline)
                            .foregroundColor(.gray)
                        
                        Text("You don't have any tools assigned to you at the moment.")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                        
                        // Tool History Button (even when no tools assigned)
                        Button(action: {
                            showingToolHistory = true
                        }) {
                            HStack {
                                Image(systemName: "clock.arrow.circlepath")
                                    .font(.title3)
                                Text("View Tool History")
                                    .font(.headline)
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
                        .padding(.horizontal)
                    }
                    .padding(.top, 40)
                    
                    Spacer()
                }
            }
            .navigationTitle("Tool Details")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(trailing: Button("Done") {
                dismiss()
            })
            .sheet(isPresented: $showingToolHistory) {
                if let currentUser = authManager.currentUser {
                    ToolHistoryView(userId: currentUser.id)
                }
            }
        }
    }
}

// MARK: - Tool Row Card
struct ToolRowCard: View {
    let tool: Tool
    
    var body: some View {
        HStack(spacing: 12) {
            // Tool Icon
            Image(systemName: "wrench.fill")
                .font(.title2)
                .foregroundColor(.orange)
                .frame(width: 40, height: 40)
                .background(Color.orange.opacity(0.1))
                .cornerRadius(8)
            
            // Tool Info
            VStack(alignment: .leading, spacing: 4) {
                Text(tool.name)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                if let category = tool.category {
                    Text(category)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                if let projectName = tool.projectName {
                    Text("Project: \(projectName)")
                        .font(.caption)
                        .foregroundColor(.blue)
                }
            }
            
            Spacer()
            
            // Value
            if let price = tool.purchasePrice {
                Text("$\(Int(price))")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.orange)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }
}

struct ToolsStatusWidget_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            ToolsStatusWidget()
            ToolsStatusWidget(title: "My Tools")
            ToolsStatusWidget(title: "My Inventory")
        }
        .padding()
        .background(Color(.systemGray6))
    }
} 