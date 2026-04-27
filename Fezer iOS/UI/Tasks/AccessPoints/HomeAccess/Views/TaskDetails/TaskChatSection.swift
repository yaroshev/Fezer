import SwiftUI
import UIKit

struct TaskChatSection: View {
    @ObservedObject var viewModel: TaskDetailViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if viewModel.taskUpdates.isEmpty {
                emptyActivityState
            } else {
                ForEach(groupedMessages(), id: \._id) { group in
                    let messages = group.messages
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(messages.indices, id: \.self) { idx in
                            let update = messages[idx]
                            let isCurrentUser = update.actorIdForChat.map { viewModel.isCurrentUser($0) } ?? false
                            let showAvatar = idx == messages.count - 1
                            let showName = idx == 0
                            SocialActivityCard(update: update, viewModel: viewModel, showAvatar: showAvatar, showName: showName, isCurrentUser: isCurrentUser)
                                .id(update.id)
                        }
                        Spacer(minLength: 16)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .padding(.top, 4)
        .padding(.bottom, 8)
    }

    private var emptyActivityState: some View {
        VStack(spacing: 12) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 48))
                .foregroundStyle(.secondary.opacity(0.85))
            Text("No activity yet")
                .font(.headline)
                .foregroundColor(.primary)
            Text("Be the first to comment on this task")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    // Group consecutive messages by sender while preserving chronological order
    private struct MessageGroup {
        let _id: String
        let messages: [Evt]
    }

    private func groupedMessages() -> [MessageGroup] {
        var groups: [MessageGroup] = []
        var buffer: [Evt] = []
        var lastSender: UUID? = nil

        for update in viewModel.taskUpdates { // already sorted ascending
            if update.updateDisplay == .comment {
                if lastSender == nil || update.actorIdForChat == lastSender {
                    buffer.append(update)
                    lastSender = update.actorIdForChat
                } else {
                    if !buffer.isEmpty {
                        let gid = "c-\(buffer.first!.id.uuidString)-\(buffer.last!.id.uuidString)"
                        groups.append(MessageGroup(_id: gid, messages: buffer))
                        buffer.removeAll()
                    }
                    buffer = [update]
                    lastSender = update.actorIdForChat
                }
            } else {
                if !buffer.isEmpty {
                    let gid = "c-\(buffer.first!.id.uuidString)-\(buffer.last!.id.uuidString)"
                    groups.append(MessageGroup(_id: gid, messages: buffer))
                    buffer.removeAll()
                    lastSender = nil
                }
                let gid = "n-\(update.id.uuidString)"
                groups.append(MessageGroup(_id: gid, messages: [update]))
            }
        }
        if !buffer.isEmpty {
            let gid = "c-\(buffer.first!.id.uuidString)-\(buffer.last!.id.uuidString)"
            groups.append(MessageGroup(_id: gid, messages: buffer))
        }
        return groups
    }
}

// MARK: - Social Activity Card Component (comments and updates)
struct SocialActivityCard: View {
    let update: Evt
    let viewModel: TaskDetailViewModel
    let showAvatar: Bool
    let showName: Bool
    let isCurrentUser: Bool

    @Environment(\.colorScheme) private var colorScheme

    @State private var showingFullContent = false
    @State private var isEditing = false
    @State private var editedText: String = ""
    @State private var showActions = false
    @State private var userAvatarUrl: String? = nil
    @State private var userName: String = ""

