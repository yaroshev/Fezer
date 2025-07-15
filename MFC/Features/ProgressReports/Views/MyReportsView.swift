import SwiftUI

/// Top-level container for all report-related features.
/// Opens from the “My Reports” card on the Admin dashboard.
struct MyReportsView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 8) {
                    Text("My Reports")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    
                    Text("Review and manage reports")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 20)
                
                // Project Reports button
                NavigationLink(destination: ProjectReportsView()) {
                    HStack(spacing: 16) {
                        // Icon container
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.purple)
                            .frame(width: 50, height: 50)
                            .overlay(
                                Image(systemName: "doc.text")
                                    .foregroundColor(.white)
                                    .font(.system(size: 24, weight: .medium))
                            )
                        
                        // Text content
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Project Reports")
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)
                            
                            Text("Browse reports by project")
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
                
                Spacer(minLength: 40)
            }
        }
        .navigationTitle("Reports")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
#Preview {
    NavigationView {
        MyReportsView()
    }
}
#endif 