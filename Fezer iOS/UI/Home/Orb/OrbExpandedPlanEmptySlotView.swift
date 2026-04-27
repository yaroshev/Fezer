import SwiftUI

// MARK: - Steps

private enum PlanCreateStep: Int, CaseIterable {
    case intent = 0
    case structuredPreview = 1
    case planAction = 2
    case what = 3
    case whereStep = 4
    case who = 5
    case schedule = 6
    case needs = 7
    case review = 8

    var title: String {
        switch self {
        case .intent: return "What needs to happen?"
        case .structuredPreview: return "Your plan"
        case .planAction: return "Choose an action"
        case .what: return "What Is Involved?"
        case .whereStep: return "Where Is It Happening?"
        case .who: return "Who is Involved?"
        case .schedule: return "When should this happen?"
        case .needs: return "Details"
        case .review: return "Review"
        }
    }

    var tag: String {
        switch self {
        case .intent: return "Start"
        case .structuredPreview: return "Preview"
        case .planAction: return "Action plan"
        case .what: return "What"
        case .whereStep: return "Where"
        case .who: return "Who"
        case .schedule: return "When"
        case .needs: return "Details"
        case .review: return "Ready"
        }
    }

    var subtitle: String {
        switch self {
        case .intent: return "One sentence is enough. We’ll structure the rest."
        case .structuredPreview: return "Tap any row to adjust, then create when it looks right."
        case .planAction: return ""
        case .what: return ""
        case .whereStep: return ""
        case .who: return ""
        case .schedule: return "Pick a quick option or set your own."
        case .needs: return "Describe what needs to happen on site."
        case .review: return "Check everything, then create the plan."
        }
    }

    var systemImage: String {
        switch self {
        case .intent: return "sparkles"
        case .structuredPreview: return "rectangle.stack.fill"
        case .planAction: return "hand.tap.fill"
        case .what: return "shippingbox.fill"
        case .whereStep: return "mappin.and.ellipse"
        case .who: return "person.2.fill"
        case .schedule: return "calendar.badge.clock"
        case .needs: return "text.alignleft"
        case .review: return "checklist"
        }
    }
}

/// Expanded **Plan** panel when the focused spine slot has no tasks: stepped create flow (action → what → where → who → when → details → review).
struct OrbExpandedPlanEmptySlotView: View {
    @ObservedObject var planTimeline: OrbPlanTimelineContext
    /// Set when the user **long-presses** the spine to open plan create — seeds the schedule step to that snapped time (same as tap-to-focus).
    @Binding var scheduleSeedFromSpine: Date?
    /// Collapses the orb sheet (after **Create** or equivalent).
    var onDismissPlanSheet: () -> Void
    /// **Who / What / Where** steps: home query bar should use **Search** and mirror results on the action card.
    var onPlanWizardSearchStepsChanged: ((Bool) -> Void)?
    @ObservedObject var orbViewModel: OrbViewModel
    @EnvironmentObject private var planCreateSpineNav: PlanCreateSpineNavBridge
    @Environment(\.colorScheme) private var colorScheme
    /// Home orb dictation: mirrored into the intent field on the **Start** step while it still tracks live speech.
    var orbIntentTranscript: String = ""
    
    @State private var step: PlanCreateStep = .intent
    @State private var intentLine: String = ""
    @State private var isParsingIntent = false
    
    @State private var planActionSelection: PlanWizardActionSelection?
    @State private var planStart: Date = Date()
    @State private var planEnd: Date = Date().addingTimeInterval(3600)
    @State private var whatNeedsToHappen: String = ""
    @State private var didSeedSchedule = false
    @State private var scheduleQuickPick: PlanScheduleQuickPick?
    @State private var scheduleCustomExpanded = false
    
    @State private var whoStepReady = false
    @State private var whatStepReady = false
    @State private var whereStepReady = false
    
    @State private var reviewWho: PlanWhoConfirmed?
    @State private var reviewWhat: [Obj] = []
    @State private var reviewWhere: [Obj] = []
    /// Highest step index the user has reached so carousels stay mounted when navigating back (state preserved).
    @State private var maxStepReached: Int = 0
    /// User opened a step from **Review** or **structured preview** to edit; checkmark returns there instead of advancing the wizard.
    @State private var editReturnStep: PlanCreateStep? = nil
    @State private var isSubmittingPlan = false
    @State private var createError: String?
    
    @StateObject private var whoNavHolder = WhoInvolvedNavHolder()
    @StateObject private var whatSecondaryNavHolder = PlanWhatSecondaryNavHolder()
    @StateObject private var whereNavHolder = WhereInvolvedNavHolder()
    
    private let tint = Color(hex: "1D9E75")
    private let deep = Color(hex: "085041")
    
    private var sectionTitleColor: Color {
        colorScheme == .dark ? .white : .black
    }

    private static let manualWizardSteps: [PlanCreateStep] = [
        .planAction, .what, .whereStep, .who, .schedule, .needs, .review
    ]

    private var showWizardStepIndicator: Bool {
        Self.manualWizardSteps.contains(step)
    }

    private var spineShowsBack: Bool {
        if step == .intent { return false }
        return true
    }

