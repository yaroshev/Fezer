import SwiftUI

struct WhenContainer: View {
    let events: [EventRecord]
    @Binding var isExpanded: Bool
    var onExpand: () -> Void

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            if events.isEmpty {
                emptyState
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(events.prefix(5).enumerated()), id: \.element.id) { idx, event in
                        if idx > 0 {
                            timelineConnector
                        }
                        EventTimelineRow(event: event)
                    }
                }
            }
        } label: {
            Label("When", systemImage: "clock")
                .font(.headline)
                .foregroundStyle(.orange)
        }
    }

    private var emptyState: some View {
        HStack(spacing: 10) {
            Image(systemName: "clock")
                .foregroundStyle(.tertiary)
            Text("No events recorded")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
    }

    private var timelineConnector: some View {
        HStack {
            Rectangle()
                .fill(Color(.tertiarySystemFill))
                .frame(width: 2, height: 12)
                .padding(.leading, 15)
            Spacer()
        }
    }
}

struct EventTimelineRow: View {
    let event: EventRecord

    @State private var actorName: String?

    private var displayIcon: String { event.toolAction.icon }
    private var displayLabel: String { event.actionDescription }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: displayIcon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 30, height: 30)
                .background(Color.secondary.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(displayLabel)
                    .font(.subheadline.weight(.medium))

                HStack(spacing: 4) {
                    if let name = actorName {
                        Text(name)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("·")
                            .font(.caption)
                            .foregroundStyle(.quaternary)
                    }

                    Text(event.occurredAt, format: .relative(presentation: .named))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }

                if let loc = event.eventLocation {
                    HStack(spacing: 3) {
                        Image(systemName: "mappin")
                            .font(.system(size: 8))
                        Text(loc)
                            .font(.caption2)
                    }
                    .foregroundStyle(.tertiary)
                }

                if let notes = event.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .task(id: event.actorId) {
            guard let uid = event.actorId, actorName == nil else { return }
            if let user = try? await ProfileService.shared.fetchUserProfile(userId: uid) {
                actorName = user.displayName
            }
        }
    }
}
