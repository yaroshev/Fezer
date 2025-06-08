import SwiftUI

struct TeamRowView: View {
    let team: Team
    let onTap: (() -> Void)?
    let onToggleStatus: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Team icon
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.green)
                .frame(width: 32, height: 32)
                .overlay(
                    Image(systemName: "person.3")
                        .foregroundColor(.white)
                        .font(.system(size: 14, weight: .medium))
                )
            
            // Team details
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(team.name)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    
                    Spacer()
                    
                    // Status indicator
                    Circle()
                        .fill(Color.green)
                        .frame(width: 6, height: 6)
                }
                
                if let description = team.description {
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                
                HStack(spacing: 8) {
                    // Member count
                    HStack(spacing: 2) {
                        Image(systemName: "person")
                            .font(.caption2)
                            .foregroundColor(.blue)
                        
                        Text(team.memberCountText)
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
                    
                    if let creatorName = team.createdByName {
                        Text("• by \(creatorName)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            
            Spacer()
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle()) // Makes entire row tappable
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            // Delete action
            Button {
                onDelete()
            } label: {
                Label("Delete", systemImage: "trash")
            }
            .tint(.red)
            
            // Toggle status action
            Button {
                onToggleStatus()
            } label: {
                Label("Delete Team", systemImage: "trash")
            }
            .tint(.red)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            // Quick edit action (only if onTap is provided)
            if let onTap = onTap {
                Button {
                    onTap()
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                .tint(.blue)
            }
        }
    }
}

#Preview {
    List {
        TeamRowView(
            team: Team(
                name: "Construction Team",
                description: "Main construction crew for building projects",
                createdBy: UUID(),
                createdByName: "John Doe", memberCount: 5
            ),
            onTap: {},
            onToggleStatus: {},
            onDelete: {}
        )
        
        TeamRowView(
            team: Team(
                name: "Design Team",
                description: "Creative design specialists",
                createdBy: UUID(),
                createdByName: "Jane Smith", memberCount: 3
            ),
            onTap: {},
            onToggleStatus: {},
            onDelete: {}
        )
    }
    .listStyle(PlainListStyle())
} 