    var body: some View {
        Group {
            if update.updateDisplay == .comment {
                chatBubble
            } else {
                standardCard
            }
        }
        .task {
            if userAvatarUrl == nil || userName.isEmpty, let uid = update.actorId {
                if let user = await viewModel.fetchUserIfNeeded(userId: uid) {
                    userAvatarUrl = user.fullAvatarUrl
                    userName = user.displayName
                }
            }
        }
        .confirmationDialog("Message", isPresented: $showActions, titleVisibility: .visible) {
            if isCurrentUser && update.updateDisplay == .comment {
                Button("Edit") { editedText = update.content ?? ""; isEditing = true }
                Button("Delete", role: .destructive) { Task { await viewModel.deleteComment(update) } }
            }
            Button(viewModel.isPinned(update.id) ? "Unpin" : "Pin") { viewModel.togglePin(update, for: TaskDetailContext.currentTask) }
            if let content = update.content, !content.isEmpty {
                Button("Copy") { UIPasteboard.general.string = content }
            }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: $isEditing) {
            NavigationStack {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Edit message").font(.headline)
                    TextEditor(text: $editedText)
                        .font(.body)
                        .frame(minHeight: 120)
                        .padding(8)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.2)))
                    Spacer()
                }
                .padding()
                .navigationBarItems(leading: Button("Cancel") { isEditing = false }, trailing: Button("Save") {
                    let text = editedText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !text.isEmpty else { isEditing = false; return }
                    Task { await viewModel.updateComment(update, newContent: text) }
                    isEditing = false
                })
            }
            .presentationDetents([.height(260)])
        }
    }

    private var chatBubble: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if !isCurrentUser, showAvatar {
                AsyncImageView(
                    url: userAvatarUrl,
                    size: 32,
                    cornerRadius: 16,
                    initials: update.actorIdForChat.map { viewModel.getUserInitials($0) } ?? "?",
                    initialsTextColor: .white,
                    initialsFill: AnyShapeStyle(Color.gray.opacity(0.45))
                )
            } else if isCurrentUser {
                Spacer(minLength: 40)
            }

            VStack(alignment: isCurrentUser ? .trailing : .leading, spacing: 4) {
                if showName {
                    Text(isCurrentUser ? "You" : userName)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .padding(isCurrentUser ? .trailing : .leading, 4)
                }
                if let content = update.content, !content.isEmpty {
                    Text(content)
                        .font(.system(size: 16))
                        .foregroundColor(isCurrentUser ? .white : .primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(isCurrentUser ? Color.blue : incomingBubbleFill)
                        )
                        .contextMenu {
                            if isCurrentUser { Button("Edit") { editedText = content; isEditing = true } }
                            Button("Copy") { UIPasteboard.general.string = content }
                            if isCurrentUser { Button("Delete", role: .destructive) { Task { await viewModel.deleteComment(update) } } }
                            Button(viewModel.isPinned(update.id) ? "Unpin" : "Pin") { viewModel.togglePin(update, for: TaskDetailContext.currentTask) }
                        }
                        .onLongPressGesture { showActions = true }
                }
                if let raw = update.photoUrl?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
                    TaskChatResolvedAttachmentImage(raw: raw)
                        .frame(maxWidth: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                HStack(spacing: 4) {
                    Text(viewModel.relativeTimeString(update.occurredAt))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    if isCurrentUser { Image(systemName: "checkmark").font(.caption2).foregroundColor(.secondary) }
                    if viewModel.isPinned(update.id) { Image(systemName: "pin.fill").font(.caption2).foregroundColor(.secondary) }
                }
            }

            if isCurrentUser, showAvatar {
                AsyncImageView(
                    url: userAvatarUrl,
                    size: 32,
                    cornerRadius: 16,
                    initials: update.actorIdForChat.map { viewModel.getUserInitials($0) } ?? "?",
                    initialsTextColor: .white,
                    initialsFill: AnyShapeStyle(Color.gray.opacity(0.45))
                )
            } else if !isCurrentUser {
                Spacer(minLength: 40)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    /// Dark mode: `systemGray5` on grouped background is too low-contrast; tertiary fill reads clearly as a bubble.
    private var incomingBubbleFill: Color {
        colorScheme == .dark ? Color(.tertiarySystemFill) : Color(.systemGray5)
    }

    private var standardCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    AsyncImageView(
                        url: userAvatarUrl,
                        size: 32,
                        cornerRadius: 16,
                        initials: update.actorIdForChat.map { viewModel.getUserInitials($0) } ?? "?",
                        initialsTextColor: .white,
                        initialsFill: AnyShapeStyle(Color.gray.opacity(0.45))
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(userName.isEmpty ? (update.actorIdForChat.map { viewModel.getUserName($0) } ?? "Unknown") : userName)
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)
                            updateTypeBadge
                        }
                        Text(viewModel.relativeTimeString(update.occurredAt))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: update.updateDisplay?.icon ?? "ellipsis.circle")
                        .font(.caption)
                        .foregroundColor(.blue)
                        .padding(6)
                        .background(Color.blue.opacity(0.1))
                        .clipShape(Circle())
                }
				if let content = update.content, !content.isEmpty {
					contentSection(content)
				} else if update.updateDisplay == .progress, let val = update.newValue {
					contentSection("Progress updated to \(val)%")
                }
                if let photoUrl = update.photoUrl {
                    photoAttachment(photoUrl)
                }
                if let hours = update.hoursLoggedValue {
                    hoursLoggedSection(hours)
                }
            }
            .padding(16)
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        }
        .padding(.horizontal, 12)
    }

    private var updateTypeBadge: some View {
        Text(update.updateDisplay?.displayName ?? "Update")
            .font(.caption2)
            .fontWeight(.medium)
            .padding(.horizontal, 12)
            .padding(.vertical, 2)
            .background(Color.blue.opacity(0.15))
            .foregroundColor(.blue)
            .cornerRadius(4)
    }

    private func contentSection(_ content: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            let truncatedContent = showingFullContent ? content : String(content.prefix(150))
            Text(truncatedContent)
                .font(.body)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
            if content.count > 150 && !showingFullContent {
                Button("Show more") {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showingFullContent = true
                    }
                }
                .font(.caption)
                .foregroundColor(.blue)
            }
        }
    }

    private func photoAttachment(_ photoUrl: String) -> some View {
        TaskChatResolvedAttachmentImage(raw: photoUrl)
            .frame(maxHeight: 200)
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func hoursLoggedSection(_ hours: Double) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "clock")
                .font(.caption)
                .foregroundColor(.blue)
            Text("\(hours, specifier: "%.1f") hours logged")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.blue)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.blue.opacity(0.1))
        .cornerRadius(6)
    }
}

