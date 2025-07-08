import SwiftUI

struct AvailabilityProgressRow: View {
    let user: User
    let summary: String
    var body: some View {
        HStack {
            Text(user.displayName)
            Spacer()
            Text(summary)
                .font(.caption)
                .foregroundColor(.secondary)
            if summary != "14/14" {
                Button {
                    AvailabilityNotificationService.shared.scheduleBiWeeklyReminder()
                } label: {
                    Image(systemName: "bell")
                }
                .buttonStyle(.borderless)
            }
        }
    }
} 