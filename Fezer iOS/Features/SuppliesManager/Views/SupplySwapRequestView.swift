import SwiftUI

struct SupplySwapRequestView: View {
    let user: User
    @StateObject private var swapService = SwapRequestService.shared
    @StateObject private var notificationService = NotificationService.shared
    @StateObject private var toolService = SupplyTrackingService.shared
    
    @State private var pendingRequests: [SwapRequest] = []
    @State private var requestSupplies: [UUID: [Supply]] = [:] // Cache tools for each request
    @State private var requesterNames: [UUID: String] = [:] // Cache requester names
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var selectedRequest: SwapRequest?
    @State private var showingResponseSheet = false
    @State private var responseMessage = ""
    @State private var isApproving = false
    
    var body: some View {
        NavigationView {
            VStack {
                if isLoading {
                    ProgressView("Loading swap requests...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if pendingRequests.isEmpty {
                    VStack(spacing: 20) {
                        Image(systemName: "arrow.triangle.swap")
                            .font(.system(size: 60))
                            .foregroundColor(.gray)
                        
                        Text("No Pending Requests")
                            .font(.title2)
                            .fontWeight(.semibold)
                        
                        Text("You don't have any pending tool swap requests")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(pendingRequests) { request in
                            SupplySwapRequestRow(
                                request: request,
                                tools: requestSupplies[request.id] ?? [],
                                requesterName: requesterNames[request.requesterId] ?? "Unknown User",
                                onApprove: { approveRequest(request) },
                                onDeny: { denyRequest(request) }
                            )
                        }
                    }
                    .refreshable {
                        await loadPendingRequests()
                    }
                }
                
                if let errorMessage = errorMessage {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .padding()
                }
            }
            .navigationTitle("Swap Requests")
            .navigationBarItems(trailing: Button("Refresh") {
                Task { await loadPendingRequests() }
            })
            .task {
                await loadPendingRequests()
            }
            .sheet(isPresented: $showingResponseSheet) {
                if let request = selectedRequest {
                    SupplySwapResponseSheet(
                        request: request,
                        tools: requestSupplies[request.id] ?? [],
                        requesterName: requesterNames[request.requesterId] ?? "Unknown User",
                        responseMessage: $responseMessage,
                        isApproving: $isApproving,
                        onSubmit: { await submitResponse() }
                    )
                }
            }
        }
    }
    
    // MARK: - Actions
    
    private func loadPendingRequests() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let requests = try await swapService.fetchPendingSwapRequests(for: user.id)
            pendingRequests = requests
            
            // Load tools and requester names for each request
            for request in requests {
                await loadSuppliesForRequest(request)
                await loadRequesterName(request.requesterId)
            }
        } catch {
            errorMessage = "Failed to load swap requests: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    private func loadSuppliesForRequest(_ request: SwapRequest) async {
        var tools: [Supply] = []
        
        for toolId in request.toolIds {
            if let tool = try? await toolService.fetchSupply(byId: toolId) {
                tools.append(tool)
            }
        }
        
        requestSupplies[request.id] = tools
    }
    
    private func loadRequesterName(_ requesterId: UUID) async {
        guard requesterNames[requesterId] == nil else { return }
        
        do {
            let supabase = SupabaseService.shared.supabaseClient
            let query = supabase.from("users")
                .select("first_name, last_name, email")
                .eq("id", value: requesterId.uuidString)
                .single()
            
            let response = try await query.execute()
            
            if let userData = try? JSONDecoder().decode(UserResponseWithNames.self, from: response.data) {
                let displayName: String
                if let firstName = userData.first_name, let lastName = userData.last_name {
                    displayName = "\(firstName) \(lastName)"
                } else if let firstName = userData.first_name {
                    displayName = firstName
                } else if let lastName = userData.last_name {
                    displayName = lastName
                } else {
                    displayName = userData.email.components(separatedBy: "@").first ?? userData.email
                }
                requesterNames[requesterId] = displayName
            }
        } catch {
            requesterNames[requesterId] = "Unknown User"
        }
    }
    
    private func approveRequest(_ request: SwapRequest) {
        selectedRequest = request
        isApproving = true
        responseMessage = ""
        showingResponseSheet = true
    }
    
    private func denyRequest(_ request: SwapRequest) {
        selectedRequest = request
        isApproving = false
        responseMessage = ""
        showingResponseSheet = true
    }
    
