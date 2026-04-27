import SwiftUI

// ============================================================================
// PROFILE EMPLOYMENT SECTION
// ============================================================================
//
// Lens-driven render of the subject's employment graph:
//   - Current employers (`org_member` rows, scoped per ``UserLens.employmentScopeOrgId``)
//   - Employment history (`leftAt` is reserved; `org_member` is not yet
//     temporal in the schema, so this list is currently empty for everyone)
//
// Lens flags consumed:
//   - employmentVisibility       — section gate
//   - showsCurrentEmployment     — current employer rows
//   - showsEmploymentHistory     — past employer rows (self only today)
//   - employmentScopeOrgId       — sameOrg tunnels to the shared tenancy
// ============================================================================

struct ProfileEmploymentSection: View {
    @ObservedObject var viewModel: ProfileStatusViewModel
    let lens: UserLens
    let subjectDisplayName: String

    var body: some View {
        if lens.isVisible(.employment) && (lens.showsCurrentEmployment || lens.showsEmploymentHistory) {
            ProfileSection(title: "Employment", icon: "building.2.crop.circle.fill") {
                VStack(spacing: 0) {
                    statusBanner

                    if lens.showsCurrentEmployment {
                        if !viewModel.currentEmployment.isEmpty {
                            Divider().padding(.leading, 18)
                            currentList
                        }
                    }

                    if lens.showsEmploymentHistory {
                        Divider().padding(.leading, 18)
                        historyBlock
                    }
                }
            }
        }
    }

    // MARK: - Status banner

    private var statusBanner: some View {
        let employed = !viewModel.currentEmployment.isEmpty
        let icon = employed ? "checkmark.seal.fill" : "questionmark.circle"
        let tint: Color = employed ? .green : .secondary
        let title = employed
            ? (lens.isSelf ? "Employed" : "Currently employed")
            : (lens.isSelf ? "Not employed" : "No active employer")
        let detail: String = {
            if employed {
                let count = viewModel.currentEmployment.count
                if count == 1 {
                    return "1 active organization"
                }
                return "\(count) active organizations"
            }
            if lens.employmentScopeOrgId != nil {
                return "Not a member of this organization."
            }
            return lens.isSelf
                ? "Join an organization to start working with a team."
                : "\(subjectDisplayName) isn't tied to an organization here."
        }()

        return HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if viewModel.isLoading && viewModel.currentEmployment.isEmpty {
                ProgressView().controlSize(.small)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    // MARK: - Current employer rows

    private var currentList: some View {
        VStack(spacing: 0) {
            ForEach(Array(viewModel.currentEmployment.enumerated()), id: \.element.id) { index, entry in
                employmentRow(entry: entry, isPresent: true)
                if index < viewModel.currentEmployment.count - 1 {
                    Divider().padding(.leading, 60)
                }
            }
        }
    }

    // MARK: - History block

    @ViewBuilder
    private var historyBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, alignment: .center)
                Text("History")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)

            if viewModel.pastEmployment.isEmpty {
                Text("No past employment recorded.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 14)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(viewModel.pastEmployment.enumerated()), id: \.element.id) { index, entry in
                        employmentRow(entry: entry, isPresent: false)
                        if index < viewModel.pastEmployment.count - 1 {
                            Divider().padding(.leading, 60)
                        }
                    }
                }
                .padding(.bottom, 4)
            }
        }
    }

    // MARK: - Row

    private func employmentRow(entry: EmploymentEntry, isPresent: Bool) -> some View {
        HStack(alignment: .top, spacing: 14) {
            orgAvatar(entry: entry)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(entry.orgName)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    rolePill(role: entry.role)
                }
                Text(tenureLine(entry: entry, isPresent: isPresent))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }

    private func orgAvatar(entry: EmploymentEntry) -> some View {
        let size: CGFloat = 32
        return Group {
            if let url = entry.orgImageUrl, !url.isEmpty {
                AsyncImageView(url: url, size: size, cornerRadius: 8)
            } else {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.accentColor.opacity(0.18))
                    .overlay(
                        Text(initials(for: entry.orgName))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.accentColor)
                    )
            }
        }
        .frame(width: size, height: size)
    }

    private func rolePill(role: OrgRole) -> some View {
        HStack(spacing: 4) {
            Image(systemName: role.icon)
                .font(.system(size: 9, weight: .bold))
            Text(role.displayName)
                .font(.caption2.weight(.semibold))
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(Capsule().fill(Color.blue.opacity(0.14)))
        .foregroundStyle(Color.blue)
    }

    private func tenureLine(entry: EmploymentEntry, isPresent: Bool) -> String {
        let joined = Self.shortMonthYear.string(from: entry.joinedAt)
        let endLabel: String
        if let leftAt = entry.leftAt {
            endLabel = Self.shortMonthYear.string(from: leftAt)
        } else if isPresent {
            endLabel = "Present"
        } else {
            endLabel = "—"
        }
        return "\(joined) → \(endLabel)"
    }

    private func initials(for name: String) -> String {
        let words = name.split(separator: " ").prefix(2)
        return words.compactMap { $0.first.map(String.init) }.joined().uppercased()
    }

    // MARK: - Formatters

    private static let shortMonthYear: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "MMM yyyy"
        return df
    }()
}
