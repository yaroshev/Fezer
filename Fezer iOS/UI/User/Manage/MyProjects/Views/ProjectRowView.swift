import SwiftUI

struct ProjectRowView: View {
    let project: Project
    let onTap: (() -> Void)?
    let onToggleStatus: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Project icon
            RoundedRectangle(cornerRadius: 6)
                .fill(project.isActive ? Color.blue : Color.gray)
                .frame(width: 32, height: 32)
                .overlay(
                    Image(systemName: "building.2")
                        .foregroundColor(.white)
                        .font(.system(size: 14, weight: .medium))
                )
            
            // Project details
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(project.name)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    
                    Spacer()
                    
                    // Status indicator
                    Circle()
                        .fill(project.isActive ? Color.green : Color.gray)
                        .frame(width: 6, height: 6)
                }
                
                if let location = project.location {
                    Text(location)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                
                if let managerName = project.managerName {
                    Text(managerName)
                        .font(.caption)
                        .foregroundColor(.blue)
                        .lineLimit(1)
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
                Label(
                    project.isActive ? "Deactivate" : "Activate",
                    systemImage: project.isActive ? "pause.circle" : "play.circle"
                )
            }
            .tint(project.isActive ? .orange : .green)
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
        ProjectRowView(
            project: Project(
                name: "3200 Tillicum",
                description: "Main office building renovation project",
                location: "Victoria, BC",
                isActive: true
            ),
            onTap: {},
            onToggleStatus: {},
            onDelete: {}
        )
        
        ProjectRowView(
            project: Project(
                name: "Warehouse Project",
                description: "Storage facility construction",
                location: "Vancouver, BC",
                isActive: false
            ),
            onTap: {},
            onToggleStatus: {},
            onDelete: {}
        )
    }
    .listStyle(PlainListStyle())
} 