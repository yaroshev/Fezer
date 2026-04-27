import SwiftUI

// MARK: - Avatar trigger

struct ProfilePicker: View {
	@Binding var isWorkspaceOverlayPresented: Bool
	@ObservedObject var profileStore: ProfileContextStore
	/// When set, tap runs the handler (e.g. profile or company); long-press opens the workspace picker. When `nil`, tap opens the workspace picker (legacy).
	var onProfileTap: (() -> Void)? = nil
	var avatarSize: CGFloat = 32
	/// Shown as a small numeric badge at the top-trailing corner of the avatar (e.g. home profile FAB).
	var scorePoints: Int? = nil
	var onScoreBadgeTap: (() -> Void)? = nil

	var body: some View {
		Group {
			if let onProfileTap {
				ZStack(alignment: .topTrailing) {
					profileAvatar(profile: profileStore.activeProfile, size: avatarSize)
						.contentShape(Circle())
						.onLongPressGesture(minimumDuration: 0.5) {
							isWorkspaceOverlayPresented = true
						}
						.onTapGesture {
							onProfileTap()
						}
						.accessibilityLabel(accessibilitySummary)
						.accessibilityHint("Long press to switch workspace")
					scoreBadgeView
				}
			} else {
				ZStack(alignment: .topTrailing) {
					Button {
						isWorkspaceOverlayPresented = true
					} label: {
						profileAvatar(profile: profileStore.activeProfile, size: avatarSize)
					}
					.buttonStyle(.plain)
					.accessibilityLabel(accessibilitySummary)
					scoreBadgeView
				}
			}
		}
		.task { await profileStore.loadAvailableProfiles() }
		.accessibilityElement(children: .contain)
	}

	@ViewBuilder
	private var scoreBadgeView: some View {
		if let pts = scorePoints {
			Group {
				if let onTap = onScoreBadgeTap {
					Button(action: onTap) {
						scoreBadgeLabel(points: pts)
					}
					.buttonStyle(.plain)
					.accessibilityLabel("My score, \(pts) points")
					.accessibilityHint("Double tap to view leaderboards")
				} else {
					scoreBadgeLabel(points: pts)
						.accessibilityHidden(true)
				}
			}
			.offset(x: 6, y: -6)
			.zIndex(1)
			.allowsHitTesting(onScoreBadgeTap != nil)
		}
	}

	private func scoreBadgeLabel(points: Int) -> some View {
		Text("\(points)")
			.font(.system(size: points >= 1000 ? 8 : 9, weight: .bold))
			.monospacedDigit()
			.foregroundStyle(.white)
			.lineLimit(1)
			.minimumScaleFactor(0.65)
			.padding(.horizontal, points >= 10000 ? 3 : 4)
			.padding(.vertical, 2)
			.background(Capsule().fill(Color.accentColor))
	}

	private var accessibilitySummary: String {
		let kind = profileStore.isCompanyProfile ? "Company workspace" : "Personal workspace"
		var s = "\(kind), \(profileStore.activeProfile.displayName)"
		if let pts = scorePoints {
			s += ", score \(pts) points"
		}
		return s
	}

	private func profileAvatar(profile: AppProfile, size: CGFloat = 28) -> some View {
		Group {
			switch profile {
			case .user(let p):
				if let url = p.imageUrl {
					AsyncImageView(url: url, size: size, cornerRadius: size / 2)
				} else {
					Circle()
						.fill(Color(.tertiarySystemFill))
						.frame(width: size, height: size)
						.overlay(
							Image(systemName: "person.fill")
								.font(.system(size: size * 0.45, weight: .medium))
								.foregroundColor(.secondary)
						)
				}
			case .company(let p):
				CompanyAvatarView(company: p.company, size: size)
					.clipShape(Circle())
			}
		}
	}
}

// MARK: - Full-screen overlay (dismisses on backdrop tap only; workspace rows keep it open)

struct WorkspacePickerOverlay: View {
	/// Scrollable workspace list height cap (~4 rows); row slot includes spacing to the next divider.
	private static let workspaceListRowSlotHeight: CGFloat = 58
	private static let maxWorkspaceRowsVisible = 4
	private static var workspaceListMaxScrollHeight: CGFloat {
		CGFloat(maxWorkspaceRowsVisible) * workspaceListRowSlotHeight
	}

