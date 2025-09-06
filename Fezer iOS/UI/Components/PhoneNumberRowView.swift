import SwiftUI

struct PhoneNumberRowView: View {
    let phoneNumber: PhoneNumber
    let isEditing: Bool
    let onDelete: () -> Void
    let onSetPrimary: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Phone Type Icon
            Image(systemName: phoneNumber.phoneType.iconName)
                .foregroundColor(.blue)
                .frame(width: 20, height: 20)
            
            // Phone Details
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(phoneNumber.formattedNumber)
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    if phoneNumber.isPrimary {
                        Text("PRIMARY")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.blue)
                            .cornerRadius(4)
                    }
                    
                    Spacer()
                }
                
                Text(phoneNumber.phoneType.displayName)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            // Action Buttons (when editing)
            if isEditing {
                HStack(spacing: 8) {
                    if !phoneNumber.isPrimary {
                        Button("Set Primary") {
                            onSetPrimary()
                        }
                        .font(.caption)
                        .foregroundColor(.blue)
                    }
                    
                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if isEditing {
                Button("Delete", role: .destructive) {
                    onDelete()
                }
                
                if !phoneNumber.isPrimary {
                    Button("Set Primary") {
                        onSetPrimary()
                    }
                    .tint(.blue)
                }
            }
        }
    }
}

struct AddPhoneNumberSheet: View {
    let userId: UUID
    let onComplete: (PhoneNumber) -> Void
    
    @StateObject private var phoneNumberService = PhoneNumberService.shared
    @Environment(\.dismiss) private var dismiss
    
    @State private var phoneNumber = ""
    @State private var phoneType: PhoneType = .mobile
    @State private var isPrimary = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    
    var body: some View {
        NavigationView {
            Form {
                Section("Phone Number Details") {
                    TextField("Phone Number", text: $phoneNumber)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                    
                    Picker("Type", selection: $phoneType) {
                        ForEach(PhoneType.allCases, id: \.self) { type in
                            HStack {
                                Image(systemName: type.iconName)
                                Text(type.displayName)
                            }
                            .tag(type)
                        }
                    }
                    
                    Toggle("Set as Primary", isOn: $isPrimary)
                }
                
                if let errorMessage = errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("Add Phone Number")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        Task { await savePhoneNumber() }
                    }
                    .disabled(phoneNumber.isEmpty || isLoading)
                }
            }
            .overlay {
                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.black.opacity(0.1))
                }
            }
        }
    }
    
    private func savePhoneNumber() async {
        guard phoneNumberService.validatePhoneNumber(phoneNumber) else {
            errorMessage = "Please enter a valid phone number"
            return
        }
        
        isLoading = true
        defer { isLoading = false }
        
        do {
            let newPhoneNumber = try await phoneNumberService.addPhoneNumber(
                userId: userId,
                phoneNumber: phoneNumber,
                phoneType: phoneType,
                isPrimary: isPrimary
            )
            
            await MainActor.run {
                onComplete(newPhoneNumber)
                dismiss()
            }
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
            }
        }
    }
} 