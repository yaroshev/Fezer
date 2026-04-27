import SwiftUI

/// Shown when a user scans a company tool they don't have access to.
/// Displays public metadata and offers a path forward: request to join or dismiss.
struct RestrictedToolCardView: View {
    let resolved: ResolvedScannedTool
    let onRequestJoin: () -> Void
    let onDismiss: () -> Void

    @State private var isRequesting = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().padding(.horizontal, 16)
            details
            Divider().padding(.horizontal, 16)
            actions
        }
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.orange.opacity(0.3), lineWidth: 1)
        )
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.15))
                    .frame(width: 44, height: 44)
                Image(systemName: "lock.fill")
                    .font(.title3)
                    .foregroundStyle(.orange)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(resolved.tool_name ?? "Unknown Tool")
                    .font(.headline)
                    .lineLimit(1)

                if let status = resolved.itemStatus {
                    Text(status.displayName)
                        .font(.caption)
                        .foregroundStyle(statusColor(status))
                }
            }

            Spacer()

            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
    }

    // MARK: - Details

    private var details: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let companyName = resolved.company_name {
                detailRow(icon: "building.2.fill", label: "Owned by", value: companyName)
            }

            if resolved.is_personal == true {
                detailRow(icon: "person.fill", label: "Type", value: "Personal tool")
            }

            if let assigneeName = resolved.assigned_to_name, !assigneeName.trimmingCharacters(in: .whitespaces).isEmpty {
                detailRow(icon: "person.circle", label: "Assigned to", value: assigneeName)
            }

            if resolved.pending_join_request == true {
                HStack(spacing: 8) {
                    Image(systemName: "clock.fill")
                        .foregroundStyle(.orange)
                        .font(.caption)
                    Text("You have a pending join request")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(16)
    }

    private func detailRow(icon: String, label: String, value: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 20)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.medium))
        }
    }

    // MARK: - Actions

    private var actions: some View {
        VStack(spacing: 10) {
            if resolved.is_personal == true {
                Text("This is a personal tool. Only the owner can share it with you.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
            } else if resolved.pending_join_request == true {
                Text("Your request is being reviewed by a team admin.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
            } else if resolved.company_name != nil {
                Button(action: onRequestJoin) {
                    HStack(spacing: 8) {
                        Image(systemName: "person.badge.plus")
                        Text("Request to Join \(resolved.company_name ?? "")")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(Color.accentColor)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .padding(.horizontal, 16)
            }
        }
        .padding(.vertical, 14)
    }

    private func statusColor(_ status: ItemStatus) -> Color {
        switch status {
        case .available:   return .green
        case .checkedOut:  return .orange
        case .maintenance: return .red
        case .lost:        return .gray
        case .low:         return .orange
        }
    }
}