    private var structuredPreviewCanCreate: Bool {
        if isSubmittingPlan || isParsingIntent { return false }
        guard planActionSelection != nil else { return false }
        let work = whatNeedsToHappen.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !work.isEmpty, planEnd > planStart else { return false }
        guard whoStepReady else { return false }
        /// AI preview may leave **What** / **Where** empty; description still carries the work — allow create and add inventory/site later.
        let whatOK = whatStepReady || reviewWhat.isEmpty
        let whereOK = whereStepReady || reviewWhere.isEmpty
        return whatOK && whereOK
    }
    
    private static let scheduleFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    /// Zoom passed to `TimeDilatorView.snappedDate` for **plan schedule** ↔ spine alignment only.
    /// Must not follow `planTimeline.zoom`: at day/week/year granularity, `snapToNearestGridDate` maps
    /// sub-day times to **midnight same day vs next day** (whichever is closer), which makes afternoon
    /// times jump to **tomorrow 12:00 AM** when editing date/time pickers.
    private static let planScheduleSpineZoom: CGFloat = 0

    private func publishPlanWizardSearchPreference() {
        let active = step == .who || step == .what || step == .whereStep
        onPlanWizardSearchStepsChanged?(active)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showWizardStepIndicator {
                stepIndicator
                    .padding(.bottom, 14)
            }
            
            ZStack(alignment: .topLeading) {
                intentLayer
                structuredPreviewLayer
                planActionLayer
                whatLayer
                whereLayer
                whoLayer
                scheduleLayer
                needsLayer
                reviewLayer
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear {
            seedScheduleFromTimelineIfNeeded()
            syncPlanCreateSpineNav()
            publishPlanWizardSearchPreference()
            syncIntentLineWithOrbTranscript()
        }
        .onChange(of: orbIntentTranscript) { _, _ in
            syncIntentLineWithOrbTranscript()
        }
        /// Parent sets `scheduleSeedFromSpine` on each spine long-press / empty-slot open; `onAppear` only runs once while this view stays mounted.
        .onChange(of: scheduleSeedFromSpine) { _, newValue in
            guard let spineSeed = newValue else { return }
            applySpineScheduleSeed(spineSeed)
        }
        .onDisappear {
            onPlanWizardSearchStepsChanged?(false)
            planCreateSpineNav.deactivate()
        }
        .onChange(of: step) { _, newStep in
            publishPlanWizardSearchPreference()
            if newStep == .intent {
                syncIntentLineWithOrbTranscript()
            }
            if newStep != .what {
                orbViewModel.planWhatGlobalSearchFilter = nil
            }
        }
        .onChange(of: spineNavSyncToken) { _, _ in
            syncPlanCreateSpineNav()
        }
        .onChange(of: planTimeline.pinnedCenterDate?.timeIntervalSince1970 ?? 0) { _, _ in
            guard step == .schedule, planCreateSpineNav.isActive else { return }
            guard let pin = planTimeline.pinnedCenterDate else { return }
            // Match spine without zoom-level day snapping (see `planScheduleSpineZoom`).
            let aligned = TimeDilatorView.snappedDate(for: pin, zoom: Self.planScheduleSpineZoom)
            guard !datesEqualForSync(planStart, aligned) else { return }
            scheduleQuickPick = nil
            planStart = aligned
            ensureValidScheduleWindow()
        }
        .alert(
            "Couldn’t create plan",
            isPresented: Binding(
                get: { createError != nil },
                set: { if !$0 { createError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { createError = nil }
        } message: {
            Text(createError ?? "")
        }
    }

    /// Bumps when any input that affects `canAdvance` or step changes.
    private var spineNavSyncToken: String {
        "\(step.rawValue)|\(whoStepReady)|\(whatStepReady)|\(whereStepReady)|\(canAdvance)|\(isSubmittingPlan)|\(editReturnStep?.rawValue ?? -1)|\(planActionSelection?.actionId ?? "")|\(planActionSelection?.displayLabel ?? "")|\(planActionSelection?.internalKind.rawValue ?? "")|\(whatNeedsToHappen)|\(planStart.timeIntervalSince1970)|\(planEnd.timeIntervalSince1970)|\(scheduleQuickPick?.rawValue ?? "")|\(scheduleCustomExpanded)|\(isParsingIntent)|\(intentLine)"
    }

    private func syncPlanCreateSpineNav() {
        planCreateSpineNav.configure(
            showBack: spineShowsBack,
            canAdvance: canAdvance,
            isReview: step == .structuredPreview || step == .review,
            back: { planCreateBackTap() },
            primary: { planCreatePrimaryTap() }
        )
    }

    private func planCreateBackTap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        goBack()
    }

    private func planCreatePrimaryTap() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        if step == .review || step == .structuredPreview {
            submitPlanCreate()
        } else if editReturnStep != nil, canAdvance {
            finishEditAndReturnToSummary()
        } else {
            goForward()
        }
    }

    private func submitPlanCreate() {
        guard !isSubmittingPlan else { return }
        isSubmittingPlan = true
        createError = nil
        Task {
            do {
                try await performPlanCreate()
                await MainActor.run {
                    isSubmittingPlan = false
                    resetFlow()
                    onDismissPlanSheet()
                }
            } catch {
                await MainActor.run {
                    isSubmittingPlan = false
                    createError = error.localizedDescription
                }
            }
        }
    }

    /// Persists the wizard as a V2 task via `TaskService` → `Store`, then optional team edge + inventory allocations.
    private func performPlanCreate() async throws {
        guard let userId = AuthManager.shared.currentUser?.id else {
            throw TaskError.unauthorized
        }
        let orgId = try await ProfileContextStore.shared.resolvedWorkspaceOrgId()
        guard let actionPick = planActionSelection else {
            throw TaskError.invalidData
        }
        let title = actionPick.displayLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        let work = whatNeedsToHappen.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !work.isEmpty, planEnd > planStart else {
            throw TaskError.invalidData
        }

        var taskDescription = work
        if reviewWhere.count > 1 {
            let names = reviewWhere.map(\.name).joined(separator: ", ")
            taskDescription += "\n\nSites: \(names)"
        }

        let windowHours = planEnd.timeIntervalSince(planStart) / 3600.0
        let estimatedHours = windowHours > 0 ? (round(windowHours * 100) / 100) : nil
        let materialsLine = reviewWhat.map(\.name).joined(separator: ", ")

        let assigneeId = Self.resolvePlanAssignment(who: reviewWho, currentUserId: userId)
        let primaryRole = Self.resolvePrimaryTaskRole(
            who: reviewWho,
            assigneeUserId: assigneeId,
            currentUserId: userId
        )
        let caps = Self.assigneeCapabilityFlags(for: primaryRole)
        let primarySiteId = reviewWhere.first?.id

        let task = FezerTask(
            title: title,
            description: taskDescription,
            categoryId: nil,
            projectId: nil,
            parentTaskId: nil,
            companyId: orgId,
            locationId: primarySiteId,
            priority: .medium,
            status: .upcoming,
            assignedTo: assigneeId,
            assignedTeams: [],
            createdBy: userId,
            startDate: planStart,
            dueDate: planEnd,
            estimatedHours: estimatedHours,
            materialsNeeded: materialsLine.isEmpty ? nil : materialsLine,
            instructions: actionPick.persistedInstructionLine,
            assigneeCanEdit: caps.edit,
            assigneeCanComplete: caps.complete,
            assigneeCanLeave: caps.leave,
            assigneeCanInvite: caps.invite
        )

        let created = try await TaskService.shared.createTask(task)
        let store = Store.shared

        if reviewWhere.count > 1 {
            guard var obj = try await store.object(id: created.id) else {
                throw TaskError.invalidData
            }
            let names = reviewWhere.map(\.name).joined(separator: ", ")
            obj.locationPath = names
            obj.locationName = reviewWhere.first?.name
            obj.updatedAt = Date()
            try await store.update(obj)
        }

        for item in reviewWhat {
            do {
                _ = try await store.addTaskInventoryAllocation(objectId: item.id, taskId: created.id, by: userId)
            } catch {
                #if DEBUG
                print("[PlanCreate] skip allocation for \(item.id): \(error.localizedDescription)")
                #endif
            }
        }
    }

    /// Maps the “who” step to V2 assignee: first selected user, else “just me”.
    private static func resolvePlanAssignment(who: PlanWhoConfirmed?, currentUserId: UUID) -> UUID? {
        guard let who, who.hasContent else { return nil }
        if let first = who.users.first {
            return first.id
        }
        if who.myself {
            return currentUserId
        }
        return nil
    }

    /// Maps the primary assignee from `resolvePlanAssignment` to the role chosen in the Who step.
    private static func resolvePrimaryTaskRole(
        who: PlanWhoConfirmed?,
        assigneeUserId: UUID?,
        currentUserId: UUID
    ) -> ProjectRole {
        guard let who else { return .contributor }
        if let uid = assigneeUserId, let r = who.participantTaskRoles.users[uid] { return r }
        if who.myself {
            return who.participantTaskRoles.users[currentUserId] ?? .contributor
        }
        return .contributor
    }

    private static func assigneeCapabilityFlags(for role: ProjectRole) -> (edit: Bool, complete: Bool, leave: Bool, invite: Bool) {
        switch role {
        case .manager:
            return (edit: true, complete: true, leave: true, invite: true)
        case .contributor:
            return (edit: false, complete: true, leave: false, invite: false)
        case .viewer:
            return (edit: false, complete: false, leave: false, invite: false)
        }
    }

    // MARK: - Step indicator
    
    private var stepIndicator: some View {
        let manualIdx = Self.manualWizardSteps.firstIndex(of: step) ?? -1
        return HStack(spacing: 0) {
            ForEach(0..<Self.manualWizardSteps.count, id: \.self) { idx in
                stepDot(filled: manualIdx >= idx, isCurrent: manualIdx == idx)
                if idx < Self.manualWizardSteps.count - 1 {
                    Rectangle()
                        .fill(manualIdx > idx ? tint : Color.primary.opacity(0.12))
                        .frame(height: 3)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, 4)
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: step)
    }
    
    private func stepDot(filled: Bool, isCurrent: Bool) -> some View {
        Circle()
            .fill(filled ? AnyShapeStyle(tintLinearGradient) : AnyShapeStyle(Color.primary.opacity(0.12)))
            .frame(width: isCurrent ? 11 : 8, height: isCurrent ? 11 : 8)
            .overlay {
                if isCurrent {
                    Circle()
                        .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                }
            }
    }
    
    private var tintLinearGradient: LinearGradient {
        LinearGradient(colors: [tint, tint.opacity(0.82)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    
    // MARK: - Layers (keep carousel state when advancing)

    @ViewBuilder
    private var intentLayer: some View {
        if step == .intent {
            ScrollView(showsIndicators: false) {
                intentStepContent
                    .padding(.horizontal, 2)
                    .padding(.vertical, 20)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    @ViewBuilder
    private var structuredPreviewLayer: some View {
        if maxStepReached >= PlanCreateStep.structuredPreview.rawValue {
            scrollChrome {
                stepHeader(for: .structuredPreview)
                structuredPreviewBody
            }
            .frame(maxHeight: step == .structuredPreview ? .infinity : 0, alignment: .top)
            .clipped()
            .opacity(step == .structuredPreview ? 1 : 0)
            .allowsHitTesting(step == .structuredPreview)
            .accessibilityHidden(step != .structuredPreview)
        }
    }
    
    @ViewBuilder
    private var planActionLayer: some View {
        if step == .planAction {
            ScrollView(showsIndicators: false) {
                planActionStepContent
                    .padding(.horizontal, 2)
                    .padding(.vertical, 20)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    @ViewBuilder
    private var scheduleLayer: some View {
        if maxStepReached >= PlanCreateStep.schedule.rawValue {
            ScrollView(showsIndicators: false) {
                scheduleWhenStepContent
                    .padding(.horizontal, 2)
                    .padding(.vertical, 20)
            }
            .frame(maxHeight: step == .schedule ? .infinity : 0, alignment: .top)
            .clipped()
            .opacity(step == .schedule ? 1 : 0)
            .allowsHitTesting(step == .schedule)
            .accessibilityHidden(step != .schedule)
        }
    }
    
    @ViewBuilder
    private var whoLayer: some View {
        if maxStepReached >= PlanCreateStep.who.rawValue {
            scrollChrome {
                stepHeader(for: .who)
                PlanWhoInvolvedCarousel(
                    navHolder: whoNavHolder,
                    wizardStepReady: $whoStepReady,
                    onPickConfirmed: { reviewWho = $0 },
                    onJustMeAdvance: {
                        guard step == .who else { return }
                        guard let next = PlanCreateStep(rawValue: PlanCreateStep.who.rawValue + 1) else { return }
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
                            step = next
                            maxStepReached = max(maxStepReached, next.rawValue)
                        }
                    }
                )
            }
            .frame(maxHeight: step == .who ? .infinity : 0, alignment: .top)
            .clipped()
            .opacity(step == .who ? 1 : 0)
            .allowsHitTesting(step == .who)
            .accessibilityHidden(step != .who)
        }
    }
    
    @ViewBuilder
    private var whatLayer: some View {
        if maxStepReached >= PlanCreateStep.what.rawValue {
            scrollChrome {
                stepHeader(for: .what)
                PlanWhatInvolvedCarousel(
                    actionSelection: planActionSelection,
                    isWhatStepActive: step == .what,
                    secondaryNavHolder: whatSecondaryNavHolder,
                    wizardStepReady: $whatStepReady,
                    onPickConfirmed: { reviewWhat = $0 ?? [] },
                    onWhatSearchFilterChanged: { orbViewModel.planWhatGlobalSearchFilter = $0 }
                )
            }
            .frame(maxHeight: step == .what ? .infinity : 0, alignment: .top)
            .clipped()
            .opacity(step == .what ? 1 : 0)
            .allowsHitTesting(step == .what)
            .accessibilityHidden(step != .what)
        }
    }
    
    @ViewBuilder
    private var whereLayer: some View {
        if maxStepReached >= PlanCreateStep.whereStep.rawValue {
            scrollChrome {
                stepHeader(for: .whereStep)
                PlanWhereInvolvedCarousel(
                    navHolder: whereNavHolder,
                    wizardStepReady: $whereStepReady,
                    onPickConfirmed: { reviewWhere = $0 ?? [] }
                )
            }
            .frame(maxHeight: step == .whereStep ? .infinity : 0, alignment: .top)
            .clipped()
            .opacity(step == .whereStep ? 1 : 0)
            .allowsHitTesting(step == .whereStep)
            .accessibilityHidden(step != .whereStep)
        }
    }
    
    @ViewBuilder
    private var needsLayer: some View {
        if maxStepReached >= PlanCreateStep.needs.rawValue {
            scrollChrome {
                stepHeader(for: .needs)
                needsFields
            }
            .frame(maxHeight: step == .needs ? .infinity : 0, alignment: .top)
            .clipped()
            .opacity(step == .needs ? 1 : 0)
            .allowsHitTesting(step == .needs)
            .accessibilityHidden(step != .needs)
        }
    }
    
    @ViewBuilder
    private var reviewLayer: some View {
        if maxStepReached >= PlanCreateStep.review.rawValue {
            scrollChrome {
                stepHeader(for: .review)
                reviewContent
            }
            .frame(maxHeight: step == .review ? .infinity : 0, alignment: .top)
            .clipped()
            .opacity(step == .review ? 1 : 0)
            .allowsHitTesting(step == .review)
            .accessibilityHidden(step != .review)
        }
    }
    
    private func scrollChrome<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                content()
            }
            .padding(.bottom, 8)
        }
    }
    
    // MARK: - Headers (action-card language)
    
    private func stepHeader(for s: PlanCreateStep) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: s.systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .background(
                    tint.opacity(0.14),
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                )
            
            VStack(alignment: .leading, spacing: 3) {
                Text(s.tag.uppercased())
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(tint)
                    .tracking(0.5)
                Text(s.title)
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundStyle(.primary)
                if !s.subtitle.isEmpty {
                    Text(s.subtitle)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    
    // MARK: - Intent (AI-first)

    private var intentStepContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            stepHeader(for: .intent)

            ZStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("e.g. Install the patio door at Oak Ridge tomorrow morning", text: $intentLine, axis: .vertical)
                        .font(.system(size: 16, weight: .medium))
                        .textFieldStyle(.plain)
                        .accessibilityLabel("What needs to happen?")
                        .lineLimit(3...8)
                        .padding(14)
                        .background {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color(.tertiarySystemFill))
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08), lineWidth: 1)
                        }
                        .disabled(isParsingIntent)
                        .onSubmit { submitIntentLine() }

                    Button {
                        submitIntentLine()
                    } label: {
                        Text("Preview plan")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                LinearGradient(colors: [tint, deep], startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                            }
                    }
                    .buttonStyle(.plain)
                    .disabled(intentLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isParsingIntent)
                    .opacity(intentLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)

                    Button {
                        openManualPlanWizard()
                    } label: {
                        Text("Build manually")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(tint)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)
                    .disabled(isParsingIntent)
                }
                .opacity(isParsingIntent ? 0.35 : 1)

                if isParsingIntent {
                    ProgressView()
                        .scaleEffect(1.2)
                }
            }

            if !AIConfig.shared.isConfigured {
                Text("Add an AI key in Settings for smarter matching. You can still preview with a quick local pass.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func submitIntentLine() {
        guard !isParsingIntent else { return }
        let trimmed = intentLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isParsingIntent = true
        createError = nil
        Task {
            do {
                let draft = try await PlanCreateIntentService.parseIntent(trimmed)
                await MainActor.run {
                    applyPlanIntentDraft(draft)
                    isParsingIntent = false
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
                        step = .structuredPreview
                        maxStepReached = max(maxStepReached, PlanCreateStep.review.rawValue)
                    }
                }
            } catch {
                await MainActor.run {
                    isParsingIntent = false
                    createError = error.localizedDescription
                }
            }
        }
    }

    private func applyPlanIntentDraft(_ draft: PlanIntentDraft) {
        planActionSelection = draft.planActionSelection
        whatNeedsToHappen = draft.whatNeedsToHappen
        reviewWhat = draft.reviewWhat
        reviewWhere = draft.reviewWhere
        reviewWho = draft.reviewWho
        planStart = draft.planStart
        planEnd = draft.planEnd
        scheduleQuickPick = nil
        scheduleCustomExpanded = draft.scheduleCustomExpanded
        whoStepReady = draft.reviewWho.hasContent
        whatStepReady = !draft.reviewWhat.isEmpty
        whereStepReady = !draft.reviewWhere.isEmpty
        didSeedSchedule = true
    }

    private func openManualPlanWizard() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        planActionSelection = nil
        whatNeedsToHappen = ""
        reviewWhat = []
        reviewWhere = []
        reviewWho = nil
        whoStepReady = false
        whatStepReady = false
        whereStepReady = false
        intentLine = ""
        whoNavHolder.resetFromProfile()
        whatSecondaryNavHolder.reset()
        whereNavHolder.resetFromProfile()
        orbViewModel.planWhatGlobalSearchFilter = nil
        withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
            step = .planAction
            maxStepReached = max(maxStepReached, PlanCreateStep.planAction.rawValue)
        }
        seedScheduleFromTimelineIfNeeded()
    }

    // MARK: - Plan action

    private var planActionStepContent: some View {
        VStack(alignment: .leading, spacing: 22) {
            stepHeader(for: .planAction)

            PlanWizardActionGrid(
                options: PlanCreateWizardActionCatalog.stepOneOptions,
                accent: tint,
                onSelect: handlePlanActionSelected
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func handlePlanActionSelected(_ option: PlanWizardActionOption) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        planActionSelection = PlanWizardActionSelection(option: option)
        guard canAdvance else { return }
        goForward()
    }

    private var scheduleWhenStepContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            stepHeader(for: .schedule)
            scheduleQuickPickGroup
            scheduleCustomDisclosureButton
            if scheduleCustomExpanded {
                scheduleDateFields
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.spring(response: 0.38, dampingFraction: 0.88), value: scheduleCustomExpanded)
    }

    private var scheduleQuickPickGroup: some View {
        VStack(spacing: 0) {
            ForEach(Array(PlanScheduleQuickPick.allCases.enumerated()), id: \.element.id) { index, pick in
                if index > 0 {
                    Rectangle()
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08))
                        .frame(height: 1)
                }
                scheduleQuickPickRow(pick: pick)
            }
        }
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.tertiarySystemGroupedBackground))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08), lineWidth: 1)
        }
    }

    private func scheduleQuickPickRow(pick: PlanScheduleQuickPick) -> some View {
        let selected = scheduleQuickPick == pick
        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            scheduleQuickPick = pick
            scheduleCustomExpanded = false
            let range = pick.dateRange()
            planStart = range.start
            planEnd = range.end
            ensureValidScheduleWindow()
            syncTimelineToPlanStart(planStart)
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(pick.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(pick.subtitleLine())
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                scheduleSelectionRing(selected: selected)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(pick.title), \(pick.subtitleLine())")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private func scheduleSelectionRing(selected: Bool) -> some View {
        ZStack {
            Circle()
                .strokeBorder(Color.primary.opacity(0.22), lineWidth: 2)
                .frame(width: 22, height: 22)
            if selected {
                Circle()
                    .fill(tint)
                    .frame(width: 12, height: 12)
            }
        }
        .accessibilityHidden(true)
    }

    private var scheduleCustomDisclosureButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) {
                scheduleCustomExpanded.toggle()
                if scheduleCustomExpanded {
                    scheduleQuickPick = nil
                }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "calendar")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 28, alignment: .center)
                Text("Custom date & time")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(scheduleCustomExpanded ? 90 : 0))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(.tertiarySystemGroupedBackground))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(scheduleCustomExpanded ? "Hides custom date and time fields" : "Shows expected start and end pickers")
    }

    private var scheduleDateFields: some View {
        VStack(alignment: .leading, spacing: 20) {
            scheduleLabeledRow(
                title: "Expected start",
                selection: planStartBinding
            )

            scheduleLabeledRow(
                title: "Expected end",
                selection: planEndBinding
            )

            if planEnd <= planStart {
                Text("Expected end must be after expected start.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Pickers bind to `planStart` / `planEnd` directly. Do **not** snap with `planTimeline.zoom` here —
    /// coarse spine snapping breaks compact date/time controls (see `planScheduleSpineZoom`).
    private var planStartBinding: Binding<Date> {
        Binding(
            get: { planStart },
            set: { new in
                if datesEqualForSync(planStart, new) { return }
                scheduleQuickPick = nil
                planStart = new
                ensureValidScheduleWindow()
                syncTimelineToPlanStart(new)
            }
        )
    }

    private var planEndBinding: Binding<Date> {
        Binding(
            get: { planEnd },
            set: { new in
                if datesEqualForSync(planEnd, new) { return }
                scheduleQuickPick = nil
                planEnd = new
                ensureValidScheduleWindow()
            }
        )
    }

    private func datesEqualForSync(_ a: Date, _ b: Date) -> Bool {
        abs(a.timeIntervalSince(b)) < 0.25
    }

    /// If compact date/time edits land end on or before start, extend by one hour (matches seeding).
    private func ensureValidScheduleWindow() {
        guard planEnd <= planStart else { return }
        planEnd = planStart.addingTimeInterval(3600)
    }

    @ViewBuilder
    private func scheduleLabeledRow(title: String, selection: Binding<Date>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(sectionTitleColor)
                .tracking(0.6)

            scheduleDateTimePickers(selection: selection)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Split date + time. (`.field` is unavailable on iOS — only `.compact` / `.graphical` / `.wheel` here.)
    @ViewBuilder
    private func scheduleDateTimePickers(selection: Binding<Date>) -> some View {
        HStack(spacing: 10) {
            DatePicker("Date", selection: selection, displayedComponents: [.date])
                .labelsHidden()
                .datePickerStyle(.compact)
                .tint(tint)
            DatePicker("Time", selection: selection, displayedComponents: [.hourAndMinute])
                .labelsHidden()
                .datePickerStyle(.compact)
                .tint(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: - Needs
    
    private var needsFields: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("What needs to happen?")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(sectionTitleColor)
                .tracking(0.6)
            TextField("Describe the work…", text: $whatNeedsToHappen, axis: .vertical)
                .font(.system(size: 15, weight: .medium))
                .textFieldStyle(.plain)
                .lineLimit(4...12)
                .padding(12)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.tertiarySystemFill))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.1 : 0.06), lineWidth: 1)
                }
        }
    }
    
    // MARK: - Review
    
    private var reviewContent: some View {
        structuredPlanCard(summaryAnchor: .review)
    }

    private var structuredPreviewBody: some View {
        structuredPlanCard(summaryAnchor: .structuredPreview)
    }

    private func structuredPlanCard(summaryAnchor: PlanCreateStep) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            reviewEditableRow(
                title: "Action Plan",
                value: planActionReviewLine,
                icon: "hand.tap.fill",
                accessibilityHint: "Change plan action",
                destination: .planAction,
                summaryAnchor: summaryAnchor
            )
            reviewEditableRow(
                title: "What",
                value: whatSummaryLine,
                icon: "shippingbox.fill",
                accessibilityHint: "Edit resources",
                destination: .what,
                summaryAnchor: summaryAnchor
            )
            reviewEditableRow(
                title: "Where",
                value: whereSummaryLine,
                icon: "mappin.and.ellipse",
                accessibilityHint: "Edit location",
                destination: .whereStep,
                summaryAnchor: summaryAnchor
            )
            reviewEditableRow(
                title: "Who",
                value: reviewWho?.summaryLine ?? "—",
                icon: "person.2.fill",
                accessibilityHint: "Edit who is involved",
                destination: .who,
                summaryAnchor: summaryAnchor
            )
            reviewEditableRow(
                title: "When",
                value: scheduleSummaryLine,
                icon: "calendar.badge.clock",
                accessibilityHint: "Edit expected start and end",
                destination: .schedule,
                summaryAnchor: summaryAnchor
            )
            reviewEditableRow(
                title: "Details",
                value: whatNeedsToHappen.isEmpty ? "—" : whatNeedsToHappen,
                icon: "text.alignleft",
                multiline: true,
                accessibilityHint: "Edit work description",
                destination: .needs,
                summaryAnchor: summaryAnchor
            )
        }
    }
    
    private var planActionReviewLine: String {
        guard let pick = planActionSelection else { return "—" }
        return "\(pick.displayLabel) · \(pick.internalKind.rawValue)"
    }

    private var scheduleSummaryLine: String {
        let a = Self.scheduleFormatter.string(from: planStart)
        let b = Self.scheduleFormatter.string(from: planEnd)
        return "\(a) → \(b)"
    }
    
    private var whatSummaryLine: String {
        guard let primary = reviewWhat.first else { return "—" }
        if reviewWhat.count == 1 { return primary.name }
        let extras = reviewWhat.count - 1
        return "\(primary.name) · +\(extras) other\(extras == 1 ? "" : "s")"
    }
    
    private var whereSummaryLine: String {
        let names = reviewWhere.map(\.name)
        if names.isEmpty { return "—" }
        if names.count <= 4 { return names.joined(separator: ", ") }
        let head = names.prefix(3).joined(separator: ", ")
        return "\(head) + \(names.count - 3) more"
    }
    
    private func reviewEditableRow(
        title: String,
        value: String,
        icon: String,
        multiline: Bool = false,
        accessibilityHint: String,
        destination: PlanCreateStep,
        summaryAnchor: PlanCreateStep
    ) -> some View {
        Button {
            navigateFromSummary(to: destination, returnTo: summaryAnchor)
        } label: {
            HStack(alignment: multiline ? .top : .center, spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 34, height: 34)
                    .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title.uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.tertiary)
                        .tracking(0.5)
                    Text(value)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(multiline ? 8 : 3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.tertiary.opacity(0.55))
                    .padding(.top, multiline ? 2 : 0)
            }
            .padding(12)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(.tertiarySystemGroupedBackground))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08), lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint(accessibilityHint)
    }

    private func navigateFromSummary(to destination: PlanCreateStep, returnTo anchor: PlanCreateStep) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        editReturnStep = anchor
        withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
            step = destination
        }
    }

    /// After editing from the structured preview or Review, checkmark jumps here with all `@State` preserved (no re-walking earlier steps).
    private func finishEditAndReturnToSummary() {
        guard let anchor = editReturnStep, canAdvance else { return }
        if step == .schedule {
            syncTimelineToPlanStart(planStart)
        }
        editReturnStep = nil
        withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
            step = anchor
        }
    }
    
    private var canAdvance: Bool {
        if isSubmittingPlan || isParsingIntent { return false }
        switch step {
        case .intent:
            return false
        case .structuredPreview:
            return structuredPreviewCanCreate
        case .planAction:
            return planActionSelection != nil
        case .schedule:
            return planActionSelection != nil
                && whatStepReady
                && whereStepReady
                && whoStepReady
                && planEnd > planStart
        case .who: return whoStepReady
        case .what: return whatStepReady
        case .whereStep: return whereStepReady
        case .needs:
            return !whatNeedsToHappen.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .review: return true
        }
    }

    private func goBack() {
        switch step {
        case .who:
            if whoNavHolder.tryPopFooterBack() { return }
        case .what:
            if whatSecondaryNavHolder.tryPopFooterBack() { return }
        case .whereStep:
            if whereNavHolder.tryPopFooterBack() { return }
        default:
            break
        }
        if editReturnStep != nil {
            navigateBackToEditAnchor()
            return
        }
        if step == .planAction {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
                step = .intent
            }
            return
        }
        guard let prev = PlanCreateStep(rawValue: step.rawValue - 1) else { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
            step = prev
        }
    }

    private func navigateBackToEditAnchor() {
        guard let anchor = editReturnStep else { return }
        editReturnStep = nil
        withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
            step = anchor
        }
    }

    private func goForward() {
        guard canAdvance else { return }
        if step == .schedule {
            syncTimelineToPlanStart(planStart)
        }
        guard let next = PlanCreateStep(rawValue: step.rawValue + 1) else { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
            step = next
            maxStepReached = max(maxStepReached, next.rawValue)
        }
    }

    /// Moves the spine to follow plan start; uses fine grid snap only (see `planScheduleSpineZoom`).
    private func syncTimelineToPlanStart(_ date: Date) {
        let aligned = TimeDilatorView.snappedDate(for: date, zoom: Self.planScheduleSpineZoom)
        let ref = Date()
        withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
            planTimeline.pinnedCenterDate = aligned
            planTimeline.focusedSlotStart = aligned
            planTimeline.scrollOffset = aligned.timeIntervalSince(ref)
        }
    }

    /// Long-press seed takes priority over async spine focus (avoids a one-frame race with `onAppear`).
    private func applyScheduleSeedFromSpine(_ raw: Date) {
        let aligned = TimeDilatorView.snappedDate(for: raw, zoom: Self.planScheduleSpineZoom)
        planStart = aligned
        planEnd = aligned.addingTimeInterval(3600)
        syncTimelineToPlanStart(aligned)
        didSeedSchedule = true
        scheduleSeedFromSpine = nil
        scheduleQuickPick = nil
        scheduleCustomExpanded = true
    }

    private func applySpineScheduleSeed(_ raw: Date) {
        applyScheduleSeedFromSpine(raw)
    }

    private func syncIntentLineWithOrbTranscript() {
        guard step == .intent else { return }
        let t = orbIntentTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        let line = intentLine.trimmingCharacters(in: .whitespacesAndNewlines)
        if line.isEmpty {
            intentLine = t
            return
        }
        if line == t { return }
        if t.hasPrefix(line) {
            intentLine = t
        }
    }

    private func seedScheduleFromTimelineIfNeeded() {
        if let spineSeed = scheduleSeedFromSpine {
            applySpineScheduleSeed(spineSeed)
            return
        }
        guard !didSeedSchedule else { return }
        didSeedSchedule = true
        let base = planTimeline.focusedSlotStart
            ?? planTimeline.pinnedCenterDate
            ?? Date().addingTimeInterval(planTimeline.scrollOffset)
        let aligned = TimeDilatorView.snappedDate(for: base, zoom: Self.planScheduleSpineZoom)
        planStart = aligned
        planEnd = aligned.addingTimeInterval(3600)
        syncTimelineToPlanStart(aligned)
        scheduleQuickPick = nil
        scheduleCustomExpanded = false
    }

    private func resetFlow() {
        step = .intent
        intentLine = ""
        isParsingIntent = false
        maxStepReached = 0
        editReturnStep = nil
        planActionSelection = nil
        whatNeedsToHappen = ""
        didSeedSchedule = false
        whoStepReady = false
        whatStepReady = false
        whereStepReady = false
        whoNavHolder.resetFromProfile()
        whatSecondaryNavHolder.reset()
        orbViewModel.planWhatGlobalSearchFilter = nil
        whereNavHolder.resetFromProfile()
        reviewWho = nil
        reviewWhat = []
        reviewWhere = []
        scheduleQuickPick = nil
        scheduleCustomExpanded = false
    }
}

