import SwiftUI

struct AIChatView: View {
    let user: User
    @StateObject private var vm: AIChatViewModel
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var input: String = ""
    @State private var showChatPicker: Bool = false
    @State private var showRenameSheet: Bool = false
    @State private var renameText: String = ""
    @State private var pendingDeleteChat: Chat?
    @State private var showDeleteConfirmation: Bool = false
    @State private var bannerMessage: String?
    @State private var bannerTask: Task<Void, Never>?
    
    init(user: User) {
        self.user = user
        _vm = StateObject(wrappedValue: AIChatViewModel(user: user))
    }
    
    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                regularLayout
            } else {
                compactLayout
            }
        }
        .task { await vm.loadInitialState() }
        .onChange(of: vm.errorMessage) { message in
            guard let message else { return }
            bannerTask?.cancel()
            bannerMessage = message
            vm.errorMessage = nil
            bannerTask = Task {
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                if Task.isCancelled { return }
                await MainActor.run {
                    bannerMessage = nil
                    bannerTask = nil
                }
            }
        }
        .confirmationDialog(
            "Delete Chat?",
            isPresented: $showDeleteConfirmation,
            presenting: pendingDeleteChat
        ) { chat in
            Button("Delete Chat", role: .destructive) {
                Task {
                    await vm.deleteChat(chatId: chat.id)
                    await MainActor.run {
                        pendingDeleteChat = nil
                    }
                }
            }
        } message: { _ in
            Text("This removes the entire conversation history.")
        }
        .sheet(isPresented: $showRenameSheet) { renameSheet }
        .sheet(isPresented: $showChatPicker) {
            ChatListSheet(
                vm: vm,
                onCreate: { title in
                    if let _ = await vm.createChat(initialTitle: title) {
                        await MainActor.run { showChatPicker = false }
                        return true
                    }
                    return false
                },
                onSelect: { chat in
                    Task {
                        await vm.selectChat(chat)
                        showChatPicker = false
                    }
                },
                onDelete: { chat in
                    pendingDeleteChat = chat
                    showDeleteConfirmation = true
                },
                onDismiss: { showChatPicker = false }
            )
        }
        .overlay(alignment: .top) {
            if let bannerMessage {
                ErrorBanner(message: bannerMessage)
                    .padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.9), value: bannerMessage)
        .onDisappear {
            bannerTask?.cancel()
            bannerTask = nil
        }
    }
    
    private var regularLayout: some View {
        NavigationSplitView {
            ChatSidebar(
                vm: vm,
                onCreate: { title in
                    await vm.createChat(initialTitle: title) != nil
                },
                onSelect: { chat in
                    Task { await vm.selectChat(chat) }
                },
                onDelete: { chat in
                    pendingDeleteChat = chat
                    showDeleteConfirmation = true
                }
            )
        } detail: {
            NavigationStack {
                ChatDetailPane(vm: vm, input: $input, onSend: sendMessage)
                    .navigationTitle(vm.chat?.title ?? "Select a Chat")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItemGroup(placement: .primaryAction) {
                            conversationMenu
                        }
                    }
            }
        }
        .navigationSplitViewStyle(.balanced)
    }
    
    private var compactLayout: some View {
        NavigationStack {
            ChatDetailPane(vm: vm, input: $input, onSend: sendMessage)
                .navigationTitle(vm.chat?.title ?? "Assistant")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button {
                            showChatPicker = true
                        } label: {
                            if vm.isLoadingChats {
                                ProgressView()
                            } else {
                                Image(systemName: "line.3.horizontal")
                            }
                        }
                        .accessibilityLabel("Chats")
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        conversationMenu
                    }
                }
        }
    }
    
    private var conversationMenu: some View {
        Menu {
            Button {
                guard let current = vm.chat else { return }
                renameText = current.title ?? "Assistant"
                showRenameSheet = true
            } label: {
                Label("Rename Chat", systemImage: "pencil")
            }
            Button(role: .destructive) {
                if let chat = vm.chat {
                    pendingDeleteChat = chat
                    showDeleteConfirmation = true
                }
            } label: {
                Label("Delete Chat", systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .disabled(vm.chat == nil)
        .accessibilityLabel("Chat options")
    }
    
    private var isRenameDisabled: Bool {
        let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        let current = vm.chat?.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty || trimmed == current
    }
    
    private var renameSheet: some View {
        NavigationStack {
            Form {
                Section(header: Text("Title")) {
                    TextField("Chat title", text: $renameText)
                }
            }
            .navigationTitle("Rename Chat")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showRenameSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            guard let id = vm.chat?.id else { return }
                            let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                            let current = vm.chat?.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                            guard !trimmed.isEmpty, trimmed != current else { return }
                            _ = await vm.renameChat(chatId: id, to: trimmed)
                            showRenameSheet = false
                        }
                    }
                    .disabled(isRenameDisabled)
                }
            }
        }
        .presentationDetents([.medium])
    }
    
    private func sendMessage() {
        let text = input
        input = ""
        Task { await vm.send(text) }
    }
}

