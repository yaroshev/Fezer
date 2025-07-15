import SwiftUI

struct MyProjectsWidget: View {
    @State private var showingProjects = false
    
    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                Image(systemName: "folder.fill")
                    .font(.title2)
                    .foregroundColor(.blue)
                
                Text("My Projects")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
            }
            
            // Content
            VStack(spacing: 8) {
                Image(systemName: "folder")
                    .font(.title)
                    .foregroundColor(.blue)
                
                Text("View and manage your projects")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 120)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
        .onTapGesture {
            showingProjects = true
        }
        .sheet(isPresented: $showingProjects) {
            NavigationView {
                MyProjectsView()
            }
        }
    }
} 