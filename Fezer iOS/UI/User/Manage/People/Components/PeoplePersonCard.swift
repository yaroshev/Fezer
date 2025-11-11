import SwiftUI

struct PeoplePersonCard: View {
	let user: User
	let status: PeopleDashboardViewModel.PersonStatus?
	let teams: [Team]
	let company: Company?

	let onAvatarTap: () -> Void
	let onCardTap: () -> Void

	init(
		user: User,
		status: PeopleDashboardViewModel.PersonStatus?,
		teams: [Team],
		company: Company?,
		onAvatarTap: @escaping () -> Void,
		onCardTap: @escaping () -> Void
	) {
		self.user = user
		self.status = status
		self.teams = teams
		self.company = company
		self.onAvatarTap = onAvatarTap
		self.onCardTap = onCardTap
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			HStack(alignment: .top, spacing: 14) {
				Button(action: onAvatarTap) {
					avatar
				}
				.buttonStyle(.plain)

				VStack(alignment: .leading, spacing: 6) {
					if let positionLabel = positionLabel {
						Label(positionLabel, systemImage: "briefcase.fill")
							.font(.caption.weight(.medium))
							.foregroundColor(.secondary)
							.labelStyle(.titleAndIcon)
							.imageScale(.small)
					}

					Text(user.displayName)
						.font(.headline)
						.foregroundColor(.primary)
						.lineLimit(1)

					if let email = trimmedEmail {
						Text(email)
							.font(.caption)
							.foregroundColor(.secondary)
							.lineLimit(1)
					}

					if let company {
						Label(company.name, systemImage: "building.2")
							.font(.caption)
							.foregroundColor(.secondary)
							.lineLimit(1)
					}

					if let tag = teamTag {
						Text(tag)
							.font(.caption)
							.foregroundColor(.secondary)
					}

					statusLabel
				}

				Spacer()

				Image(systemName: "chevron.right")
					.font(.subheadline.weight(.semibold))
					.foregroundColor(Color(UIColor.tertiaryLabel))
			}

		}
		.padding(14)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(Color(.secondarySystemBackground))
		.clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
		.onTapGesture {
			onCardTap()
		}
	}

	private var avatar: some View {
		Group {
			if let urlString = user.fullAvatarUrl, let url = URL(string: urlString) {
				AsyncImage(url: url) { phase in
					switch phase {
					case .success(let image):
						image
							.resizable()
							.scaledToFill()
					case .empty:
						placeholderAvatar
					case .failure:
						placeholderAvatar
					@unknown default:
						placeholderAvatar
					}
				}
				.frame(width: 56, height: 56)
				.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
			} else {
				placeholderAvatar
			}
		}
	}

	private var placeholderAvatar: some View {
		let initials: String = {
			let first = user.firstName?.first.map(String.init) ?? ""
			let last = user.lastName?.first.map(String.init) ?? ""
			let base = (first + last)
			return base.isEmpty ? "•" : base
		}()

		return ZStack {
			RoundedRectangle(cornerRadius: 12, style: .continuous)
				.fill(Color(.systemGray5))
				.frame(width: 56, height: 56)
			Text(initials.uppercased())
				.font(.title3.weight(.bold))
				.foregroundColor(.secondary)
		}
	}

	private var statusLabel: some View {
		let text = status?.summary ?? "Not clocked in"
		let isActive = status?.isClockedIn ?? false

		return HStack(spacing: 6) {
			Image(systemName: isActive ? "bolt.fill" : "moon.zzz.fill")
				.font(.caption2)
				.foregroundColor(isActive ? .green : .secondary)
			Text(text)
				.font(.caption)
				.foregroundColor(isActive ? .green : .secondary)
				.lineLimit(2)
				.multilineTextAlignment(.leading)
		}
	}

	private var positionLabel: String? {
		let trimmed = user.position?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
		return trimmed.isEmpty ? nil : trimmed
	}

	private var trimmedEmail: String? {
		let email = user.email.trimmingCharacters(in: .whitespacesAndNewlines)
		return email.isEmpty ? nil : email
	}

	private var teamTag: String? {
		guard let primary = teams.first else { return nil }
		let extra = teams.count - 1
		if extra > 0 {
			return "\(primary.name)  •  +\(extra)"
		}
		return primary.name
	}
}

