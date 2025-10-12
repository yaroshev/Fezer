import SwiftUI

struct HRView: View {
    let user: User
    @StateObject private var accessRequestService = AccessRequestManagementService.shared
    @State private var pendingRequestCount = 0
    
    var body: some View {
        ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 8) {
                        Text("Human Resources")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                        
                        Text("Manage teams and employees")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 20)
                    
                    // My Teams Button
                    NavigationLink(destination: MyTeamsView()) {
                        HStack(spacing: 16) {
                            // Icon container
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.green)
                                .frame(width: 50, height: 50)
                                .overlay(
                                    Image(systemName: "person.3")
                                        .foregroundColor(.white)
                                        .font(.system(size: 24, weight: .medium))
                                )
                            
                            // Text content
                            VStack(alignment: .leading, spacing: 4) {
                                Text("My Teams")
                                    .font(.headline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.primary)
                                
                                Text("Create and manage work teams")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            // Chevron
                            Image(systemName: "chevron.right")
                                .foregroundColor(Color(UIColor.tertiaryLabel))
                                .font(.system(size: 14, weight: .medium))
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                        .background(Color(.systemGray6))
                        .cornerRadius(16)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .padding(.horizontal, 20)
                    
                    // User Management Button
                    NavigationLink(destination: UserManagementView(currentUser: user)) {
                        ZStack {
                            HStack(spacing: 16) {
                                // Icon container
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.purple)
                                    .frame(width: 50, height: 50)
                                    .overlay(
                                        Image(systemName: "person.2")
                                            .foregroundColor(.white)
                                            .font(.system(size: 24, weight: .medium))
                                    )
                                
                                // Text content
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("User Management")
                                        .font(.headline)
                                        .fontWeight(.semibold)
                                        .foregroundColor(.primary)
                                    
                                    Text("Manage employee accounts and access requests")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                                
                                // Chevron
                                Image(systemName: "chevron.right")
                                    .foregroundColor(Color(UIColor.tertiaryLabel))
                                    .font(.system(size: 14, weight: .medium))
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
                            .background(Color(.systemGray6))
                            .cornerRadius(16)
                            
                            // Red dot positioned at top-right corner of entire button
                            if pendingRequestCount > 0 {
                                VStack {
                                    HStack {
                                        Spacer()
                                        Text("\(pendingRequestCount)")
                                            .font(.caption2)
                                            .fontWeight(.bold)
                                            .foregroundColor(.white)
                                            .frame(minWidth: 18, minHeight: 18)
                                            .background(Color.red)
                                            .clipShape(Circle())
                                            .offset(x: -8, y: 8)
                                    }
                                    Spacer()
                                }
                            }
                        }
                    }
                    .buttonStyle(PlainButtonStyle())
                    .padding(.horizontal, 20)
                    
                    // Additional HR features section
                    VStack(spacing: 16) {
                        HStack {
                            Text("HR Tools")
                                .font(.title3)
                                .fontWeight(.semibold)
                            
                            Spacer()
                        }
                        .padding(.horizontal, 20)
                        
                        // Additional HR features (coming soon)
                        VStack(spacing: 12) {
                            HRFeatureRow(
                                title: "Performance Reviews",
                                description: "Manage employee evaluations",
                                icon: "star.circle",
                                isEnabled: false
                            )
                            
                            HRFeatureRow(
                                title: "Time Tracking",
                                description: "Monitor work hours and attendance",
                                icon: "clock",
                                isEnabled: false
                            )
                            
                            HRFeatureRow(
                                title: "Employee Directory",
                                description: "Browse company contacts",
                                icon: "person.crop.circle",
                                isEnabled: false
                            )
                        }
                        .padding(.horizontal, 20)
                    }
                    
                    Spacer(minLength: 40)
                }
            }
            .navigationTitle("Human Resources")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                await loadPendingRequestCount()
            }
            .onReceive(NotificationCenter.default.publisher(for: NotificationNames.requestProcessed)) { _ in
                Task {
                    await loadPendingRequestCount()
                }
            }
    }
    
    private func loadPendingRequestCount() async {
        do {
            let count = try await accessRequestService.getPendingRequestCount()
            await MainActor.run {
                pendingRequestCount = count
            }
        } catch {
            print("HRView: Error loading pending request count: \(error)")
        }
    }
}

// MARK: - HR Feature Row
struct HRFeatureRow: View {
    let title: String
    let description: String
    let icon: String
    let isEnabled: Bool
    
    var body: some View {
        HStack(spacing: 16) {
            // Icon container
            RoundedRectangle(cornerRadius: 10)
                .fill(isEnabled ? Color.blue : Color.gray)
                .frame(width: 40, height: 40)
                .overlay(
                    Image(systemName: icon)
                        .foregroundColor(.white)
                        .font(.system(size: 18, weight: .medium))
                )
            
            // Text content
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(isEnabled ? .primary : .secondary)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            if !isEnabled {
                Text("Coming Soon")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color(.systemGray5))
                    .cornerRadius(6)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(.systemGray4), lineWidth: 1)
        )
        .opacity(isEnabled ? 1.0 : 0.6)
    }
}

struct HRView_Previews: PreviewProvider {
    static var previews: some View {
        HRView(user: User(
            id: UUID(),
            email: "dev@example.com",
            firstName: "Jane",
            lastName: "Smith",
            role: .developer
        ))
    }
} 