    private func submitResponse() async {
        guard let request = selectedRequest else { return }
        
        do {
            if isApproving {
                _ = try await swapService.approveSwapRequest(
                    request,
                    responseMessage: responseMessage.isEmpty ? nil : responseMessage
                )
            } else {
                _ = try await swapService.denySwapRequest(
                    request,
                    responseMessage: responseMessage.isEmpty ? nil : responseMessage
                )
            }
            
            // Remove the request from the list
            pendingRequests.removeAll { $0.id == request.id }
            
            showingResponseSheet = false
            selectedRequest = nil
            responseMessage = ""
            
        } catch {
            errorMessage = "Failed to respond to swap request: \(error.localizedDescription)"
        }
    }
}

// MARK: - Swap Request Row
struct SupplySwapRequestRow: View {
    let request: SwapRequest
    let tools: [Supply]
    let requesterName: String
    let onApprove: () -> Void
    let onDeny: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Swap Request from \(requesterName)")
                        .font(.headline)
                    
                    Text(request.createdAt, style: .relative)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "arrow.triangle.swap")
                    .font(.title2)
                    .foregroundColor(.orange)
            }
            
            // Message
            if let message = request.message {
                Text(message)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .padding(.vertical, 4)
            }
            
            // Supplies
            VStack(alignment: .leading, spacing: 8) {
                Text("Requested Supplies (\(tools.count))")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                ForEach(tools) { tool in
                    HStack {
                        Image(systemName: "wrench.and.screwdriver")
                            .foregroundColor(.blue)
                        
                        Text(tool.name)
                            .font(.body)
                        
                        Spacer()
                        
                        Text(tool.category ?? "Supply")
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.gray.opacity(0.2))
                            .cornerRadius(4)
                    }
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(Color(.systemGray6))
            .cornerRadius(8)
            
            // Action Buttons
            HStack(spacing: 12) {
                Button(action: onDeny) {
                    HStack {
                        Image(systemName: "xmark")
                        Text("Deny")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.red)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                
                Button(action: onApprove) {
                    HStack {
                        Image(systemName: "checkmark")
                        Text("Approve")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.green)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(radius: 2)
    }
}

// MARK: - Swap Response Sheet
struct SupplySwapResponseSheet: View {
    let request: SwapRequest
    let tools: [Supply]
    let requesterName: String
    @Binding var responseMessage: String
    @Binding var isApproving: Bool
    let onSubmit: () async -> Void
    
    @Environment(\.dismiss) private var dismiss
    @State private var isSubmitting = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Header
                VStack(spacing: 8) {
                    Image(systemName: isApproving ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.system(size: 60))
                        .foregroundColor(isApproving ? .green : .red)
                    
                    Text(isApproving ? "Approve Swap Request" : "Deny Swap Request")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("From \(requesterName)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                // Supplies Summary
                VStack(alignment: .leading, spacing: 8) {
                    Text("Supplies (\(tools.count))")
                        .font(.headline)
                    
                    ForEach(tools) { tool in
                        HStack {
                            Image(systemName: "wrench.and.screwdriver")
                                .foregroundColor(.blue)
                            Text(tool.name)
                            Spacer()
                        }
                    }
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(8)
                
                // Response Message
                VStack(alignment: .leading, spacing: 8) {
                    Text("Response Message (Optional)")
                        .font(.headline)
                    
                    TextEditor(text: $responseMessage)
                        .frame(height: 100)
                        .padding(8)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                }
                
                Spacer()
                
                // Submit Button
                Button(action: {
                    isSubmitting = true
                    Task {
                        await onSubmit()
                        isSubmitting = false
                    }
                }) {
                    HStack {
                        if isSubmitting {
                            ProgressView()
                                .scaleEffect(0.8)
                        }
                        Text(isApproving ? "Approve Request" : "Deny Request")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(isApproving ? Color.green : Color.red)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
                .disabled(isSubmitting)
            }
            .padding()
            .navigationTitle(isApproving ? "Approve" : "Deny")
            .navigationBarItems(
                leading: Button("Cancel") { dismiss() }
            )
        }
    }
}

#Preview {
    SupplySwapRequestView(user: User(id: UUID(), email: "user@example.com", firstName: "John", lastName: "Doe", role: .employee))
} 