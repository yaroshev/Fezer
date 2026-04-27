import SwiftUI

/// Home action proposal card.
///
/// Surfaces an `AIProposalCard` above the floating composer with field highlighting,
/// side-effects, and approve / reject / tweak controls. The AI is the one that
/// structures the action; the user only validates or refines before Fezer commits
/// anything to the database.
struct HomeActionProposalCard: View {
    let proposal: AIProposalCard
    let isBusy: Bool
    let errorMessage: String?
    /// Resolved user for the `Assign to` field so the card renders a real avatar + name instead of the raw email/string.
    var assignee: User? = nil

    let onApprove: () -> Void
    let onReject: () -> Void
    let onTweak: () -> Void
    /// Tap-to-edit on any field. Host presents a sheet/alert to overwrite the value.
    var onEditField: ((AIProposalField) -> Void)? = nil
    /// When `true`, only the **pills** row is shown (no title, fields, or approve / reject) — e.g. home asks user to drive the rest from the bar.
    var pillsOnly: Bool = false
    /// Inline chat previews reuse the card without making old proposals actionable.
    var showsControls: Bool = true

    @ViewBuilder
    var body: some View {
        if pillsOnly {
            if !proposal.pills.isEmpty {
                pillRow
            }
        } else {
            fullCardContent
        }
    }

