import SwiftUI

// MARK: - Section chrome (matches plan task / prototype density)

enum PlanTaskActionCardPalette {
    static let explain = Color(red: 0.35, green: 0.55, blue: 0.98)
    static let drawings = Color(hex: "22C55E")
    static let location = Color(red: 0.65, green: 0.45, blue: 0.98)
    static let photo = Color(red: 0.35, green: 0.55, blue: 0.98)
    static let voice = Color(red: 0.65, green: 0.45, blue: 0.98)
    static let note = Color(hex: "22C55E")
    static let progressCurrent = Color.orange
    static let progressDone = Color(hex: "22C55E")
}

struct PlanTaskActionSectionLabel: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .tracking(0.5)
            .textCase(.uppercase)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PlanTaskActionMiniCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(accent)
                VStack(spacing: 2) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)
                    Text(subtitle)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 4)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(rowFill)
            }
        }
        .buttonStyle(.plain)
    }

    private var rowFill: Color {
        Color(.secondarySystemGroupedBackground)
    }
}

struct PlanTaskActionThreeUpRow: View {
    let explain: () -> Void
    let drawings: () -> Void
    let location: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            PlanTaskActionMiniCard(
                icon: "bubble.left.and.bubble.right.fill",
                title: "Explain",
                subtitle: "the task",
                accent: PlanTaskActionCardPalette.explain,
                action: explain
            )
            PlanTaskActionMiniCard(
                icon: "doc.text.fill",
                title: "Drawings",
                subtitle: "& files",
                accent: PlanTaskActionCardPalette.drawings,
                action: drawings
            )
            PlanTaskActionMiniCard(
                icon: "mappin.and.ellipse",
                title: "Location",
                subtitle: "& floors",
                accent: PlanTaskActionCardPalette.location,
                action: location
            )
        }
    }
}

struct PlanTaskLogWorkThreeUpRow: View {
    let photo: () -> Void
    let voice: () -> Void
    let note: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            PlanTaskActionMiniCard(
                icon: "camera.fill",
                title: "Photo",
                subtitle: "Add",
                accent: PlanTaskActionCardPalette.photo,
                action: photo
            )
            PlanTaskActionMiniCard(
                icon: "mic.fill",
                title: "Voice",
                subtitle: "Record",
                accent: PlanTaskActionCardPalette.voice,
                action: voice
            )
            PlanTaskActionMiniCard(
                icon: "note.text",
                title: "Note",
                subtitle: "Write",
                accent: PlanTaskActionCardPalette.note,
                action: note
            )
        }
    }
}

// MARK: - Progress (real data only; no placeholder floors)

struct PlanTaskWorkStepVisual: Identifiable {
    let id: Int
    let label: String
    enum Kind { case done, current, upcoming }
    let kind: Kind
}

struct PlanTaskYourProgressCard: View {
    let focusLabel: String
    let statusLine: String
    let percent: Int
    let progress01: Double
    let steps: [PlanTaskWorkStepVisual]
    let hasDefinedSteps: Bool
    let onAdvanceStep: () -> Void
    let onViewSteps: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(focusLabel)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(PlanTaskActionCardPalette.progressDone)
                Spacer()
                Text(statusLine)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                Text("\(percent)%")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.18 : 0.1))
                        .frame(height: 5)
                    Capsule()
                        .fill(PlanTaskActionCardPalette.progressDone)
                        .frame(width: max(4, g.size.width * progress01), height: 5)
                }
            }
            .frame(height: 5)

            if hasDefinedSteps, !steps.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(steps) { step in
                            stepDisk(step)
                            if step.id != steps.last?.id {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onAdvanceStep()
            } label: {
                HStack {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 14, weight: .semibold))
                    Text(hasDefinedSteps ? "Complete current step" : "Bump progress +10%")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                }
                .foregroundStyle(tintGreen)
                .padding(.vertical, 8)
            }
            .buttonStyle(.plain)
            .disabled(!canAdvance)
            .opacity(canAdvance ? 1 : 0.4)

            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onViewSteps()
            } label: {
                HStack {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 14, weight: .semibold))
                    Text("View steps")
                        .font(.system(size: 14, weight: .semibold))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .foregroundStyle(.primary)
                .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08))
                    .frame(height: 1)
            }
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        }
    }

    private var canAdvance: Bool {
        if hasDefinedSteps {
            return steps.contains { $0.kind == .current }
        }
        return percent < 100
    }

    private var tintGreen: Color { PlanTaskActionCardPalette.progressDone }

    @ViewBuilder
    private func stepDisk(_ step: PlanTaskWorkStepVisual) -> some View {
        VStack(spacing: 4) {
            ZStack {
                switch step.kind {
                case .done:
                    Circle()
                        .fill(PlanTaskActionCardPalette.progressDone.opacity(0.2))
                        .frame(width: 36, height: 36)
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(PlanTaskActionCardPalette.progressDone)
                case .current:
                    Circle()
                        .strokeBorder(PlanTaskActionCardPalette.progressCurrent, lineWidth: 2)
                        .frame(width: 36, height: 36)
                    Text(step.label)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(PlanTaskActionCardPalette.progressCurrent)
                case .upcoming:
                    Circle()
                        .strokeBorder(Color.primary.opacity(0.2), lineWidth: 1)
                        .frame(width: 36, height: 36)
                    Text(step.label)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 40, height: 40)
            Text(caption(step))
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(captionColor(step))
        }
    }

    private func caption(_ step: PlanTaskWorkStepVisual) -> String {
        switch step.kind {
        case .done: return "Done"
        case .current: return "Current"
        case .upcoming:
            let upcoming = steps.filter { $0.kind == .upcoming }
            if let uIdx = upcoming.firstIndex(where: { $0.id == step.id }) {
                switch uIdx {
                case 0: return "Next"
                case 1: return "Then"
                default: return "Later"
                }
            }
            return "Next"
        }
    }

    private func captionColor(_ step: PlanTaskWorkStepVisual) -> Color {
        switch step.kind {
        case .done: return .secondary
        case .current: return PlanTaskActionCardPalette.progressCurrent
        case .upcoming: return .secondary
        }
    }
}