// MARK: - Detail Pane

private struct ChatDetailPane: View {
    @ObservedObject var vm: AIChatViewModel
    @Binding var input: String
    let onSend: () -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            ChatMessagesList(vm: vm)
            ChatComposer(
                input: $input,
                isSending: vm.isSending,
                isEnabled: vm.chat != nil,
                onSend: onSend
            )
            .padding(.horizontal)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .background(Color(.systemGroupedBackground))
        .contentShape(Rectangle())
        .onTapGesture { UIApplication.shared.dismissKeyboard() }
    }
}

private struct ChatMessagesList: View {
    @ObservedObject var vm: AIChatViewModel
    
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    switch state {
                    case .noSelection(let message):
                        EmptyPlaceholder(icon: "text.bubble", title: "Pick a conversation", subtitle: message)
                    case .empty(let message):
                        EmptyPlaceholder(icon: "sparkles", title: "Ask AI anything.", subtitle: message)
                    case .loading:
                        HStack {
                            Spacer()
                            ProgressView()
                                .progressViewStyle(.circular)
                            Spacer()
                        }
                        .padding(.top, 40)
                    case .messages(let messages):
                        ForEach(messages) { message in
                            ChatMessageRow(
                                message: message,
                                onDelete: {
                                    Task { await vm.deleteMessage(message) }
                                }
                            )
                            .id(message.id)
                            .transition(.move(edge: message.senderType == .user ? .trailing : .leading).combined(with: .opacity))
                        }
                        if vm.isSending {
                            TypingBubble()
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemBackground))
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .animation(.spring(response: 0.35, dampingFraction: 0.9), value: vm.messages.count)
            .onChange(of: vm.messages.count) { _ in
                if let last = vm.messages.last {
                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
        }
    }
    
    private enum ContentState {
        case noSelection(String)
        case empty(String)
        case loading
        case messages([ChatMessage])
    }
    
    private var state: ContentState {
        if vm.chat == nil {
            let subtitle = vm.chats.isEmpty ? "Create a new chat to get started." : "Select a chat from the list."
            return .noSelection(subtitle)
        }
        if vm.isLoadingMessages && vm.messages.isEmpty {
            return .loading
        }
        if vm.messages.isEmpty {
            return .empty("Try: “Summarize my active projects.”")
        }
        return .messages(vm.messages)
    }
}

private struct ChatComposer: View {
    @Binding var input: String
    let isSending: Bool
    let isEnabled: Bool
    let onSend: () -> Void
    
    private var trimmed: String {
        input.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            TextField("Ask AI…", text: $input, axis: .vertical)
                .lineLimit(1...6)
                .padding(.vertical, 10)
                .padding(.horizontal, 12)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(14)
                .disabled(!isEnabled || isSending)
            
            Button {
                onSend()
            } label: {
                if isSending {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .frame(width: 20, height: 20)
                        .padding(10)
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(14)
                } else {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(12)
                        .background(isEnabled && !trimmed.isEmpty ? Color.blue : Color.gray.opacity(0.6))
                        .cornerRadius(14)
                }
            }
            .disabled(!isEnabled || trimmed.isEmpty || isSending)
        }
    }
}

private struct ChatMessageRow: View {
    let message: ChatMessage
    let onDelete: () -> Void
    
    var body: some View {
        HStack {
            if message.senderType == .user { Spacer(minLength: 0) }
            VStack(alignment: message.senderType == .user ? .trailing : .leading, spacing: 6) {
                Text(message.content)
                    .font(.body)
                    .foregroundColor(message.senderType == .user ? .white : .primary)
                    .padding(14)
                    .background(message.senderType == .user ? Color.blue : Color(.secondarySystemBackground))
                    .cornerRadius(18)
                Text(message.createdAt, style: .time)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: 600, alignment: message.senderType == .user ? .trailing : .leading)
            .contextMenu {
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
            if message.senderType != .user { Spacer(minLength: 0) }
        }
        .padding(.horizontal, 4)
    }
}

private struct TypingBubble: View {
    @State private var animate = false
    
    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .fill(Color.primary.opacity(0.2))
                            .frame(width: 8, height: 8)
                            .scaleEffect(animate ? 1 : 0.6)
                            .animation(
                                .easeInOut(duration: 0.8)
                                    .repeatForever()
                                    .delay(Double(index) * 0.15),
                                value: animate
                            )
                    }
                }
                .padding(12)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(18)
            }
            Spacer()
        }
        .padding(.horizontal, 4)
        .onAppear { animate = true }
    }
}

