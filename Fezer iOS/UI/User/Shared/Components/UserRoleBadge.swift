import SwiftUI

struct UserRoleBadge: View {
    let role: User.UserRole
    
    var body: some View {
        Text(role.displayName)
            .font(.caption2)
            .fontWeight(.semibold)
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(backgroundColor(for: role))
            .cornerRadius(4)
    }
    
    private func backgroundColor(for role: User.UserRole) -> Color {
        switch role {
        case .developer:
            return Color.indigo
        case .user:
            return Color.gray
        }
    }
}


