import SwiftUI

struct DayNumberCell: View {
    let date: Date
    let isInCurrentMonth: Bool
    let isSelected: Bool
    let isAvailable: Bool
    var onTap: () -> Void
    
    private var dayNumber: String {
        let d = Calendar.current.component(.day, from: date)
        return "\(d)"
    }
    
    var body: some View {
        Group {
            if isInCurrentMonth {
                Button(action: onTap) {
                    Text(dayNumber)
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 34, height: 34)
                        .foregroundColor(isAvailable ? .white : .primary)
                        .background(
                            Circle()
                                .fill(isAvailable ? Color.green : Color.clear)
                        )
                        .overlay(
                            Circle()
                                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
                        )
                }
                .buttonStyle(PlainButtonStyle())
            } else {
                Color.clear.frame(width: 34, height: 34)
            }
        }
        .contentShape(Rectangle())
    }
} 