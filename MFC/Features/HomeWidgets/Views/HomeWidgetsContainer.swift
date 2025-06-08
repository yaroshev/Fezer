import SwiftUI

struct HomeWidgetsContainer: View {
    let user: User
    @ObservedObject var clockInOutManager: ClockInOutManager
    let onToolsWidgetTap: () -> Void
    let onReturnToolsTap: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            // Widgets Grid - 2x2 layout
            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ], spacing: 12) {
                
                if user.role == .employee {
                    // Employee Widgets
                    
                    // My Clock Widget (top left)
                    ClockStatusWidget(clockInOutManager: clockInOutManager, title: "My Clock")
                    
                    // My Tools Widget (top right)
                    ToolsStatusWidget(title: "My Tools", onReturnToolsTap: onReturnToolsTap)
                    
                    // My Tasks Widget (bottom left)
                    PlaceholderWidget(
                        title: "My Tasks",
                        icon: "checklist",
                        color: .orange,
                        description: "Coming Soon"
                    )
                    
                    // My Status Widget (bottom right)
                    PlaceholderWidget(
                        title: "My Status",
                        icon: "person.badge.clock",
                        color: .purple,
                        description: "Coming Soon"
                    )
                    
                } else if user.role == .admin {
                    // Admin Widgets
                    
                    // My Clock Widget (top left)
                    ClockStatusWidget(clockInOutManager: clockInOutManager, title: "My Clock")
                    
                    // My Inventory Widget (top right)
                    ToolsStatusWidget(title: "My Inventory", onReturnToolsTap: onReturnToolsTap)
                    
                    // My Projects Widget (bottom left)
                    PlaceholderWidget(
                        title: "My Projects",
                        icon: "building.2",
                        color: .green,
                        description: "Coming Soon"
                    )
                    
                    // My Clients Widget (bottom right)
                    PlaceholderWidget(
                        title: "My Clients",
                        icon: "person.3",
                        color: .blue,
                        description: "Coming Soon"
                    )
                    
                } else {
                    // Default/Client widgets (fallback)
                    ClockStatusWidget(clockInOutManager: clockInOutManager)
                    
                    ToolsStatusWidget()
                    
                    PlaceholderWidget(
                        title: "Projects",
                        icon: "building.2",
                        color: .green,
                        description: "Coming Soon"
                    )
                    
                    PlaceholderWidget(
                        title: "Reports",
                        icon: "chart.bar",
                        color: .purple,
                        description: "Coming Soon"
                    )
                }
            }
            .padding(.horizontal)
            
            // My Documents Widget (full width for both roles)
            if user.role == .employee || user.role == .admin {
                PlaceholderWidget(
                    title: "My Documents",
                    icon: "doc.text",
                    color: .indigo,
                    description: "Coming Soon"
                )
                .padding(.horizontal)
            }
        }
    }
}

// MARK: - Placeholder Widget

struct PlaceholderWidget: View {
    let title: String
    let icon: String
    let color: Color
    let description: String
    
    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(color)
                
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
            }
            
            // Content
            VStack(spacing: 8) {
                Image(systemName: "ellipsis")
                    .font(.title)
                    .foregroundColor(.gray)
                
                Text(description)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.gray)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 120)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
        .opacity(0.6)
    }
}

struct HomeWidgetsContainer_Previews: PreviewProvider {
    static var previews: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("Employee View")
                    .font(.title2)
                    .fontWeight(.bold)
                
                HomeWidgetsContainer(
                    user: User(
                        id: UUID(),
                        email: "employee@example.com",
                        firstName: "John",
                        lastName: "Doe",
                        role: .employee
                    ),
                    clockInOutManager: ClockInOutManager.shared,
                    onToolsWidgetTap: {
                        print("Tools widget tapped")
                    },
                    onReturnToolsTap: {
                        print("Return tools tapped")
                    }
                )
                
                Divider()
                
                Text("Admin View")
                    .font(.title2)
                    .fontWeight(.bold)
                
                HomeWidgetsContainer(
                    user: User(
                        id: UUID(),
                        email: "admin@example.com",
                        firstName: "Jane",
                        lastName: "Smith",
                        role: .admin
                    ),
                    clockInOutManager: ClockInOutManager.shared,
                    onToolsWidgetTap: {
                        print("Tools widget tapped")
                    },
                    onReturnToolsTap: {
                        print("Return tools tapped")
                    }
                )
            }
            .padding(.vertical)
        }
        .background(Color(.systemGray6))
    }
} 