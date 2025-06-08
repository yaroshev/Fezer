import SwiftUI

struct AccessRequestsView: View {
    let currentUser: User
    @StateObject private var accessRequestService = AccessRequestManagementService.shared
    
    @State private var pendingRequests: [AccessRequest] = []
    @State private var isLoading = false
    @State private var hasLoadedOnce = false
    @State private var errorMessage: String?
    @State private var selectedRequest: AccessRequest?
    
    var body: some View {
        VStack(spacing: 0) {
            if isLoading && !hasLoadedOnce {
                loadingView
            } else if pendingRequests.isEmpty {
                emptyStateView
            } else {
                requestsList
            }
        }
        .onAppear {
            print("AccessRequestsView: onAppear called, hasLoadedOnce: \(hasLoadedOnce)")
            if !hasLoadedOnce {
                Task {
                    await loadPendingRequests()
                }
            }
        }
        .refreshable {
            await loadPendingRequests()
        }
        .sheet(item: $selectedRequest) { request in
            NavigationView {
                AccessRequestApprovalSheet(
                    request: request,
                    currentUser: currentUser,
                    onRequestProcessed: {
                        await loadPendingRequests()
                    }
                )
            }
        }
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
            
            Text("Loading access requests...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Empty State
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "person.badge.plus")
                .font(.system(size: 60))
                .foregroundColor(.gray)
            
            Text("No Pending Requests")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("All access requests have been processed")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
    
    // MARK: - Requests List
    
    private var requestsList: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(pendingRequests) { request in
                    AccessRequestCard(
                        request: request,
                        onTap: {
                            selectedRequest = request
                        }
                    )
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
    }
    
    // MARK: - Data Loading
    
    private func loadPendingRequests() async {
        print("AccessRequestsView: Starting to load pending requests")
        isLoading = true
        errorMessage = nil
        
        do {
            let requests = try await accessRequestService.fetchPendingAccessRequests()
            await MainActor.run {
                pendingRequests = requests
                isLoading = false
                hasLoadedOnce = true
                print("AccessRequestsView: Successfully loaded \(requests.count) pending requests")
            }
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
                isLoading = false
                hasLoadedOnce = true
                print("AccessRequestsView: Error loading pending requests: \(error)")
            }
        }
    }
}

// MARK: - Access Request Card

struct AccessRequestCard: View {
    let request: AccessRequest
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                // Header with name and date
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(request.displayName)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                        
                        Text(request.email)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(request.formattedCreatedAt)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        RoleBadge(role: request.requestedRole)
                    }
                }
                
                // Phone number if available
                if let phoneNumber = request.phoneNumber {
                    HStack {
                        Image(systemName: "phone.fill")
                            .font(.caption)
                            .foregroundColor(.blue)
                        
                        Text(phoneNumber)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                    }
                }
                
                // Message if available
                if let message = request.message, !message.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Message:")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                        
                        Text(message)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .lineLimit(3)
                    }
                    .padding(.top, 4)
                }
                
                // Action indicator
                HStack {
                    Text("Tap to review")
                        .font(.caption)
                        .foregroundColor(.blue)
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(.blue)
                }
            }
            .padding(16)
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Role Badge

struct RoleBadge: View {
    let role: String
    
    private var roleColor: Color {
        switch role.lowercased() {
        case "admin":
            return .purple
        case "employee":
            return .orange
        case "client":
            return .green
        default:
            return .gray
        }
    }
    
    var body: some View {
        Text(role.capitalized)
            .font(.caption2)
            .fontWeight(.medium)
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(roleColor)
            .cornerRadius(6)
    }
}

#Preview {
    AccessRequestsView(currentUser: User(
        id: UUID(),
        email: "admin@example.com",
        firstName: "Admin",
        lastName: "User",
        role: .admin
    ))
} 