	@Binding var isPresented: Bool
	@ObservedObject var profileStore: ProfileContextStore
	var user: User
	var totalPoints: Int
	/// Opens score / leaderboards; typically closes the picker.
	var onScoreTap: () -> Void
	var onMyProfileTap: () -> Void
	/// Navigate to company detail for the active company umbrella; overlay should close when pushing.
	var onViewCompany: () -> Void
	var onSignOut: () -> Void
	var onOpenSettings: () -> Void
	var onNewTab: () -> Void

	var body: some View {
		GeometryReader { geo in
			let edgeInset: CGFloat = 20
			/// Keeps the scroll card clear of the bottom floating action row (~44pt pills + padding).
			let bottomFloatingActionsReserve: CGFloat = 56
			let cardMaxWidth = min(400, geo.size.width - edgeInset * 2)
			let safeHeight = geo.size.height - geo.safeAreaInsets.top - geo.safeAreaInsets.bottom
			let cardMaxHeight = min(safeHeight - edgeInset * 2 - bottomFloatingActionsReserve, 620)

			ZStack(alignment: .center) {
				// Full-screen layer: receives taps outside the card stack (ScrollView must stay smaller than the screen).
				Rectangle()
					.fill(.thinMaterial)
					.overlay {
						Color.black.opacity(0.18)
					}
					.ignoresSafeArea()
					.contentShape(Rectangle())
					.onTapGesture {
						withAnimation(.easeOut(duration: 0.2)) {
							isPresented = false
						}
					}
					.accessibilityLabel("Dismiss")
					.accessibilityAddTraits(.isButton)

				ScrollView {
					VStack(alignment: .leading, spacing: 16) {
						// MARK: My profile (account)
						VStack(alignment: .leading, spacing: 0) {
							Text("Account")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
								.frame(maxWidth: .infinity, alignment: .leading)
								.padding(.horizontal, 16)
								.padding(.top, 12)
								.padding(.bottom, 8)

							workspaceProfileHeader(user: user)
								.padding(.horizontal, 16)
								.padding(.bottom, 16)

							Divider()

							Button {
								onMyProfileTap()
								withAnimation(.easeOut(duration: 0.2)) {
									isPresented = false
								}
							} label: {
								HStack {
									Label("My profile", systemImage: "person.fill")
										.labelStyle(.titleAndIcon)
									Spacer(minLength: 8)
									Image(systemName: "chevron.right")
										.font(.caption.weight(.semibold))
										.foregroundStyle(.tertiary)
								}
								.padding(.vertical, 12)
								.padding(.horizontal, 16)
								.contentShape(Rectangle())
							}
							.buttonStyle(.plain)
							.accessibilityLabel("Open my profile")

							Divider()

							Button {
								onScoreTap()
							} label: {
								HStack {
									Label("My score", systemImage: "trophy.fill")
										.labelStyle(.titleAndIcon)
									Spacer(minLength: 8)
									Text("\(totalPoints)")
										.font(.body.weight(.semibold))
										.monospacedDigit()
										.foregroundStyle(.primary)
									Image(systemName: "chevron.right")
										.font(.caption.weight(.semibold))
										.foregroundStyle(.tertiary)
								}
								.padding(.vertical, 12)
								.padding(.horizontal, 16)
								.contentShape(Rectangle())
							}
							.buttonStyle(.plain)
							.accessibilityLabel("My score, \(totalPoints) points")
							.accessibilityHint("Double tap to view leaderboards")
						}
						.profileCardStyle()

						// MARK: Workspaces & companies
						VStack(alignment: .leading, spacing: 0) {
							Text("Workspaces")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
								.frame(maxWidth: .infinity, alignment: .leading)
								.padding(.horizontal, 16)
								.padding(.top, 12)
								.padding(.bottom, 8)

						ScrollView {
							LazyVStack(spacing: 0) {
								ForEach(Array(profileStore.availableProfiles.enumerated()), id: \.element.id) { index, profile in
									workspaceRow(
										profile: profile,
										index: index,
										total: profileStore.availableProfiles.count
									)
								}
							}
						}
						.scrollContentBackground(.hidden)
						.background(.clear)
						.frame(maxHeight: workspaceListScrollHeight(for: profileStore.availableProfiles.count))
						.clipped()

							Divider()

							Button {
								Task { await profileStore.createCompany() }
							} label: {
								HStack(spacing: 10) {
									Image(systemName: "plus.rectangle.on.folder.fill")
										.font(.body.weight(.semibold))
									Text("Create company")
										.font(.body.weight(.semibold))
									Spacer(minLength: 8)
								}
								.foregroundStyle(Color.accentColor)
								.padding(.vertical, 12)
								.padding(.horizontal, 14)
								.frame(maxWidth: .infinity, alignment: .leading)
								.background(
									RoundedRectangle(cornerRadius: 10, style: .continuous)
										.fill(Color.accentColor.opacity(0.12))
								)
								.overlay(
									RoundedRectangle(cornerRadius: 10, style: .continuous)
										.strokeBorder(Color.accentColor.opacity(0.35), lineWidth: 1)
								)
							}
							.buttonStyle(.plain)
							.disabled(profileStore.isCreatingCompany)
							.opacity(profileStore.isCreatingCompany ? 0.55 : 1)
							.padding(.vertical, 10)
							.padding(.horizontal, 12)
						}
						.profileCardStyle()
					}
					.padding(20)
					.frame(maxWidth: cardMaxWidth, alignment: .leading)
				}
				.scrollContentBackground(.hidden)
				.background(.clear)
				.frame(maxWidth: cardMaxWidth, maxHeight: cardMaxHeight, alignment: .center)
			}
			.overlay(alignment: .bottom) {
				workspacePickerBottomFloatingActions(
					cardContentWidth: cardMaxWidth - 40,
					safeBottomInset: geo.safeAreaInsets.bottom
				)
			}
			.frame(width: geo.size.width, height: geo.size.height, alignment: .center)
		}
		.transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .center)))
	}

	@ViewBuilder
	private func workspacePickerBottomFloatingActions(cardContentWidth: CGFloat, safeBottomInset: CGFloat) -> some View {
		HStack(spacing: 8) {
			workspacePickerFloatingPill(
				title: "Sign Out",
				systemImage: "rectangle.portrait.and.arrow.right",
				isDestructive: true
			) {
				dismissAndRun(onSignOut)
			}
			workspacePickerFloatingPill(
				title: "Settings",
				systemImage: "gearshape.fill",
				isDestructive: false
			) {
				dismissAndRun(onOpenSettings)
			}
			workspacePickerFloatingPill(
				title: "New Tab",
				systemImage: "plus.rectangle.on.rectangle",
				isDestructive: false
			) {
				dismissAndRun(onNewTab)
			}
		}
		.frame(maxWidth: cardContentWidth)
		.frame(maxWidth: .infinity)
		.padding(.bottom, safeBottomInset + 20)
	}

	private func dismissAndRun(_ action: @escaping () -> Void) {
		withAnimation(.easeOut(duration: 0.2)) {
			isPresented = false
		}
		action()
	}

	@ViewBuilder
	private func workspacePickerFloatingPill(
		title: String,
		systemImage: String,
		isDestructive: Bool,
		action: @escaping () -> Void
	) -> some View {
		if isDestructive {
			Button(role: .destructive, action: action) {
				pickerFloatingPillLabel(title: title, systemImage: systemImage)
			}
			.buttonStyle(WorkspacePickerFloatingPillButtonStyle())
		} else {
			Button(action: action) {
				pickerFloatingPillLabel(title: title, systemImage: systemImage)
			}
			.buttonStyle(WorkspacePickerFloatingPillButtonStyle())
		}
	}

	private func pickerFloatingPillLabel(title: String, systemImage: String) -> some View {
		Label(title, systemImage: systemImage)
			.labelStyle(.titleAndIcon)
			.font(.subheadline.weight(.semibold))
			.imageScale(.small)
			.lineLimit(1)
			.minimumScaleFactor(0.7)
			.frame(maxWidth: .infinity)
			.padding(.vertical, 10)
			.padding(.horizontal, 6)
	}

	/// Caps the workspace list at four rows of scroll; shorter lists only use the height they need.
	private func workspaceListScrollHeight(for profileCount: Int) -> CGFloat {
		guard profileCount > 0 else { return 0 }
		let contentHeight = CGFloat(profileCount) * Self.workspaceListRowSlotHeight
		return min(Self.workspaceListMaxScrollHeight, contentHeight)
	}

	@ViewBuilder
	private func workspaceRow(profile: AppProfile, index: Int, total: Int) -> some View {
		let isSelected = profile.id == profileStore.activeProfile.id
		let isCompany = profile.profileType == .company

		HStack(alignment: .center, spacing: 8) {
			Button {
				profileStore.switchTo(profile)
			} label: {
				HStack {
					profileMenuItem(profile: profile)
					Spacer(minLength: 8)
				}
				.padding(.vertical, 10)
				.padding(.leading, 16)
				.contentShape(Rectangle())
			}
			.buttonStyle(.plain)

			if isCompany, isSelected {
				Button {
					onViewCompany()
					withAnimation(.easeOut(duration: 0.2)) {
						isPresented = false
					}
				} label: {
					HStack(spacing: 5) {
						Text("View")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.primary)
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
					.padding(.vertical, 10)
					.padding(.leading, 4)
					.contentShape(Rectangle())
				}
				.buttonStyle(.plain)
				.accessibilityLabel("View company")
			}

			if isSelected {
				Image(systemName: "checkmark.circle.fill")
					.font(.body.weight(.semibold))
					.foregroundStyle(.tint)
					.accessibilityLabel("Selected")
			}
		}
		.padding(.trailing, 16)

		if index < total - 1 {
			Divider()
				.padding(.leading, 16)
		}
	}

	private func workspaceProfileHeader(user: User) -> some View {
		HStack(alignment: .center, spacing: 14) {
			Group {
				if let url = user.fullAvatarUrl {
					AsyncImageView(url: url, size: 56, cornerRadius: 28)
				} else {
					Circle()
						.fill(Color(.tertiarySystemFill))
						.frame(width: 56, height: 56)
						.overlay(
							Image(systemName: "person.fill")
								.font(.system(size: 26, weight: .medium))
								.foregroundColor(.secondary)
						)
				}
			}

			VStack(alignment: .leading, spacing: 6) {
				Text(user.displayName)
					.font(.title3.weight(.semibold))
					.foregroundStyle(.primary)
				Text(user.role.displayName)
					.font(.caption.weight(.medium))
					.foregroundStyle(workspaceRoleColor(for: user.role))
					.padding(.horizontal, 8)
					.padding(.vertical, 3)
					.background(Capsule().fill(workspaceRoleColor(for: user.role).opacity(0.15)))
				if let companyName = user.companyName, !companyName.isEmpty {
					Text(companyName)
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				Text(user.email)
					.font(.caption2)
					.foregroundStyle(.tertiary)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		}
	}

	private func workspaceRoleColor(for role: User.UserRole) -> Color {
		switch role {
		case .developer: return .indigo
		case .user: return .blue
		}
	}

	@ViewBuilder
	private func profileMenuItem(profile: AppProfile) -> some View {
		HStack(spacing: 12) {
			profileRowAvatar(profile: profile, size: 28)
			VStack(alignment: .leading, spacing: 2) {
				Text(profile.displayName)
					.font(.body)
					.foregroundStyle(.primary)
				Text(profile.profileType == .company ? "Company workspace" : "Personal")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
	}

	private func profileRowAvatar(profile: AppProfile, size: CGFloat) -> some View {
		Group {
			switch profile {
			case .user(let p):
				if let url = p.imageUrl {
					AsyncImageView(url: url, size: size, cornerRadius: size / 2)
				} else {
					Circle()
						.fill(Color(.tertiarySystemFill))
						.frame(width: size, height: size)
						.overlay(
							Image(systemName: "person.fill")
								.font(.system(size: size * 0.45, weight: .medium))
								.foregroundColor(.secondary)
						)
				}
			case .company(let p):
				CompanyAvatarView(company: p.company, size: size)
					.clipShape(Circle())
			}
		}
	}
}

// MARK: - Workspace picker bottom floating actions

private struct WorkspacePickerFloatingPillButtonStyle: ButtonStyle {
	@Environment(\.colorScheme) private var colorScheme

	func makeBody(configuration: Configuration) -> some View {
		configuration.label
			.opacity(configuration.isPressed ? 0.88 : 1)
			.background {
				Capsule(style: .continuous)
					.fill(.ultraThinMaterial)
			}
			.background {
				Capsule(style: .continuous)
					.fill(Color(.systemBackground).opacity(colorScheme == .dark ? 0.22 : 0.5))
			}
			.clipShape(Capsule(style: .continuous))
			.compositingGroup()
			.shadow(color: .black.opacity(colorScheme == .dark ? 0.42 : 0.12), radius: 12, x: 0, y: 4)
	}
}
