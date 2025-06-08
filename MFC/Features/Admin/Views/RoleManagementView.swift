import SwiftUI

struct RoleManagementView: View {
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "key.fill")
                .font(.system(size: 60))
                .foregroundColor(.blue)
            
            VStack(spacing: 12) {
                Text("Role Management")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Text("Advanced role and permission management will be available in a future update.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            
            VStack(spacing: 16) {
                Text("Current Roles:")
                    .font(.headline)
                    .fontWeight(.medium)
                
                VStack(spacing: 8) {
                    RoleInfoCard(
                        title: "Admin",
                        description: "Full system access and user management",
                        color: .purple
                    )
                    
                    RoleInfoCard(
                        title: "Employee",
                        description: "Standard access to work features",
                        color: .orange
                    )
                    
                    RoleInfoCard(
                        title: "Client",
                        description: "Limited access to client-specific features",
                        color: .green
                    )
                }
            }
            
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct RoleInfoCard: View {
    let title: String
    let description: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(color)
                .frame(width: 12, height: 12)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding(12)
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
}

#Preview {
    RoleManagementView()
} 