    private var fullCardContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .vertical) {
                proposalBody

                ScrollView(.vertical, showsIndicators: false) {
                    proposalBody
                }
                .frame(maxHeight: 280)
            }

            if showsControls {
                controlRow
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(borderColor, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.18), radius: 18, x: 0, y: 10)
    }

    // MARK: - Sections

    private var proposalBody: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !proposal.pills.isEmpty {
                pillRow
            }
            header
            if !proposal.fields.isEmpty {
                fieldList
            }
            if !proposal.missingRequired.isEmpty {
                missingRequiredBanner
            }
            if !proposal.sideEffects.isEmpty {
                sideEffectsList
            }
            if let errorMessage, !errorMessage.isEmpty {
                errorBanner(errorMessage)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var pillRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(proposal.pills, id: \.self) { pill in
                    Text(pill)
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(0.4)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color(.tertiarySystemFill)))
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: proposalIcon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(tintColor)
                .frame(width: 38, height: 38)
                .background(
                    tintColor.opacity(0.14),
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(proposal.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(proposal.summary)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var fieldList: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(proposal.fields, id: \.label) { field in
                fieldRow(field)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.tertiarySystemBackground))
        )
    }

    @ViewBuilder
    private func fieldRow(_ field: AIProposalField) -> some View {
        let isInferred = proposal.inferredFields.contains(field.label)
        let isMissing = proposal.missingRequired.contains(field.label) && field.value.trimmingCharacters(in: .whitespaces).isEmpty
        let accent: Color = isMissing ? .red : (isInferred ? .orange : .secondary)

        Button {
            onEditField?(field)
        } label: {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(field.label.uppercased())
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.5)
                            .foregroundStyle(accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        if isInferred {
                            Label("Inferred", systemImage: "sparkles")
                                .labelStyle(.iconOnly)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.orange)
                        }
                        if isMissing {
                            Label("Required", systemImage: "exclamationmark.circle.fill")
                                .labelStyle(.iconOnly)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.red)
                        }
                    }
                    fieldValueView(for: field)
                }
                Spacer(minLength: 0)
                if onEditField != nil {
                    Image(systemName: "pencil")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .contentShape(Rectangle())
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .disabled(onEditField == nil)
    }

    /// Assign-to rows get the resolved user's avatar + name when we have one; everything else is plain text.
    @ViewBuilder
    private func fieldValueView(for field: AIProposalField) -> some View {
        if field.label == "Assign to", let user = assignee {
            HStack(spacing: 8) {
                AsyncImageView(
                    url: user.fullAvatarUrl,
                    size: 22,
                    cornerRadius: 11,
                    initials: AvatarInitials.fromDisplayName(user.displayName)
                )
                VStack(alignment: .leading, spacing: 0) {
                    Text(user.displayName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(user.email)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        } else if field.label == "Assign to" && !field.value.isEmpty {
            // We have a string but no resolved user yet — show the raw value and flag ambiguity with a subtle icon.
            HStack(spacing: 6) {
                Image(systemName: "person.crop.circle.badge.questionmark")
                    .font(.system(size: 13))
                    .foregroundStyle(.orange)
                Text(field.value)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            Text(field.value.isEmpty ? "—" : field.value)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(field.value.isEmpty ? .tertiary : .primary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var missingRequiredBanner: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
            Text("Needs \(proposal.missingRequired.joined(separator: ", ")) before this can run.")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.red.opacity(0.1))
        )
    }

    private var sideEffectsList: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("SIDE EFFECTS")
                .font(.system(size: 10, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(.secondary)
            ForEach(proposal.sideEffects, id: \.self) { effect in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "arrow.turn.down.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.tertiary)
                    Text(effect)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "xmark.octagon.fill")
                .foregroundStyle(.red)
            Text(message)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.red.opacity(0.1))
        )
    }

    private var controlRow: some View {
        HStack(spacing: 8) {
            Button(action: onReject) {
                Text("Reject")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(Color.red.opacity(0.08))
                    )
            }
            .buttonStyle(.plain)
            .disabled(isBusy)

            Button(action: onTweak) {
                Text("Tweak")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(Color(.tertiarySystemFill))
                    )
            }
            .buttonStyle(.plain)
            .disabled(isBusy)

            Button(action: onApprove) {
                Group {
                    if isBusy {
                        ProgressView()
                            .controlSize(.regular)
                            .tint(.white)
                    } else {
                        Text(proposal.approvalLabel)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(approveFill)
                )
            }
            .buttonStyle(.plain)
            .disabled(isBusy || !proposal.isApprovable)
        }
    }

    // MARK: - Styling

    private var borderColor: Color {
        if proposal.status == .failed { return .red.opacity(0.5) }
        if !proposal.missingRequired.isEmpty { return .red.opacity(0.35) }
        if !proposal.inferredFields.isEmpty { return .orange.opacity(0.3) }
        return Color.primary.opacity(0.08)
    }

    private var approveFill: LinearGradient {
        let base: Color = proposal.isApprovable ? tintColor : Color.secondary.opacity(0.4)
        return LinearGradient(
            colors: [base, base.opacity(0.82)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var tintColor: Color {
        switch proposal.kind {
        case "deleteTask":   return .red
        case "completeTask": return .green
        case "assignTask":   return .orange
        case "createNote":   return .indigo
        case "createCompany", "updateCompany": return .teal
        case "createProject": return .purple
        default:             return .blue
        }
    }

    private var proposalIcon: String {
        switch proposal.kind {
        case "createTask":    return "checklist"
        case "createProject": return "building.2.fill"
        case "assignTask":    return "person.crop.circle.badge.plus"
        case "updateTask":    return "arrow.triangle.2.circlepath"
        case "deleteTask":    return "trash.fill"
        case "completeTask":  return "checkmark.circle.fill"
        case "createNote":    return "note.text"
        case "createCompany": return "building.2"
        case "updateCompany": return "building.2.crop.circle"
        default:              return "sparkles"
        }
    }
}

/// Inline single-field editor. Lets the user overwrite what the AI inferred (e.g. correct the assignee,
/// add a location) without re-prompting. Saves back into the pending proposal + appends an `.edit` audit version.
struct ProposalFieldEditSheet: View {
    let label: String
    @Binding var draft: String
    var onSave: () -> Void
    var onCancel: () -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Edit \(label)")
                    .font(.system(size: 16, weight: .semibold))
                Spacer()
                Button("Cancel", action: onCancel)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            TextField(label, text: $draft, axis: .vertical)
                .font(.system(size: 16))
                .textFieldStyle(.roundedBorder)
                .focused($isFocused)
                .lineLimit(1...6)
                .submitLabel(.done)
                .onSubmit { onSave() }

            Button(action: onSave) {
                Text("Save")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.accentColor)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .onAppear { isFocused = true }
    }
}

/// Compact post-approval banner (replaces the full card briefly after approve/reject for a calm confirmation).
struct HomeActionProposalCompletedBanner: View {
    let proposal: AIProposalCard
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(tint, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(headline)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(proposal.title)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(Color(.tertiarySystemFill), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.12), radius: 10, x: 0, y: 6)
    }

    private var icon: String {
        switch proposal.status {
        case .approved:  return "checkmark"
        case .rejected:  return "xmark"
        case .failed:    return "exclamationmark"
        default:         return "ellipsis"
        }
    }

    private var tint: Color {
        switch proposal.status {
        case .approved:  return .green
        case .rejected:  return .secondary
        case .failed:    return .red
        default:         return .blue
        }
    }

    private var headline: String {
        switch proposal.status {
        case .approved:  return "Done"
        case .rejected:  return "Rejected"
        case .failed:    return "Didn't run"
        default:         return "Update"
        }
    }
}
