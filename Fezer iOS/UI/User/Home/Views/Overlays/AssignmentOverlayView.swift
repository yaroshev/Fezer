import SwiftUI

struct AssignmentOverlayView: View {
    @Binding var isExpanded: Bool
    @Binding var activeAssignment: Assignment?
    let onNavigate: (String) -> Void
    let onViewTask: (UUID) -> Void
    let onOpenTasksList: () -> Void
    let onCreateTask: () -> Void
    let onOpenSummary: () -> Void

    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                assignmentToaster
                    .padding(.trailing, 84)
                    .padding(.bottom, 24)
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: isExpanded)
    }

    private var assignmentToaster: some View {
        let hasAssignment = activeAssignment != nil
        return Group {
            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 4) {
                            if let assignment = activeAssignment {
                                Text("Assigned: \(assignment.projectName)")
                                    .font(.system(size: 16, weight: .semibold))
                                Text(assignment.address)
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                                if let p = assignment.priority {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(colorForPriority(p))
                                            .frame(width: 6, height: 6)
                                        Text(p.displayName)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(colorForPriority(p))
                                            .padding(.vertical, 2)
                                            .padding(.horizontal, 8)
                                            .background(colorForPriority(p).opacity(0.12))
                                            .clipShape(Capsule())
                                    }
                                }
                                if let when = assignment.whenText, !when.isEmpty {
                                    Text(when)
                                        .font(.system(size: 13))
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                // Row of pill-style actions
                                HStack(spacing: 10) {
                                    PillActionButton(systemImage: "location.fill", title: "Navigate", tint: .blue, isFilled: true) {
                                        onNavigate(assignment.address)
                                    }
                                    if let taskId = assignment.taskId {
                                        PillActionButton(systemImage: "doc.text.magnifyingglass", title: "View", tint: .blue, isFilled: false) {
                                            onViewTask(taskId)
                                        }
                                    }
                                    PillActionButton(systemImage: "list.bullet", title: "Tasks", tint: .blue, isFilled: false) {
                                        onOpenTasksList()
                                    }
                                }
                                .padding(.top, 6)
                            } else {
                                Text("No assignments")
                                    .font(.system(size: 16, weight: .semibold))
                                Text("Tap to create a new assignment")
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                            }
                        }
                        Spacer(minLength: 8)
                        if activeAssignment == nil {
                            Button(action: { onCreateTask() }) {
                                Image(systemName: "plus.circle.fill")
                                    .font(.title2)
                                    .foregroundColor(.blue)
                            }
                            .buttonStyle(.plain)
                            Button(action: { onOpenTasksList() }) {
                                Label("Tasks", systemImage: "list.bullet")
                                    .labelStyle(.titleAndIcon)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    if let assignment = activeAssignment {
                        Divider()
                        Text(assignment.taskSummary)
                            .font(.system(size: 14))
                            .foregroundColor(.primary)
                            .lineLimit(3)
                            .onTapGesture { onOpenSummary() }
                    }
                }
                .padding(12)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: Color.black.opacity(0.12), radius: 10, x: 0, y: 6)
                .onTapGesture {
                    if activeAssignment == nil {
                        onCreateTask()
                    } else {
                        onOpenSummary()
                    }
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                HStack(spacing: 10) {
                    Image(systemName: hasAssignment ? "tray.full" : "tray")
                        .font(.system(size: 16, weight: .semibold))
                    if let assignment = activeAssignment {
                        Text("Assignment • \(assignment.projectName)")
                            .lineLimit(1)
                            .font(.system(size: 15, weight: .semibold))
                    } else {
                        Text("No assignments")
                            .font(.system(size: 15, weight: .semibold))
                    }
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
                .onTapGesture {
                    if var assignment = activeAssignment, assignment.isNew {
                        assignment.isNew = false
                        activeAssignment = assignment
                    }
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        isExpanded = true
                    }
                }
            }
        }
    }

    private func colorForPriority(_ p: FezerTaskPriority) -> Color {
        switch p {
        case .extreme: return .red
        case .urgent: return .red
        case .high: return .orange
        case .medium: return .blue
        case .low: return .green
        }
    }
}