// MARK: - Attachment image (storage path or public URL)

/// `photoUrl` on task events is often a **storage object path**, not an `https://` URL — resolve like Plan history thumbnails.
private struct TaskChatResolvedAttachmentImage: View {
    let raw: String

    @State private var resolvedURLString: String?
    @State private var resolveFailed = false

    var body: some View {
        Group {
            if resolveFailed {
                failureChrome
            } else if let resolvedURLString, let u = URL(string: resolvedURLString) {
                AsyncImage(url: u) { phase in
                    switch phase {
                    case .empty:
                        loadingChrome
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                    case .failure:
                        failureChrome
                    @unknown default:
                        EmptyView()
                    }
                }
            } else {
                loadingChrome
            }
        }
        .task(id: raw) {
            resolveFailed = false
            resolvedURLString = nil
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                resolveFailed = true
                return
            }
            if let s = await PlanHistoryAttachmentURLResolver.bestURLString(for: trimmed) {
                resolvedURLString = s
            } else if let url = URL(string: trimmed),
                      let scheme = url.scheme?.lowercased(),
                      scheme == "http" || scheme == "https" {
                resolvedURLString = trimmed
            } else {
                resolveFailed = true
            }
        }
    }

    private var loadingChrome: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Color(.systemGray5))
            .frame(height: 120)
            .overlay {
                ProgressView()
                    .tint(.gray)
            }
    }

    private var failureChrome: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Color(.tertiarySystemFill))
            .frame(height: 120)
            .overlay {
                Image(systemName: "photo")
                    .font(.system(size: 28))
                    .foregroundStyle(.tertiary)
            }
    }
}


