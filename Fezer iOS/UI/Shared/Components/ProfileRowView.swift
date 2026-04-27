import SwiftUI
import UIKit

struct ProfileRowView: View {
    let icon: String
    let title: String
    let value: String
    let isEditing: Bool
    @Binding var editingValue: String
    var keyboard: UIKeyboardType = .default

    init(
        icon: String,
        title: String,
        value: String,
        isEditing: Bool,
        editingValue: Binding<String> = .constant(""),
        keyboard: UIKeyboardType = .default
    ) {
        self.icon = icon
        self.title = title
        self.value = value
        self.isEditing = isEditing
        self._editingValue = editingValue
        self.keyboard = keyboard
    }
    
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 22, alignment: .center)
            
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 100, alignment: .leading)
            
            if isEditing {
                TextField(title, text: $editingValue)
                    .textFieldStyle(.plain)
                    .font(.subheadline)
                    .multilineTextAlignment(.trailing)
                    .keyboardType(keyboard)
            } else {
                Text(value.isEmpty ? "—" : value)
                    .font(.subheadline)
                    .foregroundStyle(value.isEmpty ? .tertiary : .primary)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(minHeight: 44)
    }
}

struct ProfileDateRowView: View {
    let icon: String
    let title: String
    @Binding var date: Date?
    
    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 22, alignment: .center)
            
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 100, alignment: .leading)
            
            Spacer(minLength: 0)
            
            DatePicker("", selection: Binding(
                get: { date ?? Date() },
                set: { date = $0 }
            ), displayedComponents: .date)
            .datePickerStyle(.compact)
            .labelsHidden()
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(minHeight: 44)
    }
}

struct ProfileTextAreaRowView: View {
    let icon: String
    let title: String
    @Binding var text: String
    let isEditing: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            
            if isEditing {
                TextField("Add \(title.lowercased())...", text: $text, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.subheadline)
                    .lineLimit(3...6)
            } else {
                Text(text.isEmpty ? "—" : text)
                    .font(.subheadline)
                    .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }
} 