private struct EmptyPlaceholder: View {
    let icon: String
    let title: String
    let subtitle: String
    
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 42, weight: .regular))
                .foregroundColor(.secondary)
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
            Text(subtitle)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
    }
}

// MARK: - Sidebar & Sheet

private struct ChatCreateRow: View {
    @Binding var draftTitle: String
    let onCreate: (String?) async -> Bool
    @State private var isWorking = false
    
    private var trimmedTitle: String {
        draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    var body: some View {
        HStack(spacing: 12) {
            TextField("New chat", text: $draftTitle)
                .textInputAutocapitalization(.sentences)
                .disableAutocorrection(true)
                .disabled(isWorking)
                .submitLabel(.done)
                .onSubmit { Task { await submit() } }
            
            Button {
                Task { await submit() }
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 20, weight: .semibold))
            }
            .disabled(isWorking)
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }
    
    private func submit() async {
        guard !isWorking else { return }
        isWorking = true
        let payload = trimmedTitle.isEmpty ? nil : trimmedTitle
        let success = await onCreate(payload)
        await MainActor.run {
            if success {
                draftTitle = ""
            }
            isWorking = false
        }
    }
}

private struct ChatSidebar: View {
    @ObservedObject var vm: AIChatViewModel
    let onCreate: (String?) async -> Bool
    let onSelect: (Chat) -> Void
    let onDelete: (Chat) -> Void
    @State private var draftTitle: String = ""
    
    var body: some View {
        List(selection: Binding(
            get: { vm.chat },
            set: { newValue in
                guard let chat = newValue else { return }
                if vm.chat?.id != chat.id {
                    onSelect(chat)
                }
            })
        ) {
            Section {
                ChatCreateRow(draftTitle: $draftTitle, onCreate: onCreate)
            }
            Section {
                if vm.isLoadingChats && vm.chats.isEmpty {
                    HStack { Spacer(); ProgressView(); Spacer() }
                } else if vm.chats.isEmpty {
                    Text("No chats yet")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(vm.chats) { chat in
                        ChatListRow(chat: chat, isSelected: vm.chat?.id == chat.id)
                            .tag(chat)
                    }
                    .onDelete { indexSet in
                        for index in indexSet {
                            onDelete(vm.chats[index])
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .listSectionSeparator(.hidden)
        .refreshable {
            await vm.refreshChats()
        }
    }
}

private struct ChatListSheet: View {
    @ObservedObject var vm: AIChatViewModel
    let onCreate: (String?) async -> Bool
    let onSelect: (Chat) -> Void
    let onDelete: (Chat) -> Void
    let onDismiss: () -> Void
    @State private var draftTitle: String = ""
    
    var body: some View {
        NavigationStack {
            List {
                Section {
                    ChatCreateRow(draftTitle: $draftTitle, onCreate: onCreate)
                }
                Section {
                    if vm.isLoadingChats && vm.chats.isEmpty {
                        HStack { Spacer(); ProgressView(); Spacer() }
                    } else if vm.chats.isEmpty {
                        Text("No chats yet")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(vm.chats) { chat in
                            Button {
                                onSelect(chat)
                            } label: {
                                ChatListRow(chat: chat, isSelected: vm.chat?.id == chat.id)
                            }
                            .buttonStyle(.plain)
                            .swipeActions {
                                Button(role: .destructive) {
                                    onDelete(chat)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Chats")
            .refreshable {
                await vm.refreshChats()
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { onDismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct ChatListRow: View {
    let chat: Chat
    let isSelected: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(chat.title?.isEmpty == false ? chat.title! : "Assistant")
                .font(.body.weight(isSelected ? .semibold : .regular))
                .foregroundColor(.primary)
                .lineLimit(1)
            if let last = chat.lastMessageContent, !last.isEmpty {
                Text(last)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private struct ErrorBanner: View {
    let message: String
    
    var body: some View {
        Text(message)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(
                Capsule()
                    .fill(Color.red.opacity(0.92))
                    .shadow(color: Color.black.opacity(0.2), radius: 10, y: 6)
            )
            .padding(.horizontal, 24)
    }
}
