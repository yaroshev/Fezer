import SwiftUI

struct PersonRowView: View {
	let user: User
	var showsChevron: Bool = true
	var statusText: String? = nil

	var body: some View {
		HStack(spacing: 12) {
			avatar
			VStack(alignment: .leading, spacing: 4) {
				HStack(spacing: 8) {
					Text(user.displayName)
						.font(.subheadline)
						.fontWeight(.semibold)
				}
				Text(user.email)
					.font(.caption)
					.foregroundColor(.secondary)
				if let statusText = statusText, !statusText.isEmpty {
					Text(statusText)
						.font(.caption2)
						.foregroundColor(.secondary)
				}
				if let company = user.companyName, !company.isEmpty {
					Text(company)
						.font(.caption2)
						.foregroundColor(.secondary)
				}
			}
			Spacer()
			if showsChevron {
				Image(systemName: "chevron.right")
					.font(.caption)
					.foregroundColor(Color(UIColor.tertiaryLabel))
			}
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 10)
	}

	private var avatar: some View {
		Group {
			if let urlString = user.fullAvatarUrl, let url = URL(string: urlString) {
				AsyncImage(url: url) { phase in
					switch phase {
					case .success(let image): image.resizable().scaledToFill()
					case .failure(_): placeholder
					case .empty: placeholder
					@unknown default: placeholder
				}
				}
				.frame(width: 40, height: 40)
				.clipShape(RoundedRectangle(cornerRadius: 8))
			} else { placeholder }
		}
	}

	private var placeholder: some View {
		let initials: String = {
			let f = user.firstName?.first.map(String.init) ?? ""
			let l = user.lastName?.first.map(String.init) ?? ""
			let base = (f + l)
			return base.isEmpty ? "•" : base
		}()
		return ZStack {
			RoundedRectangle(cornerRadius: 8)
				.fill(Color(.systemGray5))
				.frame(width: 40, height: 40)
			Text(initials.uppercased())
				.font(.caption)
				.fontWeight(.bold)
				.foregroundColor(.secondary)
		}
	}
}


