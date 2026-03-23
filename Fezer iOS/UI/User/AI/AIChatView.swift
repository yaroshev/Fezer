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
    @State private var pendingRenameChat: Chat?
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
        .overlay {
            if horizontalSizeClass == .compact {
                ChatListDrawer(
                    isPresented: $showChatPicker,
                    vm: vm,
                    onCreate: { title in
                        if let _ = await vm.createChat(initialTitle: title) {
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
                    onRename: { chat in
                        renameText = chat.title ?? "Assistant"
                        pendingRenameChat = chat
                        showRenameSheet = true
                    }
                )
            }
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
                },
                onRename: { chat in
                    renameText = chat.title ?? "Assistant"
                    pendingRenameChat = chat
                    showRenameSheet = true
                }
            )
        } detail: {
            NavigationStack {
                ChatDetailPane(vm: vm, input: $input, onSend: sendMessage)
                    .navigationTitle(vm.chat?.title ?? "Select a Chat")
                    .navigationBarTitleDisplayMode(.inline)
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
                                    .scaleEffect(0.9)
                            } else {
                                Image(systemName: "list.bullet")
                                    .font(.body.weight(.medium))
                            }
                        }
                        .accessibilityLabel("Chats")
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            Task { _ = await vm.createChat() }
                        } label: {
                            Image(systemName: "square.and.pencil")
                                .font(.body.weight(.medium))
                        }
                        .accessibilityLabel("New chat")
                    }
                }
        }
    }
    
    
    private var isRenameDisabled: Bool {
        let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        let chat = pendingRenameChat ?? vm.chat
        let current = chat?.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty || trimmed == current
    }
    
    private var renameSheet: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Chat title", text: $renameText)
                }
            }
            .navigationTitle("Rename Chat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        showRenameSheet = false
                        pendingRenameChat = nil
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            let chat = pendingRenameChat ?? vm.chat
                            guard let id = chat?.id else { return }
                            let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                            let current = chat?.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                            guard !trimmed.isEmpty, trimmed != current else { return }
                            _ = await vm.renameChat(chatId: id, to: trimmed)
                            showRenameSheet = false
                            pendingRenameChat = nil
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
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 20)
        }
        .background(Color(.systemBackground))
        .contentShape(Rectangle())
        .onTapGesture { UIApplication.shared.dismissKeyboard() }
    }
}

private struct ChatMessagesList: View {
    @ObservedObject var vm: AIChatViewModel
    
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    switch state {
                    case .noSelection(let message):
                        EmptyPlaceholder(icon: "text.bubble", title: "Pick a conversation", subtitle: message)
                    case .empty(let message):
                        EmptyPlaceholder(icon: "sparkles", title: "Ask AI anything", subtitle: message)
                    case .loading:
                        HStack {
                            Spacer()
                            ProgressView()
                                .progressViewStyle(.circular)
                                .scaleEffect(0.9)
                            Spacer()
                        }
                        .padding(.top, 80)
                    case .messages(let messages):
                        ForEach(messages) { message in
                            ChatMessageRow(
                                message: message,
                                onDelete: {
                                    Task { await vm.deleteMessage(message) }
                                }
                            )
                            .id(message.id)
                        }
                        if vm.isSending {
                            TypingBubble()
                                .id("typing")
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
                .padding(.bottom, 8)
            }
            .background(Color(.systemBackground))
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: vm.messages.count) { _ in
                DispatchQueue.main.async {
                    scrollToBottom(proxy: proxy, animated: false)
                }
            }
            .onChange(of: vm.isSending) { sending in
                if sending {
                    scrollToBottom(proxy: proxy, animated: false)
                } else {
                    DispatchQueue.main.async {
                        scrollToBottom(proxy: proxy, animated: false)
                    }
                }
            }
            .onChange(of: vm.chat?.id) { _ in
                DispatchQueue.main.async {
                    scrollToBottom(proxy: proxy, animated: false)
                }
            }
        }
    }
    
    private func scrollToBottom(proxy: ScrollViewProxy, animated: Bool = false) {
        let target: AnyHashable? = vm.isSending ? "typing" : vm.messages.last?.id
        guard let target else { return }
        proxy.scrollTo(target, anchor: .bottom)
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
            return .empty("Try: \"List my projects\" or \"Create a task 'Install windows' in Downtown Office.\"")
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
    
    private var canSend: Bool {
        isEnabled && !trimmed.isEmpty && !isSending
    }
    
    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            TextField("Message Fezer…", text: $input, axis: .vertical)
                .lineLimit(1...6)
                .font(.body)
                .padding(.vertical, 14)
                .padding(.horizontal, 18)
                .background(Color(.systemBackground))
                .overlay(
                    RoundedRectangle(cornerRadius: 24)
                        .strokeBorder(Color(.separator).opacity(0.5), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .disabled(!isEnabled || isSending)
            
            Button {
                onSend()
            } label: {
                if isSending {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(.white)
                        .scaleEffect(0.9)
                        .frame(width: 44, height: 44)
                        .background(Color.accentColor)
                        .clipShape(Circle())
                } else {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(canSend ? Color.accentColor : Color(.tertiarySystemFill))
                        .clipShape(Circle())
                }
            }
            .disabled(!canSend)
        }
    }
}

