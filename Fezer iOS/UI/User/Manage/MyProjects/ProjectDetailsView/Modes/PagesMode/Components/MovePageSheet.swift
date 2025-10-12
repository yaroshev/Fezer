import SwiftUI

struct MovePageSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var viewModel: ProjectDetailsViewModel
    
    let blueprint: Blueprint
    @State private var selectedPhaseId: UUID?
    @State private var isMoving = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Header
                VStack(spacing: 8) {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 40))
                        .foregroundColor(.accentColor)
                    
                    Text("Move Page")
                        .font(.title2)
                        .fontWeight(.semibold)
                    
                    Text("Move '\(blueprint.displayName)' to a different phase")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 20)
                
                // Current phase info
                if let currentPhaseId = blueprint.phaseId,
                   let currentPhase = viewModel.phases.first(where: { $0.id == currentPhaseId }) {
                    VStack(spacing: 4) {
                        Text("Current Phase")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(currentPhase.name)
                            .font(.headline)
                            .foregroundColor(.primary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)
                } else {
                    VStack(spacing: 4) {
                        Text("Current Phase")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text("Unassigned")
                            .font(.headline)
                            .foregroundColor(.primary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)
                }
                
                // Phase selection
                VStack(alignment: .leading, spacing: 12) {
                    Text("Select Destination Phase")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    ScrollView {
                        VStack(spacing: 8) {
                            // Option to move to unassigned
                            PhaseOptionRow(
                                title: "Unassigned",
                                subtitle: "Remove from any phase",
                                isSelected: selectedPhaseId == nil,
                                action: { selectedPhaseId = nil }
                            )
                            
                            // Available phases
                            ForEach(viewModel.phases) { phase in
                                PhaseOptionRow(
                                    title: phase.name,
                                    subtitle: phase.description ?? "No description",
                                    isSelected: selectedPhaseId == phase.id,
                                    action: { selectedPhaseId = phase.id }
                                )
                            }
                        }
                    }
                }
                
                Spacer()
                
                // Action buttons
                VStack(spacing: 12) {
                    Button(action: movePage) {
                        HStack {
                            if isMoving {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                    .scaleEffect(0.8)
                            } else {
                                Image(systemName: "arrow.up.arrow.down")
                                    .font(.title3)
                            }
                            
                            Text(isMoving ? "Moving..." : "Move Page")
                                .font(.headline)
                                .fontWeight(.semibold)
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(canMove ? Color.accentColor : Color.gray)
                        .cornerRadius(16)
                    }
                    .disabled(!canMove || isMoving)
                    
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 20)
            .navigationBarHidden(true)
        }
        .onAppear {
            // Initialize with current phase
            selectedPhaseId = blueprint.phaseId
        }
    }
    
    private var canMove: Bool {
        selectedPhaseId != blueprint.phaseId
    }
    
    private func movePage() {
        guard canMove else { return }
        
        isMoving = true
        
        Task {
            await viewModel.moveBlueprint(blueprint, to: selectedPhaseId)
            await MainActor.run {
                isMoving = false
                dismiss()
            }
        }
    }
}

struct PhaseOptionRow: View {
    let title: String
    let subtitle: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.accentColor)
                } else {
                    Image(systemName: "circle")
                        .font(.title2)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.accentColor.opacity(0.1) : Color(.secondarySystemBackground))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
                    )
            )
        }
        .buttonStyle(.plain)
    }
} 