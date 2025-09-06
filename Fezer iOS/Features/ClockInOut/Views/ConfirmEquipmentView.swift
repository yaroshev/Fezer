import SwiftUI

struct ConfirmEquipmentView: View {
    @Binding var isEquipped: Bool
    let onComplete: () -> Void
    
    @State private var selectedItems: Set<String> = []
    
    private let safetyItems = [
        EquipmentItem(id: "helmet", name: "Safety Helmet", icon: "figure.wrestling", isRequired: true),
        EquipmentItem(id: "vest", name: "Safety Vest", icon: "figure.cooldown", isRequired: true),
        EquipmentItem(id: "boots", name: "Safety Boots", icon: "figure.walk", isRequired: true),
        EquipmentItem(id: "gloves", name: "Safety Gloves", icon: "hand.raised", isRequired: false),
        EquipmentItem(id: "glasses", name: "Safety Glasses", icon: "eyeglasses", isRequired: false),
        EquipmentItem(id: "tools", name: "Required Tools", icon: "wrench.adjustable", isRequired: true)
    ]
    
    var body: some View {
        VStack(spacing: 20) {
            // Header
            VStack(spacing: 8) {
                Text("Safety Check")
                    .font(.title)
                    .fontWeight(.bold)
                
                Text("Confirm you have all required safety equipment")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 20)
            
            // Equipment Checklist
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(safetyItems) { item in
                        EquipmentRow(
                            item: item,
                            isSelected: selectedItems.contains(item.id),
                            onToggle: {
                                if selectedItems.contains(item.id) {
                                    selectedItems.remove(item.id)
                                } else {
                                    selectedItems.insert(item.id)
                                }
                                updateEquippedStatus()
                            }
                        )
                    }
                }
                .padding(.horizontal, 20)
            }
            
            // Warning for required items
            if !allRequiredItemsSelected {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text("All items marked with * are required")
                        .font(.caption)
                        .foregroundColor(.orange)
                }
                .padding(.horizontal, 20)
            }
            
            // Complete Button
            Button(action: onComplete) {
                Text("Start Work")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(allRequiredItemsSelected ? Color.green : Color.gray)
                    .cornerRadius(16)
            }
            .disabled(!allRequiredItemsSelected)
            .padding(.horizontal, 20)
            .padding(.bottom, 30)
        }
        .onAppear {
            updateEquippedStatus()
        }
    }
    
    private var allRequiredItemsSelected: Bool {
        let requiredItems = safetyItems.filter { $0.isRequired }.map { $0.id }
        return requiredItems.allSatisfy { selectedItems.contains($0) }
    }
    
    private func updateEquippedStatus() {
        isEquipped = allRequiredItemsSelected
    }
}

struct EquipmentItem: Identifiable {
    let id: String
    let name: String
    let icon: String
    let isRequired: Bool
}

struct EquipmentRow: View {
    let item: EquipmentItem
    let isSelected: Bool
    let onToggle: () -> Void
    
    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 16) {
                // Equipment Icon
                Image(systemName: item.icon)
                    .font(.title2)
                    .foregroundColor(isSelected ? .white : .blue)
                    .frame(width: 45, height: 45)
                    .background(
                        Circle()
                            .fill(isSelected ? Color.green : Color.blue.opacity(0.1))
                    )
                
                // Equipment Info
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(item.name)
                            .font(.headline)
                            .foregroundColor(isSelected ? .white : .primary)
                        
                        if item.isRequired {
                            Text("*")
                                .font(.headline)
                                .foregroundColor(.red)
                        }
                    }
                    
                    Text(item.isRequired ? "Required" : "Optional")
                        .font(.caption)
                        .foregroundColor(isSelected ? .white.opacity(0.8) : .secondary)
                }
                
                Spacer()
                
                // Selection Indicator
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundColor(isSelected ? .white : .gray)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.green : Color(.secondarySystemBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.green : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct ConfirmEquipmentView_Previews: PreviewProvider {
    static var previews: some View {
        ConfirmEquipmentView(isEquipped: .constant(false)) { }
    }
} 