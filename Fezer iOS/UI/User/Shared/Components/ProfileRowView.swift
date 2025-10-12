import SwiftUI

struct ProfileRowView: View {
    let icon: String
    let title: String
    let value: String
    let isEditing: Bool
    @Binding var editingValue: String
    
    init(
        icon: String,
        title: String,
        value: String,
        isEditing: Bool,
        editingValue: Binding<String> = .constant("")
    ) {
        self.icon = icon
        self.title = title
        self.value = value
        self.isEditing = isEditing
        self._editingValue = editingValue
    }
    
    var body: some View {
        HStack(spacing: 12) {
            // Icon
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 20, height: 20)
            
            // Title
            Text(title)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .frame(width: 80, alignment: .leading)
            
            // Value or TextField
            if isEditing {
                TextField(title, text: $editingValue)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
            } else {
                Text(value.isEmpty ? "Not specified" : value)
                    .font(.subheadline)
                    .foregroundColor(value.isEmpty ? .secondary : .primary)
                Spacer()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
    }
}

struct ProfileDateRowView: View {
    let icon: String
    let title: String
    @Binding var date: Date?
    
    var body: some View {
        HStack(spacing: 12) {
            // Icon
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 20, height: 20)
            
            // Title
            Text(title)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .frame(width: 80, alignment: .leading)
            
            // Date Picker
            DatePicker(
                "",
                selection: Binding(
                    get: { date ?? Date() },
                    set: { date = $0 }
                ),
                displayedComponents: .date
            )
            .datePickerStyle(CompactDatePickerStyle())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
    }
}

struct ProfileTextAreaRowView: View {
    let icon: String
    let title: String
    @Binding var text: String
    let isEditing: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                // Icon
                Image(systemName: icon)
                    .foregroundColor(.blue)
                    .frame(width: 20, height: 20)
                
                // Title
                Text(title)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Spacer()
            }
            
            if isEditing {
                TextField("Enter \(title.lowercased())...", text: $text, axis: .vertical)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .lineLimit(3...6)
            } else {
                Text(text.isEmpty ? "Not specified" : text)
                    .font(.subheadline)
                    .foregroundColor(text.isEmpty ? .secondary : .primary)
                    .padding(.leading, 32)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
    }
} 