import SwiftUI
import UIKit
import PDFKit

private struct EditableEmergencyContact: Identifiable, Hashable, Equatable {
    let id: UUID
    var name: String
    var phone: String
}

struct ProfileView: View {
    let user: User
    @Environment(\.colorScheme) private var colorScheme
    private let profileService = ProfileService.shared
    private let phoneNumberService = PhoneNumberService.shared
    @ObservedObject private var authManager = AuthManager.shared
    @ObservedObject private var gamification = GamificationManager.shared
    
    @State private var profileUser: User
    @State private var showScoreLeaderboardsSheet = false
    /// Loaded for **other** users’ profiles (nil while fetching).
    @State private var otherUserPoints: Int?
    
    /// Async-resolved perspective (graph traversal). `nil` until the first
    /// `resolvePerspective()` returns; until then `lens` falls back to the
    /// synchronous bootstrap derivation.
    @State private var resolvedPerspective: UserPerspective?

    /// Single load brain for the work-status + employment cards.
    /// Lifecycle is owned by `ProfileView`; lens is re-applied whenever the
    /// resolved perspective changes so a `discoverable` → `sameOrg` upgrade
    /// transparently unlocks the right data.
    @StateObject private var statusViewModel: ProfileStatusViewModel

    @State private var connectionState: UserConnectionState = .none
    @State private var isSendingConnection = false

    /// Single render spec for this profile. Always live — recomputes whenever
    /// the underlying state (`connectionState`, `resolvedPerspective`,
    /// `authManager.currentUser`) changes. Views and the convenience
    /// `isOwnProfile` / `showsPersonToPersonConnect` properties below all
    /// route through this.
    private var lens: UserLens {
        let viewer = authManager.currentUser
        let perspective = resolvedPerspective
            ?? UserPerspective.bootstrap(viewer: viewer, subject: user)
        let connection: UserConnectionState
        if let viewerId = viewer?.id, viewerId != user.id {
            connection = connectionState
        } else {
            connection = .none
        }
        return UserLens.from(
            perspective: perspective,
            connectionState: connection,
            permissions: PermissionEngine.shared.snapshot
        )
    }

    /// Only the profile owner can edit. Others see read-only.
    private var isOwnProfile: Bool {
        lens.isSelf
    }

    /// Person-to-person Connect is only for **another** user's profile while signed in.
    private var showsPersonToPersonConnect: Bool {
        lens.isVisible(.connection) && !lens.isSelf
    }
    
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var isRefreshing = false // Track refresh state separately
    
    @State private var mobileNumber = ""
    @State private var emergencyRows: [EditableEmergencyContact] = []
    
    // Editable fields
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var bio = ""
    @State private var department = ""
    @State private var position = ""
    @State private var companyName = ""
    @State private var dateOfBirth: Date?
    @State private var startDate: Date?
    
    // Avatar upload
    @State private var selectedImage: UIImage?
    @State private var showingImagePicker = false
    @State private var showingImageSource = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary
    @State private var isUploadingAvatar = false
    /// Personal / contact / professional sections — collapsed by default; same motion as plan task meta drawer.
    @State private var showProfileMetadata = false
    
    /// Matches ``PlanTaskDetailPage`` meta drawer (info control on plan card).
    private static let profileInfoDrawerAnimation: Animation = .spring(response: 0.44, dampingFraction: 0.9)
    private static let profileInfoDrawerSlideOffset: CGFloat = 22
    private static var profileInfoDrawerTransition: AnyTransition {
        .asymmetric(
            insertion: .offset(y: -profileInfoDrawerSlideOffset).combined(with: .opacity),
            removal: .offset(y: -profileInfoDrawerSlideOffset).combined(with: .opacity)
        )
    }
    
