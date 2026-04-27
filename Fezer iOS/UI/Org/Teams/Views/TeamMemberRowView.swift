import SwiftUI

struct TeamMemberRowView: View {
    let member: TeamMember
    let canEdit: Bool
    let onRoleChange: (TeamRole) -> Void
    let onRemove: () -> Void
    
    @State private var showingRoleSheet = false
    @State private var showingRemoveAlert = false
    
    var body: some View {
        HStack(spacing: 12) {
            // User Avatar/Icon
            RoundedRectangle(cornerRadius: 8)
                .fill(roleColor)
                .frame(width: 40, height: 40)
                .overlay(
                    Image(systemName: member.role.iconName)
                        .foregroundColor(.white)
                        .font(.system(size: 16, weight: .medium))
                )
            
            // User Info
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(member.displayName)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    // Role Badge
                    Text(member.role.displayName)
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(roleColor)
                        .cornerRadius(4)
                }
                
                HStack(spacing: 8) {
                    if let email = member.email {
                        Text(email)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    if let userRole = member.userRole {
                        Text("• \(userRole.rawValue.capitalized)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Text("Joined \(member.formattedJoinedDate)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // Actions
            if canEdit {
                Menu {
                    // Role change options
                    ForEach(TeamRole.allCases, id: \.self) { role in
                        if role != member.role {
                            Button {
                                onRoleChange(role)
                            } label: {
                                Label("Make \(role.displayName)", systemImage: role.iconName)
                            }
                        }
                    }
                    
                    Divider()
                    
                    Button(role: .destructive) {
                        showingRemoveAlert = true
                    } label: {
                        Label("Remove from Team", systemImage: "person.badge.minus")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
        .cornerRadius(8)
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 1)
        .alert("Remove Team Member", isPresented: $showingRemoveAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Remove", role: .destructive) {
                onRemove()
            }
        } message: {
            Text("Are you sure you want to remove \(member.displayName) from this team?")
        }
    }
    
    private var roleColor: Color {
        switch member.role {
        case .leader:
            return .orange
        case .member:
            return .blue
        }
    }
}

#Preview {
    VStack(spacing: 12) {
        TeamMemberRowView(
            member: TeamMember(
                teamId: UUID(),
                userId: UUID(),
                role: .leader,
                firstName: "John",
                lastName: "Doe",
                email: "john.doe@example.com",
                userRole: User.UserRole.developer
            ),
            canEdit: true,
            onRoleChange: { _ in },
            onRemove: { }
        )
        
        TeamMemberRowView(
            member: TeamMember(
                teamId: UUID(),
                userId: UUID(),
                role: .member,
                firstName: "Jane",
                lastName: "Smith",
                email: "jane.smith@example.com",
                userRole: User.UserRole.user
            ),
            canEdit: false,
            onRoleChange: { _ in },
            onRemove: { }
        )
    }
    .padding()
} 