private struct ChatMessageRow: View {
    let message: ChatMessage
    let onDelete: () -> Void
    
    private var isUser: Bool { message.senderType == .user }
    
    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if isUser { Spacer(minLength: 48) }
            VStack(alignment: isUser ? .trailing : .leading, spacing: 6) {
                Group {
                    if isUser {
                        Text(message.content)
                    } else if let md = try? AttributedString(markdown: message.content, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
                        Text(md)
                    } else {
                        Text(message.content)
                    }
                }
                .font(.body)
                .foregroundColor(isUser ? .white : .primary)
                .textSelection(.enabled)
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 20)
                        .fill(isUser ? Color.accentColor : Color(.tertiarySystemFill))
                )
                
                Text(message.createdAt, style: .time)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: 300, alignment: isUser ? .trailing : .leading)
            .contextMenu {
                Button {
                    UIPasteboard.general.string = message.content
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                }
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
            if !isUser { Spacer(minLength: 48) }
        }
    }
}

private struct TypingBubble: View {
    @State private var animate = false
    
    var body: some View {
        HStack(alignment: .bottom) {
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(Color.secondary.opacity(0.5))
                        .frame(width: 6, height: 6)
                        .scaleEffect(animate ? 1 : 0.7)
                        .animation(
                            .easeInOut(duration: 0.6)
                                .repeatForever()
                                .delay(Double(index) * 0.12),
                            value: animate
                        )
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(Color(.tertiarySystemFill))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            Spacer(minLength: 48)
        }
        .onAppear { animate = true }
    }
}

private struct EmptyPlaceholder: View {
    let icon: String
    let title: String
    let subtitle: String
    
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: icon)
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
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
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Color.accentColor)
            }
            .disabled(isWorking)
            .buttonStyle(.plain)
        }
        .padding(.vertical, 6)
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
    let onRename: (Chat) -> Void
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
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(vm.chats) { chat in
                        ChatListRow(chat: chat, isSelected: vm.chat?.id == chat.id)
                            .tag(chat)
                            .swipeActions(edge: .leading) {
                                Button {
                                    onRename(chat)
                                } label: {
                                    Label("Rename", systemImage: "pencil")
                                }
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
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
        .listStyle(.sidebar)
        .listSectionSeparator(.hidden)
        .refreshable {
            await vm.refreshChats()
        }
    }
}

private struct ChatListDrawer: View {
    @Binding var isPresented: Bool
    @ObservedObject var vm: AIChatViewModel
    let onCreate: (String?) async -> Bool
    let onSelect: (Chat) -> Void
    let onDelete: (Chat) -> Void
    let onRename: (Chat) -> Void
    @State private var draftTitle: String = ""
    
    private let drawerWidth: CGFloat = 320
    
    var body: some View {
        ZStack(alignment: .leading) {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture { isPresented = false }
            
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
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(vm.chats) { chat in
                                Button {
                                    onSelect(chat)
                                } label: {
                                    ChatListRow(chat: chat, isSelected: vm.chat?.id == chat.id)
                                }
                                .buttonStyle(.plain)
                                .swipeActions(edge: .leading) {
                                    Button {
                                        onRename(chat)
                                    } label: {
                                        Label("Rename", systemImage: "pencil")
                                    }
                                }
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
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
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { isPresented = false }
                    }
                }
            }
            .frame(width: drawerWidth)
            .background(Color(.systemBackground))
            .offset(x: isPresented ? 0 : -drawerWidth)
        }
        .opacity(isPresented ? 1 : 0)
        .animation(.easeInOut(duration: 0.25), value: isPresented)
        .allowsHitTesting(isPresented)
    }
}

private struct ChatListRow: View {
    let chat: Chat
    let isSelected: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(chat.title?.isEmpty == false ? chat.title! : "Assistant")
                .font(.body.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(.primary)
                .lineLimit(1)
            if let last = chat.lastMessageContent, !last.isEmpty {
                Text(last)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private struct ErrorBanner: View {
    let message: String
    
    var body: some View {
        Text(message)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(
                Capsule()
                    .fill(Color.red.opacity(0.9))
            )
            .padding(.horizontal, 20)
    }
}
