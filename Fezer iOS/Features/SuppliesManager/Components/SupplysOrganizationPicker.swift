import SwiftUI

struct SuppliesOrganizationPicker: View {
    @Binding var selectedMode: SuppliesOrganization
    
    var body: some View {
        HStack(spacing: 0) {
            ForEach(SuppliesOrganization.allCases, id: \.self) { mode in
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        selectedMode = mode
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: mode.icon)
                            .font(.system(size: 16, weight: .medium))
                        
                        Text(mode.shortDisplayName)
                            .font(.system(size: 15, weight: .medium))
                    }
                    .foregroundColor(selectedMode == mode ? .white : .primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(selectedMode == mode ? Color.blue : Color.clear)
                    )
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemGray6))
        )
    }
}

// Extension to add shorter display names for the picker
extension SuppliesOrganization {
    var shortDisplayName: String {
        switch self {
        case .project:
            return "Project"
        case .category:
            return "Category"
        case .status:
            return "Status"
        }
    }
} 