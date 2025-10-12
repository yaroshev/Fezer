import SwiftUI

struct EmptyBlueprintsView: View {
    let onAddBlueprint: () -> Void
    let currentPhase: ProjectPhase?
    
    private var title: String {
        if let phase = currentPhase {
            return "No Blueprints in \(phase.name)"
        } else {
            return "No Blueprints Yet"
        }
    }
    
    private var description: String {
        if let phase = currentPhase {
            return "This phase doesn't have any blueprints yet. Upload blueprints to organize your project documents by phase."
        } else {
            return "Upload your first blueprint to start managing tasks spatially on your project site"
        }
    }
    
    var body: some View {
        VStack(spacing: 24) {
            // Icon
            Image(systemName: currentPhase != nil ? "folder" : "doc.text.image")
                .font(.system(size: 80, weight: .light))
                .foregroundColor(.secondary)
            
            // Title & Description
            VStack(spacing: 8) {
                Text(title)
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Text(description)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            
            // Add Blueprint Button
            Button(action: onAddBlueprint) {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                    Text("Add Blueprint")
                        .fontWeight(.semibold)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(
                    LinearGradient(
                        gradient: Gradient(colors: [Color.blue, Color.blue.opacity(0.8)]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .cornerRadius(16)
                .shadow(color: .blue.opacity(0.3), radius: 8, x: 0, y: 4)
            }
            .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
} 