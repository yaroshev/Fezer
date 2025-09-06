import SwiftUI

struct AccessRequestsView: View {
    let currentUser: User
    let onRequestCountChanged: (() async -> Void)?
    @StateObject private var accessRequestService = AccessRequestManagementService.shared
    
    @State private var pendingRequests: [AccessRequest] = []
    @State private var isLoading = false
    @State private var hasLoadedOnce = false
    @State private var errorMessage: String?
    @State private var selectedRequest: AccessRequest?
    
    init(currentUser: User, onRequestCountChanged: (() async -> Void)? = nil) {
        self.currentUser = currentUser
        self.onRequestCountChanged = onRequestCountChanged
    }
    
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
                        },
                        onApprove: {
                            await quickApproveRequest(request)
                        },
                        onDeny: {
                            await quickDenyRequest(request)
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
            
            // Notify parent view about the count change
            await onRequestCountChanged?()
            
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
                isLoading = false
                hasLoadedOnce = true
                print("AccessRequestsView: Error loading pending requests: \(error)")
            }
        }
    }
    
    // MARK: - Quick Actions
    
    private func quickApproveRequest(_ request: AccessRequest) async {
        do {
            // Use the requested role from the request as default for quick approval
            let assignedRole = User.UserRole(rawValue: request.requestedRole) ?? .employee
            
            let _ = try await accessRequestService.approveAccessRequest(
                request,
                assignedRole: assignedRole,
                adminNotes: nil,
                reviewedBy: currentUser.id,
                adminUser: currentUser
            )
            
            await loadPendingRequests()
            
            // Post notification for live updates on main thread
            await MainActor.run {
                NotificationCenter.default.post(name: NotificationNames.requestProcessed, object: nil)
            }
            
            print("AccessRequestsView: Successfully approved request for \(request.email)")
            
        } catch {
            await MainActor.run {
                errorMessage = "Failed to approve request: \(error.localizedDescription)"
            }
            print("AccessRequestsView: Error approving request: \(error)")
        }
    }
    
    private func quickDenyRequest(_ request: AccessRequest) async {
        do {
            try await accessRequestService.denyAccessRequest(
                request,
                adminNotes: nil,
                reviewedBy: currentUser.id,
                adminUser: currentUser
            )
            
            await loadPendingRequests()
            
            // Post notification for live updates on main thread
            await MainActor.run {
                NotificationCenter.default.post(name: NotificationNames.requestProcessed, object: nil)
            }
            
            print("AccessRequestsView: Successfully denied request for \(request.email)")
            
        } catch {
            await MainActor.run {
                errorMessage = "Failed to deny request: \(error.localizedDescription)"
            }
            print("AccessRequestsView: Error denying request: \(error)")
        }
    }
}

// MARK: - Access Request Card

struct AccessRequestCard: View {
    let request: AccessRequest
    let onTap: () -> Void
    let onApprove: () async -> Void
    let onDeny: () async -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            Button(action: onTap) {
                HStack(spacing: 12) {
                    // Main content
                    VStack(alignment: .leading, spacing: 6) {
                        Text(request.displayName)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                        
                        Text(request.email)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        HStack(spacing: 8) {
                            Text(request.formattedCreatedAt)
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Text("•")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Text("Role: \(request.requestedRole.capitalized)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    Spacer()
                    
                    // Action buttons
                    HStack(spacing: 8) {
                        Button(action: {
                            Task { await onDeny() }
                        }) {
                            Image(systemName: "xmark")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(width: 32, height: 32)
                                .background(Color.red)
                                .clipShape(Circle())
                        }
                        .buttonStyle(PlainButtonStyle())
                        
                        Button(action: {
                            Task { await onApprove() }
                        }) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(width: 32, height: 32)
                                .background(Color.green)
                                .clipShape(Circle())
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                .padding(16)
                .background(Color(.systemBackground))
                .cornerRadius(12)
                .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
            }
            .buttonStyle(PlainButtonStyle())
            
            // Thin separator for dark mode
            Divider()
                .padding(.horizontal, 16)
                .padding(.top, 8)
        }
    }
}

// MARK: - Role Badge

struct RoleBadge: View {
    let role: String
    
    private var roleColor: Color {
        switch role.lowercased() {
        case "admin":
            return .purple
        case "developer":
            return .indigo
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
    AccessRequestsView(
        currentUser: User(
            id: UUID(),
            email: "admin@example.com",
            firstName: "Admin",
            lastName: "User",
            role: .admin
        ),
        onRequestCountChanged: nil
    )
} 