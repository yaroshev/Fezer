import SwiftUI

struct TimeManagerView: View {
    let user: User
    @StateObject private var clockInOutManager = ClockInOutManager.shared
    
    private var isPremiumMember: Bool { user.isPremiumMember }

    var body: some View {
        NavigationStack {
            ZStack {
                ScrollView {
                    VStack(spacing: 16) {
                        header

                        statusCard

                        calendarPlaceholder

                        Spacer(minLength: 80)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                }
                .disabled(isPremiumMember)

                if isPremiumMember {
                    SimpleComingSoonOverlay()
                        .transition(.opacity)
                        .ignoresSafeArea()
                }
            }
            .navigationTitle("Time")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink(destination: MyAvailabilityView(user: user)) {
                        HStack(spacing: 6) {
                            Image(systemName: "calendar")
                                .font(.system(size: 14, weight: .medium))
                            Text("Availability")
                                .font(.subheadline)
                                .fontWeight(.medium)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color(.tertiarySystemFill))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                        )
                        .foregroundStyle(Color.accentColor)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomBar
                    .background(Color(.systemBackground))
                    .disabled(isPremiumMember)
            }
            .sheet(isPresented: $clockInOutManager.showClockInFlow) {
                ClockInFlowView(user: user)
            }
            .sheet(isPresented: $clockInOutManager.showClockOutFlow) {
                ClockOutFlowView(user: user)
            }
            .sheet(isPresented: $clockInOutManager.showHistory) {
                HistoryView(user: user)
            }
        }
        .background(Color(.systemBackground))
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text("Manage Your Time")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
            Text("Clock in/out, view history, and manage your schedule")
                .font(.system(size: 14))
                .foregroundColor(.secondary)
        }
    }

    private var statusCard: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: clockInOutManager.isClockedIn ? "clock.fill" : "clock")
                    .foregroundColor(clockInOutManager.isClockedIn ? .green : .secondary)
                Text(clockInOutManager.isClockedIn ? "Currently Clocked In" : "Not Clocked In")
                    .font(.headline)
                Spacer()
            }
            .padding(.bottom, 4)

            if clockInOutManager.isClockedIn, let start = clockInOutManager.clockInTime {
                HStack {
                    Text("Elapsed: ")
                        .foregroundColor(.secondary)
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(elapsedString(since: start, now: context.date))
                            .font(.system(size: 16, weight: .semibold))
                            .monospacedDigit()
                            .foregroundColor(.primary)
                    }
                    Spacer()
                }
            } else {
                HStack {
                    Text("You can clock in when you're ready to work.")
                        .foregroundColor(.secondary)
                    Spacer()
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.systemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.05), radius: 3, x: 0, y: 1)
    }

    private var calendarPlaceholder: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Calendar Events")
                    .font(.headline)
                Spacer()
            }
            .padding(.bottom, 4)

            VStack(spacing: 8) {
                HStack {
                    Image(systemName: "calendar")
                        .foregroundColor(.blue)
                    Text("Your upcoming shifts and events will appear here.")
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Button(action: {
                if clockInOutManager.isClockedIn {
                    clockInOutManager.startClockOutProcess()
                } else {
                    clockInOutManager.startClockInProcess()
                }
            }) {
                Text(clockInOutManager.isClockedIn ? "Clock Out" : "Clock In")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(clockInOutManager.isClockedIn ? .red : .green)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(Color.white)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(clockInOutManager.isClockedIn ? Color.red : Color.green, lineWidth: 3)
                    )
                    .cornerRadius(16)
                    .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
            }
            .buttonStyle(.plain)

            Button(action: { clockInOutManager.showHistory = true }) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(.blue)
                    .frame(width: 54, height: 54)
                    .background(Color.white)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.blue, lineWidth: 3)
                    )
                    .cornerRadius(16)
                    .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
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


// MARK: - Simple Overlay
private struct SimpleComingSoonOverlay: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.65)
            VStack(spacing: 14) {
                Image(systemName: "clock.badge.exclamationmark.fill")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundColor(.white)
                Text("Coming Soon")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Button {
                    NotificationCenter.default.post(name: NotificationNames.switchToHomeTab, object: nil)
                } label: {
                    Text("Return to Home")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(Color.white)
                        .cornerRadius(12)
                }
            }
            .padding(24)
        }
    }
}

// MARK: - Temporary premium gate
private extension User {
    var isPremiumMember: Bool {
        true
    }
}

