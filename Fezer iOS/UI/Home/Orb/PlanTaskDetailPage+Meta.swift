import SwiftUI

extension PlanTaskDetailPage {
    // MARK: - Status

    var planStatusRow: some View {
        HStack(alignment: .center, spacing: 10) {
            statusBadge
            Spacer(minLength: 0)
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                withAnimation(Self.planMetaDrawerAnimation) {
                    showPlanMetaDrawer.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 13, weight: .semibold))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .rotationEffect(.degrees(showPlanMetaDrawer ? 180 : 0))
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.06), in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(Color.primary.opacity(showPlanMetaDrawer ? 0.16 : 0.1), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(showPlanMetaDrawer ? "Hide task info" : "Task info")
            .accessibilityHint("Where, what, who, schedule, and task actions. Opens below this button.")
        }
    }

    var statusBadge: some View {
        let p = planDetailStatusPresentation
        return HStack(spacing: 6) {
            Image(systemName: p.icon)
                .font(.system(size: 12, weight: .semibold))
            Text(p.label)
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundStyle(p.color)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(p.color.opacity(0.12), in: Capsule())
    }

    /// Plan header badge — see ``HomePlanTaskStatusBadge`` (Ready / Active / Paused / Done / Waiting for review / Cancelled).
    var planDetailStatusPresentation: (label: String, icon: String, color: Color) {
        HomePlanTaskStatusBadge.presentation(
            task: task,
            events: timelineEvents,
            currentUserId: authManager.currentUser?.id
        )
    }

    // MARK: - Plan meta drawer

    func dismissPlanMetaDrawerThen(_ work: @escaping () -> Void) {
        withAnimation(Self.planMetaDrawerAnimation) {
            showPlanMetaDrawer = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            work()
        }
    }

    var showDeleteInMetaDrawer: Bool {
        isPlanTaskCreator && task.taskStatus != .pendingCompletionReview
    }

    var showPlanMetaDrawerDangerSection: Bool {
        showDeleteInMetaDrawer || canLeavePlanTask
    }

    /// In-place expansion directly below the status row — **Where / What / Who** and **date** rows match the original plan layout.
    var planMetaInlineExpansion: some View {
        VStack(alignment: .leading, spacing: 14) {
            whoWhatWhereButtonRow(dismissInlineMetaFirst: true)
            dateRow

            if showPlanMetaDrawerDangerSection {
                planSectionSeparator
                planMetaDrawerDangerActions
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    var planMetaDrawerDangerActions: some View {
        VStack(spacing: 10) {
            if showDeleteInMetaDrawer {
                Button {
                    withAnimation(Self.planMetaDrawerAnimation) {
                        showPlanMetaDrawer = false
                    }
                    showPlanDeleteConfirm = true
                } label: {
                    Text("Delete task")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.red.opacity(0.9))
                        .frame(maxWidth: .infinity)
                        .frame(height: Self.planActionButtonHeight)
                        .background(
                            RoundedRectangle(cornerRadius: Self.planActionCornerRadius, style: .continuous)
                                .fill(Color.red.opacity(colorScheme == .dark ? 0.14 : 0.08))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: Self.planActionCornerRadius, style: .continuous)
                                .strokeBorder(Color.red.opacity(0.18), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .disabled(planParticipantActionBusy)
                .accessibilityLabel("Delete task")
            }
            if canLeavePlanTask {
                Button {
                    withAnimation(Self.planMetaDrawerAnimation) {
                        showPlanMetaDrawer = false
                    }
                    planLeaveEndSessionVM.loadSessionState(for: task.id, timeline: timelineEvents)
                    planLeaveEndSessionVM.loadEndRequirements(for: task.id)
                    if taskWorkSession.isLocalWorkSessionActive(for: task.id, currentUserId: authManager.currentUser?.id) {
                        showPlanEndSessionBeforeLeave = true
                    } else {
                        showPlanLeaveConfirm = true
                    }
                } label: {
                    Text("Leave task")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.red.opacity(0.9))
                        .frame(maxWidth: .infinity)
                        .frame(height: Self.planActionButtonHeight)
                        .background(
                            RoundedRectangle(cornerRadius: Self.planActionCornerRadius, style: .continuous)
                                .fill(Color.red.opacity(colorScheme == .dark ? 0.14 : 0.08))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: Self.planActionCornerRadius, style: .continuous)
                                .strokeBorder(Color.red.opacity(0.18), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .disabled(planParticipantActionBusy)
                .accessibilityLabel("Leave task")
            }
        }
    }

    // MARK: - Date row

    var firstWorkSessionStartEvent: Evt? {
        timelineEvents
            .filter { $0.isWorkSessionStartComment }
            .min(by: { $0.occurredAt < $1.occurredAt })
    }

    var sessionPairRows: [PlanWorkSessionActivityBuilder.Row] {
        PlanWorkSessionActivityBuilder.rows(from: timelineEvents)
    }

    var endCardShowsEndedState: Bool {
        let rows = sessionPairRows
        guard !rows.isEmpty else { return false }
        let anyOpen = rows.contains { $0.end == nil }
        let anyClosed = rows.contains { $0.end != nil }
        return anyClosed && !anyOpen
    }

    var lastClosedSessionEndInfo: (date: Date, actorId: UUID?)? {
        guard endCardShowsEndedState else { return nil }
        let ends = sessionPairRows.compactMap { row -> (Date, UUID?)? in
            guard let end = row.end else { return nil }
            return (end.occurredAt, end.actorId)
        }
        return ends.max(by: { $0.0 < $1.0 })
    }

    var showPlanStartCard: Bool {
        task.startDate != nil || firstWorkSessionStartEvent != nil
    }

    var showPlanEndCard: Bool {
        task.dueDate != nil || endCardShowsEndedState
    }

    @ViewBuilder
    var dateRow: some View {
        let schedStart = task.startDate
        let schedEnd = task.dueDate
        if showPlanStartCard, showPlanEndCard {
            HStack(alignment: .top, spacing: 10) {
                planStartTimelineCard(scheduled: schedStart)
                    .frame(maxWidth: .infinity, alignment: .center)
                planEndTimelineCard(scheduled: schedEnd)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        } else if showPlanStartCard {
            planStartTimelineCard(scheduled: schedStart)
                .frame(maxWidth: .infinity, alignment: .center)
        } else if showPlanEndCard {
            planEndTimelineCard(scheduled: schedEnd)
                .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    var planLiveGreen: Color { Color(hex: "22C55E") }

    @ViewBuilder
    func planStartTimelineCard(scheduled: Date?) -> some View {
        let live = firstWorkSessionStartEvent != nil
        let accent = live ? planLiveGreen : Color.orange
        let icon = live ? "play.circle.fill" : "play.circle"
        let title = live ? "Started" : "Expected start"
        let display = firstWorkSessionStartEvent?.occurredAt ?? scheduled ?? Date()
        planTimelineMetricCard(
            icon: icon,
            title: title,
            accent: accent,
            displayDate: display,
            actorUserId: live ? firstWorkSessionStartEvent?.actorId : nil
        )
    }

    @ViewBuilder
    func planEndTimelineCard(scheduled: Date?) -> some View {
        let ended = endCardShowsEndedState
        let accent = ended ? planLiveGreen : Color.purple
        let icon = ended ? "flag.fill" : "flag"
        let title = ended ? "Ended" : "Expected end"
        let display: Date = {
            if ended { return lastClosedSessionEndInfo?.date ?? scheduled ?? Date() }
            return scheduled ?? Date()
        }()
        planTimelineMetricCard(
            icon: icon,
            title: title,
            accent: accent,
            displayDate: display,
            actorUserId: ended ? lastClosedSessionEndInfo?.actorId : nil
        )
    }

    @ViewBuilder
    func planTimelineMetricCard(
        icon: String,
        title: String,
        accent: Color,
        displayDate: Date,
        actorUserId: UUID?
    ) -> some View {
        let actorSize = planTimelineMetricActorSize
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(accent)
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.55)
                    .foregroundStyle(accent)
            }
            HStack(alignment: .bottom, spacing: 8) {
                if actorUserId != nil {
                    Color.clear.frame(width: actorSize, height: actorSize)
                }
                VStack(spacing: 6) {
                    Text(Self.planExactDateFormatter.string(from: displayDate))
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(expectedDateValueColor)
                        .multilineTextAlignment(.center)
                    Text(Self.planExactTimeFormatter.string(from: displayDate))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(expectedDateValueColor.opacity(0.92))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                if let uid = actorUserId {
                    planActorChip(userId: uid)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 4)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(contextCardInactiveSurface)
        }
    }

    var planTimelineMetricActorSize: CGFloat { 24 }

    @ViewBuilder
    func planActorChip(userId: UUID) -> some View {
        let size = planTimelineMetricActorSize
        if let p = participantsVM.participants.first(where: { $0.userId == userId }) {
            ParticipantAvatarView(participant: p, size: size)
        } else {
            let name = historyActorDisplayName(userId)
            personDisk(
                url: nil,
                initials: AvatarInitials.fromDisplayName(name),
                accent: planLiveGreen,
                size: size
            )
        }
    }

    var expectedDateValueColor: Color {
        colorScheme == .dark
            ? Color.primary.opacity(0.72)
            : Color.primary.opacity(0.55)
    }

    static let planExactDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale.current
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    static let planExactTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale.current
        f.dateStyle = .none
        f.timeStyle = .short
        return f
    }()

    // MARK: - Context cards

    func whoWhatWhereButtonRow(dismissInlineMetaFirst: Bool) -> some View {
        HStack(spacing: 10) {
            contextCard(
                isActive: whereExpanded,
                title: "Where",
                accent: .orange
            ) {
                whereContextPreview
            } action: {
                let open: () -> Void = {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.88)) {
                        whoExpanded = false
                        whatExpanded = false
                        whereExpanded = true
                    }
                }
                if dismissInlineMetaFirst {
                    dismissPlanMetaDrawerThen(open)
                } else {
                    open()
                }
            }
            contextCard(
                isActive: whatExpanded,
                title: "What",
                accent: .blue
            ) {
                whatContextPreview
            } action: {
                let open: () -> Void = {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.88)) {
                        whoExpanded = false
                        whereExpanded = false
                        whatExpanded = true
                    }
                }
                if dismissInlineMetaFirst {
                    dismissPlanMetaDrawerThen(open)
                } else {
                    open()
                }
            }
            contextCard(
                isActive: whoExpanded,
                title: "Who",
                accent: .purple
            ) {
                whoContextPreview
            } action: {
                let open: () -> Void = {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.88)) {
                        whatExpanded = false
                        whereExpanded = false
                        whoExpanded = true
                    }
                }
                if dismissInlineMetaFirst {
                    dismissPlanMetaDrawerThen(open)
                } else {
                    open()
                }
            }
        }
    }

    var contextCardInactiveSurface: Color {
        colorScheme == .dark
            ? Color(.secondarySystemGroupedBackground)
            : Color(.tertiarySystemGroupedBackground)
    }

    func contextCardActiveFill(accent: Color) -> Color {
        accent.opacity(colorScheme == .dark ? 0.14 : 0.08)
    }

    func contextCard<P: View>(
        isActive: Bool,
        title: String,
        accent: Color,
        @ViewBuilder preview: () -> P,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.55)
                    .foregroundStyle(contextCardTitleColor(isActive: isActive, accent: accent))
                preview()
                    .frame(minHeight: 30, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 4)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isActive ? contextCardActiveFill(accent: accent) : contextCardInactiveSurface)
            }
        }
        .buttonStyle(.plain)
    }

    func contextCardTitleColor(isActive: Bool, accent: Color) -> Color {
        if isActive { return accent }
        return colorScheme == .dark
            ? Color.primary.opacity(0.78)
            : Color.secondary
    }

    // MARK: - Context previews

    @ViewBuilder
    var whoContextPreview: some View {
        let me = authManager.currentUser?.id
        if participantsVM.isLoading && participantsVM.participants.isEmpty {
            ProgressView()
                .scaleEffect(0.85)
        } else if !participantsVM.participants.isEmpty {
            whoPreviewFromParticipants(me: me)
        } else {
            whoPreviewFallback(me: me)
        }
    }

    @ViewBuilder
    func whoPreviewFromParticipants(me: UUID?) -> some View {
        let ordered = planParticipantPreviewOrder(participantsVM.participants)
        if ordered.count == 1, ordered[0].userId == me {
            justYouRow(avatarURL: ordered[0].avatarUrl, initialsSource: ordered[0].displayName)
        } else {
            participantAvatarPile(participants: ordered, accent: .purple)
        }
    }

    /// Matches full Who sheet ordering: creator first, assignee, then collaborators.
    func planParticipantPreviewOrder(_ parts: [TaskParticipant]) -> [TaskParticipant] {
        let owner = parts.filter { $0.role == .owner }
        let assignees: [TaskParticipant] = {
            guard let aid = task.assignedTo else { return [] }
            return parts.filter { $0.userId == aid && $0.role == .assignee }
        }()
        let rest = parts.filter { p in
            p.role != .owner && !(p.userId == task.assignedTo && p.role == .assignee)
        }
        .sorted {
            $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }
        return owner + assignees + rest
    }

    @ViewBuilder
    func whoPreviewFallback(me: UUID?) -> some View {
        let soloCreator = task.assignedTo == nil
            && task.teamId == nil
            && task.createdBy == me

        if soloCreator {
            let u = authManager.currentUser
            justYouRow(avatarURL: u?.fullAvatarUrl, initialsSource: u?.displayName ?? "You")
        } else if task.createdBy != nil && task.assignedTo == nil && task.teamId == nil {
            HStack(spacing: 8) {
                personDisk(
                    url: nil,
                    initials: AvatarInitials.fromDisplayName(task.creatorFullName ?? "?"),
                    accent: .purple,
                    size: 30
                )
                Text(task.creatorFullName ?? "Creator")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
            }
        } else if task.teamId != nil {
            HStack(spacing: 8) {
                Image(systemName: "person.3.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.purple)
                Text("Crew")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
            }
        } else if let assignee = task.assignedTo {
            if assignee == me {
                let u = authManager.currentUser
                justYouRow(avatarURL: u?.fullAvatarUrl, initialsSource: u?.displayName ?? "You")
            } else {
                HStack(spacing: 8) {
                    personDisk(url: nil, initials: AvatarInitials.fromDisplayName(task.assignedFullName ?? "?"), accent: .purple, size: 30)
                    Text(task.assignedFullName ?? "–")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
        } else {
            contextPreviewNA
        }
    }

    func participantAvatarPile(participants: [TaskParticipant], accent: Color) -> some View {
        let size: CGFloat = 26
        let show = Array(participants.prefix(3))
        let overflow = max(0, participants.count - 3)
        return HStack(spacing: 4) {
            HStack(spacing: -size * 0.28) {
                ForEach(Array(show.enumerated()), id: \.element.id) { idx, p in
                    ParticipantAvatarView(participant: p, size: size)
                        .overlay(
                            Circle()
                                .strokeBorder(Color(.systemBackground), lineWidth: 2)
                        )
                        .zIndex(Double(show.count - idx))
                }
            }
            if overflow > 0 {
                Text("+\(overflow)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    var whatContextPreview: some View {
        let tokens = materialTokens(from: task.materialsNeeded)
        if tokens.isEmpty {
            contextPreviewNA
        } else {
            tokenOverlapRow(tokens: tokens, accent: .blue)
        }
    }

    @ViewBuilder
    var whereContextPreview: some View {
        let tokens = locationTokens()
        if tokens.isEmpty {
            contextPreviewNA
        } else {
            tokenOverlapRow(tokens: tokens, accent: .orange)
        }
    }

    var contextPreviewNA: some View {
        Text("–")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
    }

    func justYouRow(avatarURL: String?, initialsSource: String) -> some View {
        HStack(spacing: 8) {
            personDisk(url: avatarURL, initials: AvatarInitials.fromDisplayName(initialsSource), accent: .purple, size: 30)
            Text("Just You")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.primary)
        }
    }

    func personDisk(url: String?, initials: String, accent: Color, size: CGFloat) -> some View {
        AsyncImageView(
            url: url,
            size: size,
            cornerRadius: size / 2,
            initials: initials,
            initialsTextColor: accent,
            initialsFill: AnyShapeStyle(accent.opacity(0.14))
        )
        .overlay(
            Circle()
                .strokeBorder(Color(.systemBackground), lineWidth: 2)
        )
    }

    func tokenOverlapRow(tokens: [String], accent: Color) -> some View {
        let size: CGFloat = 26
        let show = Array(tokens.prefix(3))
        let overflow = max(0, tokens.count - 3)
        return HStack(spacing: 4) {
            HStack(spacing: -size * 0.28) {
                ForEach(Array(show.enumerated()), id: \.offset) { idx, tok in
                    let ini = AvatarInitials.fromDisplayName(tok)
                    ZStack {
                        Circle()
                            .fill(accent.opacity(0.18))
                            .frame(width: size, height: size)
                        Text(ini)
                            .font(.system(size: min(size * 0.38, 13), weight: .bold, design: .rounded))
                            .foregroundStyle(accent)
                    }
                    .overlay(
                        Circle()
                            .strokeBorder(Color(.systemBackground), lineWidth: 2)
                    )
                    .zIndex(Double(show.count - idx))
                }
            }
            if overflow > 0 {
                Text("+\(overflow)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
            }
        }
    }

    func materialTokens(from raw: String?) -> [String] {
        guard let s = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return [] }
        return s
            .replacingOccurrences(of: "·", with: ",")
            .split { $0 == "," || $0 == ";" }
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    func locationTokens() -> [String] {
        if let path = task.locationPath?.trimmingCharacters(in: .whitespacesAndNewlines), !path.isEmpty {
            return path
                .replacingOccurrences(of: "·", with: ",")
                .split { $0 == "," || $0 == "/" }
                .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
        if let name = task.locationName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return [name]
        }
        return []
    }
}
