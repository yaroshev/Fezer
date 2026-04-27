import SwiftUI

struct DayDetailCardView: View {
    @Binding var availability: Availability
    let onUpdate: (Availability) -> Void
    
    init(availability: Binding<Availability>, onUpdate: @escaping (Availability) -> Void) {
        _availability = availability
        self.onUpdate = onUpdate
    }
    
    @State private var showStartPicker = false
    @State private var showEndPicker = false
    @State private var showOTPicker = false
    
    var body: some View {
        VStack(spacing: 16) {
            // Header
            Text("\(availability.dayName) • \(availability.displayDate)")
                .font(.headline)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
            
            // Inline toggles
            HStack(spacing: 24) {
                toggleRow(title: "Available", isOn: $availability.isAvailable, tint: .green)
                    .frame(maxWidth: .infinity, alignment: .leading)
                toggleRow(title: "Overtime", isOn: $availability.overtime, tint: .orange)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .disabled(!availability.isAvailable) // Overtime only if available
            }
            
            // Time selectors
            HStack(spacing: 12) {
                timeButton(title: "Start", time: availability.startTime ?? defaultStart) {
                    showStartPicker.toggle()
                }
                .sheet(isPresented: $showStartPicker) {
                    TimePickerView(title: "Start Time", time: availability.startTime ?? defaultStart) { new in
                        availability.startTime = new
                        propagate()
                    }.presentationDetents([.fraction(0.35)])
                }
                
                timeButton(title: "End", time: availability.endTime ?? defaultEnd) {
                    showEndPicker.toggle()
                }
                .sheet(isPresented: $showEndPicker) {
                    TimePickerView(title: "End Time", time: availability.endTime ?? defaultEnd) { new in
                        availability.endTime = new
                        propagate()
                    }.presentationDetents([.fraction(0.35)])
                }
            }
            .padding(.top, 4)
            .disabled(!availability.isAvailable)
            
            // Till time (only visible & enabled when overtime)
            timeButton(title: "Till", time: availability.endTime ?? defaultEnd) {
                showOTPicker.toggle()
            }
            .opacity(availability.overtime ? 1 : 0)
            .disabled(!availability.overtime || !availability.isAvailable)
        }
        .opacity(availability.isAvailable ? 1 : 0.35)
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.systemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.primary.opacity(0.05), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.05), radius: 3, x: 0, y: 1)
        .onChange(of: availability.isAvailable) { _, _ in propagate() }
    }
    
    private func propagate() {
        onUpdate(availability)
    }
    
    private var defaultStart: Date {
        Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: availability.date) ?? availability.date
    }
    private var defaultEnd: Date {
        Calendar.current.date(bySettingHour: 17, minute: 0, second: 0, of: availability.date) ?? availability.date
    }
    
    @ViewBuilder
    private func timeButton(title: String, time: Date, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(title)
                    .font(.caption).foregroundColor(.secondary)
                Text(timeString(time))
                    .font(.body).fontWeight(.semibold).foregroundColor(.primary)
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.green.opacity(0.12))
            )
        }
        .buttonStyle(.plain)
    }
    
    private func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.timeStyle = .short
        return f.string(from: date)
    }
    
    // MARK: - Helper toggle row
    @ViewBuilder
    private func toggleRow(title: String, isOn: Binding<Bool>, tint: Color) -> some View {
        HStack {
            Text(title)
                .font(.subheadline).fontWeight(.medium)
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(SwitchToggleStyle(tint: tint))
        }
    }
}

private struct TimePickerView: View {
    let title: String
    @State var time: Date
    let onSave: (Date) -> Void
    @Environment(\.dismiss) var dismiss
    var body: some View {
        NavigationView {
            VStack {
                DatePicker("", selection: $time, displayedComponents: .hourAndMinute)
                    .datePickerStyle(WheelDatePickerStyle())
                    .labelsHidden()
                    .frame(maxHeight: 300)
                Spacer()
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onSave(time)
                        dismiss()
                    }
                }
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: { dismiss() }) }
            }
        }
    }
} 