import Foundation
import SwiftUI

@MainActor
class AIChatViewModel: ObservableObject {
    @Published var chat: Chat?
    @Published var messages: [ChatMessage] = []
    @Published var isSending: Bool = false
    @Published var chats: [Chat] = []
    @Published var isLoadingChats: Bool = false
    @Published var isLoadingMessages: Bool = false
    @Published var errorMessage: String?
    
    private let chatService = AIChatSupabaseService.shared
    private let aiControl = AIControlService.shared
    
    let user: User
    
    init(user: User) {
        self.user = user
    }
    
    func ensureChatLoaded() async {
        await loadInitialState()
    }
    
    func loadInitialState(forceRefresh: Bool = false, allowAutoCreation: Bool = true) async {
        if forceRefresh || chats.isEmpty {
            await refreshChats()
        } else {
            reconcileSelectedChat()
        }

        if chats.isEmpty {
            guard allowAutoCreation else {
                chat = nil
                messages = []
                return
            }
            _ = await createChat(initialTitle: "Assistant")
            return
        }
        
        guard let existingSelection = chat ?? chats.first else {
            messages = []
            return
        }
        
        chat = existingSelection
        await loadMessages(for: existingSelection)
    }
    
    @discardableResult
    func refreshChats() async -> [Chat] {
        isLoadingChats = true
        defer { isLoadingChats = false }
        do {
            let fetched = try await chatService.listMyChats()
            let selectedId = chat?.id
            chats = fetched
            if let selectedId,
               let updatedSelection = fetched.first(where: { $0.id == selectedId }) {
                chat = updatedSelection
            } else if selectedId != nil {
                chat = nil
            }
            return fetched
        } catch {
            errorMessage = error.localizedDescription
            return chats
        }
    }
    
    func selectChat(_ chat: Chat) async {
        self.chat = chat
        await loadMessages(for: chat)
    }
    
    @discardableResult
    func createChat(initialTitle: String? = nil) async -> Chat? {
        let trimmed = initialTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        let titleToUse = (trimmed?.isEmpty ?? true) ? nil : trimmed
        do {
            let created = try await chatService.createChat(title: titleToUse, ownerId: user.id)
            chats.insert(created, at: 0)
            chat = created
            await loadMessages(for: created)
            return created
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }
    
    func renameChat(chatId: UUID, to title: String) async -> Chat? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let now = Date()
        
        let previousChats = chats
        let previousSelection = chat
        
        if let idx = chats.firstIndex(where: { $0.id == chatId }) {
            let snapshot = chats[idx]
            let optimistic = Chat(
                id: snapshot.id,
                title: trimmed,
                createdBy: snapshot.createdBy,
                createdAt: snapshot.createdAt,
                updatedAt: now,
                isArchived: snapshot.isArchived,
                lastMessageContent: snapshot.lastMessageContent,
                lastMessageAt: snapshot.lastMessageAt
            )
            chats[idx] = optimistic
            if chat?.id == optimistic.id {
                chat = optimistic
            }
        } else if let current = chat, current.id == chatId {
            chat = Chat(
                id: current.id,
                title: trimmed,
                createdBy: current.createdBy,
                createdAt: current.createdAt,
                updatedAt: now,
                isArchived: current.isArchived,
                lastMessageContent: current.lastMessageContent,
                lastMessageAt: current.lastMessageAt
            )
        }
        
        do {
            let updated = try await chatService.updateChatTitle(chatId: chatId, title: trimmed)
            replaceChat(updated)
            if chat?.id == updated.id {
                chat = updated
            }
            return updated
        } catch {
            chats = previousChats
            chat = previousSelection
            errorMessage = error.localizedDescription
            return nil
        }
    }
    
    func deleteChat(chatId: UUID) async {
        let previousChats = chats
        let previousSelection = chat
        let previousMessages = messages
        
        chats.removeAll { $0.id == chatId }
        if chat?.id == chatId {
            chat = chats.first
            messages = []
        }
        
        do {
            let success = try await chatService.deleteChat(chatId: chatId)
            guard success else {
                chats = previousChats
                chat = previousSelection
                messages = previousMessages
                return
            }
            await loadInitialState(forceRefresh: true, allowAutoCreation: false)
        } catch {
            chats = previousChats
            chat = previousSelection
            messages = previousMessages
            errorMessage = error.localizedDescription
        }
    }