// MARK: - Schedule quick picks (When step)

private enum PlanScheduleQuickPick: String, CaseIterable, Identifiable {
    case today
    case tomorrow
    case thisWeekend
    case nextWeek

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "Today"
        case .tomorrow: return "Tomorrow"
        case .thisWeekend: return "This Weekend"
        case .nextWeek: return "Next Week"
        }
    }

    func subtitleLine(referenceNow: Date = Date()) -> String {
        let cal = Calendar.current
        let (start, end) = dateRange(referenceNow: referenceNow, calendar: cal)
        let df = DateFormatter()
        df.locale = .current
        df.dateStyle = .medium
        df.timeStyle = .none
        switch self {
        case .today, .tomorrow:
            return df.string(from: start)
        case .thisWeekend, .nextWeek:
            if cal.isDate(start, inSameDayAs: end) {
                return df.string(from: start)
            }
            return "\(df.string(from: start)) – \(df.string(from: end))"
        }
    }

    func dateRange(referenceNow: Date = Date(), calendar cal: Calendar = .current) -> (start: Date, end: Date) {
        switch self {
        case .today:
            let dayStart = cal.startOfDay(for: referenceNow)
            let start = max(referenceNow, dayStart)
            var end = start.addingTimeInterval(3600)
            if end <= start { end = start.addingTimeInterval(3600) }
            return (start, end)
        case .tomorrow:
            let nextDay = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: referenceNow)) ?? referenceNow
            let start = cal.date(bySettingHour: 9, minute: 0, second: 0, of: nextDay)
                ?? nextDay.addingTimeInterval(9 * 3600)
            return (start, start.addingTimeInterval(3600))
        case .thisWeekend:
            let satStart = Self.nextSaturdayNineAM(from: referenceNow, calendar: cal)
            let sun = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: satStart)) ?? satStart.addingTimeInterval(86400)
            let end = cal.date(bySettingHour: 18, minute: 0, second: 0, of: sun)
                ?? sun.addingTimeInterval(18 * 3600)
            return (satStart, max(end, satStart.addingTimeInterval(3600)))
        case .nextWeek:
            guard let week = cal.dateInterval(of: .weekOfYear, for: referenceNow) else {
                return (referenceNow, referenceNow.addingTimeInterval(3600))
            }
            let nextWeekStart = cal.date(byAdding: .day, value: 7, to: week.start) ?? week.start
            let start = cal.date(bySettingHour: 9, minute: 0, second: 0, of: nextWeekStart)
                ?? nextWeekStart.addingTimeInterval(9 * 3600)
            guard let lastDay = cal.date(byAdding: .day, value: 6, to: nextWeekStart) else {
                return (start, start.addingTimeInterval(3600))
            }
            let end = cal.date(bySettingHour: 18, minute: 0, second: 0, of: lastDay)
                ?? lastDay.addingTimeInterval(18 * 3600)
            return (start, max(end, start.addingTimeInterval(3600)))
        }
    }

    private static func nextSaturdayNineAM(from date: Date, calendar cal: Calendar) -> Date {
        let dayStart = cal.startOfDay(for: date)
        var comps = DateComponents()
        comps.weekday = 7
        comps.hour = 9
        comps.minute = 0
        comps.second = 0
        guard let saturday = cal.nextDate(
            after: dayStart.addingTimeInterval(-1),
            matching: comps,
            matchingPolicy: .nextTime
        ) else {
            return date
        }
        return saturday
    }
}