    init(user: User) {
        self.user = user
        _profileUser = State(initialValue: user)
        let bootstrapLens = UserLens.bootstrap(viewer: AuthManager.shared.currentUser, subject: user)
        _statusViewModel = StateObject(
            wrappedValue: ProfileStatusViewModel(
                subjectId: user.id,
                viewerId: AuthManager.shared.currentUser?.id,
                lens: bootstrapLens
            )
        )
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    profileHeaderSection
                    profileMetadataDrawerSection
                    if lens.isVisible(.credentials) {
                        ProfileCredentialsSection(
                            userId: profileUser.id,
                            isEditable: lens.isEditable(.credentials),
                            orgScopeId: lens.employmentScopeOrgId
                        )
                    }
                    ProfileWorkStatusSection(
                        viewModel: statusViewModel,
                        lens: lens,
                        subjectDisplayName: profileUser.displayName
                    )
                    ProfileEmploymentSection(
                        viewModel: statusViewModel,
                        lens: lens,
                        subjectDisplayName: profileUser.displayName
                    )
                    personConnectionSection
                }
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(ProfileDesign.pageBackground(colorScheme: colorScheme))
            .refreshable {
                await refreshProfile()
            }
            .navigationTitle(isOwnProfile ? "Profile" : profileUser.displayName)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if isOwnProfile {
                        HStack(spacing: 12) {
                            if hasUnsavedEdits {
                                Button("Save") {
                                    Task { await saveProfile() }
                                }
                                .fontWeight(.semibold)
                                .disabled(isLoading)
                            }
                            NavigationLink(destination: SettingsView(user: profileUser)) {
                                Image(systemName: "gearshape")
                            }
                        }
                    }
                }
            }
            .overlay {
                if isLoading && !isRefreshing {
                    Color.black.opacity(0.15)
                        .ignoresSafeArea()
                    ProgressView()
                }
            }
        }
        .task {
            await loadProfileData()
            refreshConnectionState()
            statusViewModel.apply(lens: lens)
            await statusViewModel.refresh()
            await resolvePerspective()
        }
        .onChange(of: authManager.currentUser?.id) { _, _ in
            resolvedPerspective = nil
            refreshConnectionState()
            statusViewModel.apply(lens: lens)
            Task {
                await resolvePerspective()
                await statusViewModel.refresh()
            }
        }
        .onChange(of: resolvedPerspective) { _, _ in
            statusViewModel.apply(lens: lens)
        }
        .onChange(of: connectionState) { _, _ in
            statusViewModel.apply(lens: lens)
        }
        .alert("Error", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .sheet(isPresented: $showScoreLeaderboardsSheet) {
            MyScoreLeaderboardsSheet()
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showingImagePicker) {
            ProfileImagePicker(selectedImage: $selectedImage, sourceType: imagePickerSourceType)
        }
        .confirmationDialog("Select Image Source", isPresented: $showingImageSource) {
            Button("Camera") {
                imagePickerSourceType = .camera
                showingImagePicker = true
            }
            Button("Photo Library") {
                imagePickerSourceType = .photoLibrary
                showingImagePicker = true
            }
            Button("Cancel", role: .cancel) { }
        }
    }
    
    // MARK: - Header Section

    @ViewBuilder
    private var profileScoreHeaderRow: some View {
        if isOwnProfile {
            Button {
                showScoreLeaderboardsSheet = true
            } label: {
                let snap = gamification.snapshot
                HStack(spacing: 10) {
                    LevelProgressRing(
                        level: snap.level,
                        progress: snap.progressIntoLevel,
                        rank: snap.rank,
                        diameter: 36,
                        lineWidth: 3
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(snap.rank.title)
                                .font(.subheadline.weight(.semibold))
                            Text("· \(snap.totalXP) XP")
                                .font(.footnote.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        Text("\(snap.xpToNextLevel) to Lv \(snap.level + 1) · \(snap.streakDays)d streak")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.top, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(gamification.snapshot.rank.title), level \(gamification.snapshot.level), \(gamification.totalPoints) XP")
            .accessibilityHint("Double tap to view leaderboards")
        } else {
            HStack(spacing: 10) {
                if let pts = otherUserPoints {
                    let lvl = XPCurve.level(forXP: pts)
                    RankBadge(rank: Rank.forLevel(lvl), level: lvl)
                    Spacer(minLength: 8)
                    Text("\(pts) XP")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                } else {
                    Text("Score")
                        .font(.subheadline.weight(.medium))
                    Spacer(minLength: 8)
                    ProgressView().controlSize(.small)
                }
            }
            .padding(.top, 4)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(
                otherUserPoints.map { "\(profileUser.displayName) score, \($0) XP" } ?? "Loading score"
            )
        }
    }
    
    @ViewBuilder
    private var profileAvatarView: some View {
        let size: CGFloat = 72
        Group {
            if let selectedImage = selectedImage {
                Image(uiImage: selectedImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                AsyncImageView(url: profileUser.fullAvatarUrl, size: size, cornerRadius: size / 2)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(
            Circle()
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .overlay(alignment: .bottomTrailing) {
            if isOwnProfile {
                Button { showingImageSource = true } label: {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(5)
                        .background(Circle().fill(Color.accentColor))
                }
                .buttonStyle(.plain)
                .offset(x: 4, y: 4)
            }
        }
        .overlay {
            if isOwnProfile && isUploadingAvatar {
                Circle()
                    .fill(.black.opacity(0.4))
                    .overlay(ProgressView().tint(.white).controlSize(.small))
            }
        }
    }
    
    private var profileHeaderSection: some View {
        HStack(spacing: 20) {
            profileAvatarView
            
            VStack(alignment: .leading, spacing: 6) {
                Text(profileUser.displayName)
                    .font(.title2)
                    .fontWeight(.semibold)
                if let positionText = headerPositionBadgeText {
                    Text(positionText)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(Color.blue)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.blue.opacity(0.15)))
                }
                if let companyName = profileUser.companyName, !companyName.isEmpty {
                    Text(companyName)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text(profileUser.email)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                profileScoreHeaderRow
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
            Spacer(minLength: 0)
        }
        .padding(20)
        .profileCardStyle()
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }
    
    /// Section titles + form cards for personal, contact, and professional data.
    private var profileMetadataDrawerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                Text("Details")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                Spacer(minLength: 0)
                profileMetadataInfoButton
            }
            .padding(.horizontal, 20)
            
            if showProfileMetadata {
                VStack(spacing: 24) {
                    basicInformationSection
                    contactInformationSection
                    professionalInformationSection
                }
                .transition(Self.profileInfoDrawerTransition)
            }
        }
    }
    
    private var profileMetadataInfoButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(Self.profileInfoDrawerAnimation) {
                showProfileMetadata.toggle()
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "info.circle")
                    .font(.system(size: 13, weight: .semibold))
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .rotationEffect(.degrees(showProfileMetadata ? 180 : 0))
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.06), in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(Color.primary.opacity(showProfileMetadata ? 0.16 : 0.1), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(showProfileMetadata ? "Hide profile details" : "Profile details")
    }
    
    @ViewBuilder
    private var personConnectionSection: some View {
        if showsPersonToPersonConnect {
            ProfileSection(title: "Connection", icon: "person.2.fill") {
                connectionActionContent
            }
        }
    }
    
    @ViewBuilder
    private var connectionActionContent: some View {
        switch connectionState {
        case .none:
            Button {
                Task { await sendConnectionRequest() }
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "person.badge.plus")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.blue)
                        .frame(width: 22, alignment: .center)
                    Text("Connect")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                    if isSendingConnection {
                        ProgressView()
                            .controlSize(.small)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isSendingConnection)
        case .pendingOutbound:
            HStack(spacing: 14) {
                Image(systemName: "clock.fill")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, alignment: .center)
                Text("Request sent")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        case .pendingInbound:
            VStack(alignment: .leading, spacing: 6) {
                Text("\(profileUser.displayName) wants to connect")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack(spacing: 12) {
                    Button("Accept") {
                        acceptIncomingConnection()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    Button("Decline", role: .cancel) {
                        declineIncomingConnection()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        case .connected:
            HStack(spacing: 14) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.green)
                    .frame(width: 22, alignment: .center)
                Text("Connected")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        }
    }
    
    // MARK: - Basic Information Section
    
    private var basicInformationSection: some View {
        ProfileSection(title: "Personal Information", icon: "person.fill") {
            VStack(spacing: 0) {
                ProfileRowView(icon: "person.fill", title: "First Name", value: profileUser.firstName ?? "", isEditing: isOwnProfile, editingValue: $firstName)
                Divider().padding(.leading, 54)
                ProfileRowView(icon: "person.fill", title: "Last Name", value: profileUser.lastName ?? "", isEditing: isOwnProfile, editingValue: $lastName)
                Divider().padding(.leading, 54)
                if isOwnProfile {
                    ProfileDateRowView(icon: "calendar", title: "Date of Birth", date: $dateOfBirth)
                    Divider().padding(.leading, 54)
                } else if let dob = profileUser.dateOfBirth {
                    ProfileRowView(icon: "calendar", title: "Date of Birth", value: formatDate(dob), isEditing: false)
                    Divider().padding(.leading, 54)
                }
                ProfileTextAreaRowView(icon: "text.alignleft", title: "Bio", text: $bio, isEditing: isOwnProfile)
            }
        }
    }
    
    // MARK: - Contact Information Section
    
    private var contactInformationSection: some View {
        ProfileSection(title: "Contact Information", icon: "phone.fill") {
            VStack(spacing: 0) {
                ProfileRowView(icon: "envelope.fill", title: "Email", value: profileUser.email, isEditing: false)
                Divider().padding(.leading, 54)
                ProfileRowView(
                    icon: "iphone",
                    title: "Mobile",
                    value: profileUser.phoneNumber ?? "",
                    isEditing: isOwnProfile,
                    editingValue: $mobileNumber,
                    keyboard: .phonePad
                )
                Divider().padding(.leading, 54)
                contactEmergencySubsection
            }
        }
    }
    
    @ViewBuilder
    private var contactEmergencySubsection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "cross.case.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, alignment: .center)
                Text("Emergency contacts")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 4)
            
            if isOwnProfile {
                ForEach(Array(emergencyRows.enumerated()), id: \.element.id) { index, row in
                    VStack(spacing: 0) {
                        HStack(alignment: .center, spacing: 14) {
                            Image(systemName: "person.crop.circle")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 22, alignment: .center)
                            Text("Contact")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(width: 100, alignment: .leading)
                            Spacer(minLength: 0)
                            Button {
                                removeEmergencyRow(id: row.id)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 6)
                        ProfileRowView(
                            icon: "person.fill",
                            title: "Name",
                            value: row.name,
                            isEditing: true,
                            editingValue: $emergencyRows[index].name
                        )
                        Divider().padding(.leading, 54)
                        ProfileRowView(
                            icon: "phone.fill",
                            title: "Number",
                            value: row.phone,
                            isEditing: true,
                            editingValue: $emergencyRows[index].phone,
                            keyboard: .phonePad
                        )
                        if index < emergencyRows.count - 1 {
                            Divider().padding(.leading, 8)
                        }
                    }
                }
                Button {
                    emergencyRows.append(EditableEmergencyContact(id: UUID(), name: "", phone: ""))
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 22, alignment: .center)
                        Text("Add emergency contact")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundStyle(.blue)
                        Spacer()
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
                } else {
                if profileUser.emergencyContacts.isEmpty {
                    HStack(spacing: 14) {
                        Spacer()
                            .frame(width: 22)
                        Text("—")
                            .font(.subheadline)
                            .foregroundStyle(.tertiary)
                        Spacer()
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                } else {
                    ForEach(Array(profileUser.emergencyContacts.enumerated()), id: \.offset) { idx, c in
                        VStack(spacing: 0) {
                            HStack {
                                Spacer()
                                    .frame(width: 8)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(c.name.isEmpty ? "—" : c.name)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    Text(c.phone.isEmpty ? "—" : c.phone)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            if idx < profileUser.emergencyContacts.count - 1 {
                                Divider()
                                    .padding(.leading, 10)
                            }
                        }
                    }
                }
            }
        }
    }
    
    private func removeEmergencyRow(id: UUID) {
        emergencyRows.removeAll { $0.id == id }
    }
    
    // MARK: - Professional Information Section
    
    private var professionalInformationSection: some View {
        ProfileSection(title: "Professional Information", icon: "briefcase.fill") {
            VStack(spacing: 0) {
                ProfileRowView(icon: "building.2.fill", title: "Company", value: profileUser.companyName ?? "", isEditing: isOwnProfile, editingValue: $companyName)
                Divider().padding(.leading, 54)
                ProfileRowView(icon: "tag.fill", title: "Department", value: profileUser.department ?? "", isEditing: isOwnProfile, editingValue: $department)
                Divider().padding(.leading, 54)
                ProfileRowView(icon: "briefcase.fill", title: "Position", value: profileUser.position ?? "", isEditing: isOwnProfile, editingValue: $position)
                Divider().padding(.leading, 54)
                if isOwnProfile {
                    ProfileDateRowView(icon: "calendar.badge.plus", title: "Start Date", date: $startDate)
                } else if let startDate = profileUser.startDate {
                    ProfileRowView(icon: "calendar.badge.plus", title: "Start Date", value: formatDate(startDate), isEditing: false)
                }
            }
        }
    }
    
    // MARK: - Helper Properties
    
    /// Text for the header pill: job title, trimmed. Own profile uses the in-editor `position` so it updates before save.
    private var headerPositionBadgeText: String? {
        let raw = isOwnProfile
            ? position
            : (profileUser.position ?? "")
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
    
    /// True when the local editor state differs from the last loaded `profileUser` (or a new avatar was picked).
    /// Avoids `onChange`-based “dirty” flags, which also fire when `resetEditingFields` applies a remote load.
    private var hasUnsavedEdits: Bool {
        guard isOwnProfile else { return false }
        if selectedImage != nil { return true }
        if !stringFieldMatches(firstName, profileUser.firstName) { return true }
        if !stringFieldMatches(lastName, profileUser.lastName) { return true }
        if !stringFieldMatches(bio, profileUser.bio) { return true }
        if !stringFieldMatches(department, profileUser.department) { return true }
        if !stringFieldMatches(position, profileUser.position) { return true }
        if !stringFieldMatches(companyName, profileUser.companyName) { return true }
        if !stringFieldMatches(mobileNumber, profileUser.phoneNumber) { return true }
        if !emergencyListMatches() { return true }
        if !optionalDatesEqualCalendarDay(dateOfBirth, profileUser.dateOfBirth) { return true }
        if !optionalDatesEqualCalendarDay(startDate, profileUser.startDate) { return true }
        return false
    }
    
    private func emergencyListMatches() -> Bool {
        let edited = emergencyRows
            .map { row in
                (row.name.trimmingCharacters(in: .whitespacesAndNewlines), row.phone.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            .filter { !$0.0.isEmpty || !$0.1.isEmpty }
        let stored = profileUser.emergencyContacts
            .map { ($0.name.trimmingCharacters(in: .whitespacesAndNewlines), $0.phone.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.0.isEmpty || !$0.1.isEmpty }
        guard edited.count == stored.count else { return false }
        return zip(edited, stored).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 }
    }
    
    private func stringFieldMatches(_ editing: String, _ stored: String?) -> Bool {
        let e = editing.trimmingCharacters(in: .whitespacesAndNewlines)
        let s = (stored ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if e.isEmpty, s.isEmpty { return true }
        return e == s
    }
    
    private func optionalDatesEqualCalendarDay(_ a: Date?, _ b: Date?) -> Bool {
        switch (a, b) {
        case (nil, nil):
            return true
        case let (x?, y?):
            return Calendar.current.isDate(x, inSameDayAs: y)
        default:
            return false
        }
    }
    
    // MARK: - Actions
    
    private func loadProfileData() async {
        // Prevent overlapping operations
        guard !isLoading else { return }
        
        isLoading = true
        defer { isLoading = false }
        
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                await loadProfile()
            }
            if !isOwnProfile {
                group.addTask {
                    await loadOtherUserScore()
                }
            }
        }
    }
    
    private func loadProfile() async {
        do {
            let fetchedUser = try await profileService.fetchUserProfile(userId: user.id)
            
            // Check if task was cancelled before updating UI
            guard !Task.isCancelled else { return }
            
            await MainActor.run {
                profileUser = fetchedUser
                resetEditingFields()
            }
        } catch {
            // Handle cancellation gracefully
            if error is CancellationError || (error as NSError).code == NSURLErrorCancelled {
                debugLog("ProfileView: Profile loading was cancelled")
                return
            }
            
            await MainActor.run {
                errorMessage = "Failed to load profile: \(error.localizedDescription)"
            }
        }
    }
    
    private func loadOtherUserScore() async {
        guard !isOwnProfile else { return }
        await MainActor.run { otherUserPoints = nil }
        let remote = await profileService.fetchUserPointsTotal(userId: user.id)
        await MainActor.run {
            if let remote {
                otherUserPoints = remote
            } else {
                otherUserPoints = gamification.totalPoints(for: user.id)
            }
        }
    }
    
    private func refreshProfile() async {
        guard !isLoading, !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        await loadProfileData()
        await statusViewModel.refresh()
    }
    
    private func refreshConnectionState() {
        guard let me = authManager.currentUser?.id else {
            connectionState = .none
            return
        }
        connectionState = UserConnectionService.shared.connectionState(viewerId: me, profileUserId: user.id)
    }

    /// Runs the async `UserPerspective.resolve` graph traversal. Result is
    /// stored in `resolvedPerspective`, which `lens` then folds in. Failures
    /// degrade silently (the bootstrap perspective remains in effect).
    private func resolvePerspective() async {
        let viewer = authManager.currentUser
        let resolved = await UserPerspective.resolve(viewer: viewer, subject: user)
        guard !Task.isCancelled else { return }
        resolvedPerspective = resolved
    }
    
    private func sendConnectionRequest() async {
        guard let me = authManager.currentUser?.id else { return }
        isSendingConnection = true
        defer { isSendingConnection = false }
        do {
            try await UserConnectionService.shared.sendConnectionRequest(from: me, to: user.id)
            refreshConnectionState()
        } catch {
            debugLog("ProfileView: connection request failed: \(error)")
            if let localized = error as? LocalizedError, let d = localized.errorDescription {
                errorMessage = d
            } else {
                errorMessage = error.localizedDescription
            }
        }
    }
    
    private func acceptIncomingConnection() {
        guard let me = authManager.currentUser?.id else { return }
        UserConnectionService.shared.markConnected(me, user.id)
        refreshConnectionState()
    }
    
    private func declineIncomingConnection() {
        guard let me = authManager.currentUser?.id else { return }
        UserConnectionService.shared.declineIncoming(from: user.id, viewerId: me)
        refreshConnectionState()
    }
    
    private func resetEditingFields() {
        firstName = profileUser.firstName ?? ""
        lastName = profileUser.lastName ?? ""
        bio = profileUser.bio ?? ""
        department = profileUser.department ?? ""
        position = profileUser.position ?? ""
        companyName = profileUser.companyName ?? ""
        dateOfBirth = profileUser.dateOfBirth
        startDate = profileUser.startDate
        mobileNumber = profileUser.phoneNumber ?? ""
        emergencyRows = profileUser.emergencyContacts.map {
            EditableEmergencyContact(id: UUID(), name: $0.name, phone: $0.phone)
        }
    }
    
    private func saveProfile() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            // Upload avatar if changed
            if let selectedImage = selectedImage {
                isUploadingAvatar = true
                defer { isUploadingAvatar = false }
                
                _ = try await profileService.uploadAvatar(userId: user.id, image: selectedImage)
            }
            
            let mobile = mobileNumber.trimmingCharacters(in: .whitespacesAndNewlines)
            if !mobile.isEmpty, !phoneNumberService.validatePhoneNumber(mobile) {
                await MainActor.run { errorMessage = "Please enter a valid mobile number" }
                return
            }
            let emergencyToSave: [UserEmergencyContact] = emergencyRows
                .map { row in
                    (
                        name: row.name.trimmingCharacters(in: .whitespacesAndNewlines),
                        phone: row.phone.trimmingCharacters(in: .whitespacesAndNewlines)
                    )
                }
                .filter { !$0.name.isEmpty || !$0.phone.isEmpty }
                .map { UserEmergencyContact(name: $0.name, phone: $0.phone) }
            
            try await profileService.updateProfile(
                userId: user.id,
                firstName: firstName.isEmpty ? nil : firstName,
                lastName: lastName.isEmpty ? nil : lastName,
                phoneNumber: mobile.isEmpty ? nil : mobile,
                emergencyContacts: emergencyToSave,
                dateOfBirth: dateOfBirth,
                bio: bio.isEmpty ? nil : bio,
                department: department.isEmpty ? nil : department,
                position: position.isEmpty ? nil : position,
                companyName: companyName.isEmpty ? nil : companyName,
                startDate: startDate
            )
            
            await MainActor.run {
                selectedImage = nil
            }
            
            await loadProfile()
            
            if isOwnProfile {
                await MainActor.run {
                    authManager.updateCurrentUser(profileUser)
                }
            }
            
        } catch {
            await MainActor.run {
                errorMessage = "Failed to save profile: \(error.localizedDescription)"
            }
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
}

// MARK: - Supporting Views

struct ProfileSection<Content: View>: View {
    let title: String
    let icon: String
    let content: Content
    
    init(title: String, icon: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.content = content()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
            
            content
                .profileCardStyle()
        }
        .padding(.horizontal, 20)
    }
}

// MARK: - Horizontal Scroll View (direction-locked to prevent vertical drag on parent)

struct HorizontalScrollView<Content: View>: View {
    let content: Content
    
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    
    var body: some View {
        HorizontalScrollViewRepresentable(content: content)
    }
}

private struct HorizontalScrollViewRepresentable<Content: View>: UIViewControllerRepresentable {
    let content: Content
    
    func makeUIViewController(context: Context) -> HorizontalScrollHostController<Content> {
        HorizontalScrollHostController(content: content)
    }
    
    func updateUIViewController(_ uiViewController: HorizontalScrollHostController<Content>, context: Context) {}
}

private class HorizontalScrollHostController<Content: View>: UIViewController {
    let content: Content
    
    init(content: Content) {
        self.content = content
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        let scrollView = UIScrollView()
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.isDirectionalLockEnabled = true
        scrollView.alwaysBounceVertical = false
        scrollView.alwaysBounceHorizontal = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        
        let hosting = UIHostingController(rootView: content)
        addChild(hosting)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(hosting.view)
        
        NSLayoutConstraint.activate([
            scrollView.contentLayoutGuide.leadingAnchor.constraint(equalTo: hosting.view.leadingAnchor),
            scrollView.contentLayoutGuide.trailingAnchor.constraint(equalTo: hosting.view.trailingAnchor),
            scrollView.contentLayoutGuide.topAnchor.constraint(equalTo: hosting.view.topAnchor),
            scrollView.contentLayoutGuide.bottomAnchor.constraint(equalTo: hosting.view.bottomAnchor),
            scrollView.frameLayoutGuide.heightAnchor.constraint(equalTo: hosting.view.heightAnchor)
        ])
        
        hosting.didMove(toParent: self)
        view.addSubview(scrollView)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            view.topAnchor.constraint(equalTo: scrollView.topAnchor),
            view.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            view.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor)
        ])
    }
}

// MARK: - Activity View (Share Sheet Wrapper)
struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]
    let applicationActivities: [UIActivity]?

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: applicationActivities)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}


