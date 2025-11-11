import SwiftUI

struct HomeFABOverlayView: View {
    @ObservedObject var clockInOutManager: ClockInOutManager
    @Binding var isFabExpanded: Bool
    @Binding var isAssignmentExpanded: Bool
    let onShowLayers: () -> Void
    let onShowFilters: () -> Void

    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                VStack(alignment: .trailing, spacing: 12) {
                    if isFabExpanded {
                        ClockInFABChip(clockInOutManager: clockInOutManager) {
                            if clockInOutManager.isClockedIn {
                                clockInOutManager.startClockOutProcess()
                            } else {
                                clockInOutManager.startClockInProcess()
                            }
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.10), value: isFabExpanded)
                        Button(action: onShowLayers) {
                            labelChip(title: "Layers", systemImage: "square.stack.3d.up")
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.05), value: isFabExpanded)
                        Button(action: onShowFilters) {
                            labelChip(title: "Filter", systemImage: "line.3.horizontal.decrease.circle")
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(.spring(response: 0.28, dampingFraction: 0.85).delay(0.0), value: isFabExpanded)
                    }
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            let willOpen = !isFabExpanded
                            isFabExpanded.toggle()
                            if willOpen { isAssignmentExpanded = false }
                        }
                    }) {
                        Image(systemName: isFabExpanded ? "xmark" : "plus")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 56, height: 56)
                            .background(Color.blue)
                            .clipShape(Circle())
                            .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 6)
                    }
                    .accessibilityIdentifier("fabButton")
                }
                .padding(.trailing, 16)
                .padding(.bottom, 24)
            }
        }
    }

    private func labelChip(title: String, systemImage: String) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(
                    Capsule().fill(Color.black.opacity(0.7))
                )
            Image(systemName: systemImage)
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(Color.blue)
                .clipShape(Circle())
        }
        .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 4)
    }
}


