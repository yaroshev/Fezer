import SwiftUI

struct HomeProfileHeaderView: View {
	@ObservedObject var profileStore: ProfileContextStore
	var totalPoints: Int
	@Binding var showScoreSheet: Bool
	var onProfileTap: () -> Void = {}

	var body: some View {
		HStack(spacing: 12) {
			scorePill
			Spacer(minLength: 0)
			profileTrigger
		}
		.padding(.vertical, 4)
		.task { await profileStore.loadAvailableProfiles() }
	}

	// MARK: - Score Pill

	private var scorePill: some View {
		Button {
			showScoreSheet = true
		} label: {
			HStack(spacing: 6) {
				Text("\(totalPoints)")
					.font(.system(size: 16, weight: .semibold))
					.monospacedDigit()
				Text("My Score")
					.font(.system(size: 14, weight: .medium))
					.foregroundColor(.secondary)
			}
			.padding(.horizontal, 18)
			.padding(.vertical, 12)
			.background(
				RoundedRectangle(cornerRadius: 20, style: .continuous)
					.fill(Color(.secondarySystemGroupedBackground))
			)
			.overlay(
				RoundedRectangle(cornerRadius: 20, style: .continuous)
					.strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
			)
		}
		.buttonStyle(.plain)
	}

	// MARK: - Profile Trigger

	private var profileTrigger: some View {
		Menu {
			// Personal profile first
			if let userProfile = profileStore.availableProfiles.first(where: { $0.profileType == .user }) {
				Button {
					profileStore.switchTo(userProfile)
				} label: {
					profileMenuItem(profile: userProfile)
				}
			}
			// Separator before companies
			if profileStore.availableProfiles.contains(where: { $0.profileType == .company }) {
				Divider()
			}
			// Company profiles
			ForEach(profileStore.availableProfiles.filter { $0.profileType == .company }, id: \.id) { profile in
				Button {
					profileStore.switchTo(profile)
				} label: {
					profileMenuItem(profile: profile)
				}
			}
			Divider()
			Button { onProfileTap() } label: {
				Label("Profile", systemImage: "person.fill")
			}
			Divider()
			Button {
				Task { await AuthManager.shared.signOut() }
			} label: {
				Label("Add account", systemImage: "person.badge.plus")
			}
		} label: {
			profileAvatar(profile: profileStore.activeProfile)
		}
		.menuStyle(.borderlessButton)
	}

	@ViewBuilder
	private func profileMenuItem(profile: AppProfile) -> some View {
		HStack(spacing: 12) {
			profileAvatar(profile: profile, size: 28)
			Text(profile.displayName)
		}
	}

	private func profileAvatar(profile: AppProfile, size: CGFloat = 32) -> some View {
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
