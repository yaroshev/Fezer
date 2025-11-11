import SwiftUI

struct ClockInFABChip: View {
    @ObservedObject var clockInOutManager: ClockInOutManager
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                pillView
                Image(systemName: "clock")
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(clockIconBackgroundColor)
                    .clipShape(Circle())
            }
            .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }

    private var pillView: some View {
        Group {
            if clockInOutManager.isClockedIn, let clockIn = clockInOutManager.clockInTime {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(elapsedString(since: clockIn, now: context.date))
                        .font(.system(size: 15, weight: .semibold, design: .default))
                        .monospacedDigit()
                        .foregroundColor(.white)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .background(Capsule().fill(Color.green))
                }
            } else {
                Text("Clock In")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(Capsule().fill(Color.black.opacity(0.7)))
            }
        }
    }

    private var clockIconBackgroundColor: Color {
        clockInOutManager.isClockedIn ? .red : .green
    }

    private func elapsedString(since start: Date, now: Date) -> String {
        let interval = max(0, Int(now.timeIntervalSince(start)))
        let hours = interval / 3600
        let minutes = (interval % 3600) / 60
        let seconds = interval % 60
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
}


