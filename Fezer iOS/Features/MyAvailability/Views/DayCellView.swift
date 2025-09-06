import SwiftUI

struct DayCellView: View {
    let availability: Availability
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        VStack(spacing: 4) {
            Text(availability.dayNumber)
                .font(.headline)
                .fontWeight(.semibold)
            Image(systemName: availability.isAvailable ? "checkmark.circle.fill" : "circle")
                .foregroundColor(availability.isAvailable ? .green : .gray)
                .font(.title3)
                .fontWeight(.medium)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, minHeight: 72)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(availability.isAvailable ? Color.green.opacity(0.12) : Color(.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 2.5)
        )
        .onTapGesture { onTap() }
    }

    private func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.timeStyle = .short
        return f.string(from: date)
    }
} 