    func deleteMessage(_ message: ChatMessage) async {
        let previousChats = chats
        let previousSelection = chat
        let previousMessages = messages
        
        guard let index = messages.firstIndex(where: { $0.id == message.id }) else { return }
        messages.remove(at: index)
        let newLast = messages.last
        updateActiveChatPreview(content: newLast?.content, timestamp: newLast?.createdAt)
        do {
            let _ = try await chatService.deleteMessage(messageId: message.id)
            await refreshChats()
        } catch {
            messages = previousMessages
            chats = previousChats
            chat = previousSelection
            errorMessage = error.localizedDescription
        }
    }
    
    func loadMessages() async {
        await loadMessages(for: chat)
    }
    
    func loadMessages(for chat: Chat? = nil) async {
        guard let targetChat = chat ?? self.chat else {
            messages = []
            return
        }
        isLoadingMessages = true
        defer { isLoadingMessages = false }
        do {
            let fetched = try await chatService.fetchMessages(chatId: targetChat.id)
            if self.chat?.id == targetChat.id {
                messages = fetched
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func send(_ text: String) async {
        guard let chatId = chat?.id else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isSending = true
        defer { isSending = false }
        do {
            // Persist user message
            let userMsg = try await chatService.sendUserMessage(chatId: chatId, content: trimmed, senderId: user.id)
            messages.append(userMsg)
            updateActiveChatPreview(content: userMsg.content, timestamp: userMsg.createdAt)
            
            // Route: project count intent
            if detectsProjectCount(trimmed) {
                let count = try await chatService.countVisibleProjectsAccurate()
                let answer = count == 1 ? "You have 1 project." : "You have \(count) projects."
                let assistantMsg = try await chatService.sendAssistantMessage(chatId: chatId, content: answer)
                messages.append(assistantMsg)
                updateActiveChatPreview(content: assistantMsg.content, timestamp: assistantMsg.createdAt)
                await refreshChats()
                return
            }
            // Route: tasks assigned to me
            if detectsMyTasks(trimmed) {
                guard let me = AuthManager.shared.currentUser else { return }
                let tasks = try await TaskService.shared.getMyTasks(userId: me.id, includeCompleted: false)
                if tasks.isEmpty {
                    let assistantMsg = try await chatService.sendAssistantMessage(chatId: chatId, content: "You have no tasks assigned to you.")
                    messages.append(assistantMsg)
                } else {
                    let top = tasks.prefix(3).map { "• \($0.title)" }.joined(separator: "\n")
                    let more = tasks.count > 3 ? "\n…and \(tasks.count - 3) more." : ""
                    let reply = "You have \(tasks.count) assigned tasks. Top: \n\(top)\(more)"
                    let assistantMsg = try await chatService.sendAssistantMessage(chatId: chatId, content: reply)
                    messages.append(assistantMsg)
                    updateActiveChatPreview(content: assistantMsg.content, timestamp: assistantMsg.createdAt)
                }
                await refreshChats()
                return
            }
            
            // Route: task execution via AIControlService with short chat history
            let result = await aiControl.processPrompt(trimmed, history: messages)
            let assistantMsg = try await chatService.sendAssistantMessage(chatId: chatId, content: result)
            messages.append(assistantMsg)
            updateActiveChatPreview(content: assistantMsg.content, timestamp: assistantMsg.createdAt)
            await refreshChats()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    private func detectsProjectCount(_ text: String) -> Bool {
        let lower = text.lowercased()
        let patterns = [
            "how many projects",
            "number of projects",
            "projects do i have",
            "projects do we have",
            "count my projects"
        ]
        return patterns.contains(where: { lower.contains($0) })
    }

    private func detectsMyTasks(_ text: String) -> Bool {
        let lower = text.lowercased()
        let patterns = [
            "assigned to me",
            "my tasks",
            "tasks for me",
            "do i have a task",
            "any tasks for me",
            "what tasks do i have"
        ]
        return patterns.contains(where: { lower.contains($0) })
    }
}

private extension AIChatViewModel {
    func reconcileSelectedChat() {
        guard let selectedId = chat?.id else { return }
        if let updatedSelection = chats.first(where: { $0.id == selectedId }) {
            chat = updatedSelection
        } else {
            chat = nil
        }
    }
    
    func replaceChat(_ updated: Chat) {
        if let idx = chats.firstIndex(where: { $0.id == updated.id }) {
            chats[idx] = updated
        } else {
            chats.insert(updated, at: 0)
        }
    }
    
    func updateActiveChatPreview(content: String?, timestamp: Date?) {
        guard let current = chat else { return }
        let updated = Chat(
            id: current.id,
            title: current.title,
            createdBy: current.createdBy,
            createdAt: current.createdAt,
            updatedAt: timestamp ?? current.updatedAt,
            isArchived: current.isArchived,
            lastMessageContent: content,
            lastMessageAt: timestamp
        )
        chat = updated
        replaceChat(updated)
    }
}


