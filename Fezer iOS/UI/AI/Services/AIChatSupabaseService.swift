import Foundation
import Supabase

private struct ChatMetadataValueEncodable: Encodable {
    let value: Any

    init(_ value: Any) { self.value = value }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case let v as String: try container.encode(v)
        case let v as Int: try container.encode(v)
        case let v as Double: try container.encode(v)
        case let v as Bool: try container.encode(v)
        case let v as [String: Any]: try container.encode(v.mapValues { ChatMetadataValueEncodable($0) })
        case let v as [Any]: try container.encode(v.map { ChatMetadataValueEncodable($0) })
        default: try container.encodeNil()
        }
    }
}

@MainActor
class AIChatSupabaseService {
    static let shared = AIChatSupabaseService()
    
    private let supabase = SupabaseService.shared.supabaseClient.schema("api")
    private let rootClient = SupabaseService.shared.supabaseClient
    
    private init() {}
    
    // MARK: - Chats
    func createChat(title: String? = nil, ownerId: UUID) async throws -> Chat {
        struct ChatInsert: Codable { let id: String; let title: String?; let created_by: String; let is_archived: Bool; let created_at: String; let updated_at: String }
        let now = ChatDateFormatter.string(from: Date())
        let id = UUID()
        let body = ChatInsert(id: id.uuidString, title: title, created_by: ownerId.uuidString, is_archived: false, created_at: now, updated_at: now)
        // Insert chat
        let _ = try await supabase
            .from("chats")
            .insert(body, returning: .minimal)
            .execute()
        // Add owner participant
        struct ParticipantInsert: Codable { let id: String; let chat_id: String; let user_id: String; let role: String; let joined_at: String }
        let participant = ParticipantInsert(id: UUID().uuidString, chat_id: id.uuidString, user_id: ownerId.uuidString, role: "owner", joined_at: now)
        let _ = try await supabase
            .from("chat_participants")
            .insert(participant, returning: .minimal)
            .execute()
        // Fetch back with last message view
        return try await getChat(id: id)
    }
    
    func getChat(id: UUID) async throws -> Chat {
        let response = try await supabase
            .from("chats_with_last_message")
            .select("*")
            .eq("id", value: id.uuidString)
            .single()
            .execute()
        let decoded = try JSONDecoder().decode(ChatResponse.self, from: response.data)
        guard let chat = Chat.fromResponse(decoded) else { throw AIError.invalidCommand }
        return chat
    }
    
    func listMyChats() async throws -> [Chat] {
        // RLS ensures we only see chats we participate in
        let response = try await supabase
            .from("chats_with_last_message")
            .select("*")
            .order("last_message_at", ascending: false)
            .order("updated_at", ascending: false)
            .execute()
        if let arr = try? JSONDecoder().decode([ChatResponse].self, from: response.data) {
            return arr.compactMap { Chat.fromResponse($0) }
        }
        return []
    }
    
    /// Update chat title and return refreshed chat
    func updateChatTitle(chatId: UUID, title: String) async throws -> Chat {
        let now = ChatDateFormatter.string(from: Date())
        let _ = try await supabase
            .from("chats")
            .update(["title": title, "updated_at": now])
            .eq("id", value: chatId.uuidString)
            .execute()
        return try await getChat(id: chatId)
    }
    
    /// Delete a chat and all its messages
    func deleteChat(chatId: UUID) async throws -> Bool {
        // Delete messages first (cascade should handle this, but being explicit)
        let _ = try await supabase
            .from("chat_messages")
            .delete()
            .eq("chat_id", value: chatId.uuidString)
            .execute()
        // Delete participants
        let _ = try await supabase
            .from("chat_participants")
            .delete()
            .eq("chat_id", value: chatId.uuidString)
            .execute()
        // Delete chat
        let _ = try await supabase
            .from("chats")
            .delete()
            .eq("id", value: chatId.uuidString)
            .execute()
        return true
    }
    
    // MARK: - Messages
    func fetchMessages(chatId: UUID) async throws -> [ChatMessage] {
        let response = try await supabase
            .from("chat_messages")
            .select("*")
            .eq("chat_id", value: chatId.uuidString)
            .order("created_at", ascending: true)
            .execute()
        let decoder = JSONDecoder()
        if let arr = try? decoder.decode([ChatMessageResponse].self, from: response.data) {
            return arr.compactMap { ChatMessage.fromResponse($0) }
        }
        return []
    }
    
    func sendUserMessage(chatId: UUID, content: String, senderId: UUID) async throws -> ChatMessage {
        struct Insert: Codable { let id: String; let chat_id: String; let sender_id: String?; let sender_type: String; let content: String; let created_at: String }
        let now = ChatDateFormatter.string(from: Date())
        let id = UUID()
        let body = Insert(id: id.uuidString, chat_id: chatId.uuidString, sender_id: senderId.uuidString, sender_type: "user", content: content, created_at: now)
        let _ = try await supabase
            .from("chat_messages")
            .insert(body, returning: .minimal)
            .execute()
        return ChatMessage(id: id, chatId: chatId, senderId: senderId, senderType: .user, content: content, createdAt: ChatDateFormatter.parse(now) ?? Date(), metadata: [:])
    }
    
    func sendAssistantMessage(chatId: UUID, content: String, metadata: [String: Any] = [:]) async throws -> ChatMessage {
        struct Insert: Encodable {
            let id: String
            let chat_id: String
            let sender_id: String?
            let sender_type: String
            let content: String
            let metadata: [String: ChatMetadataValueEncodable]
            let created_at: String
        }
        let now = ChatDateFormatter.string(from: Date())
        let id = UUID()
        let body = Insert(
            id: id.uuidString,
            chat_id: chatId.uuidString,
            sender_id: nil,
            sender_type: "assistant",
            content: content,
            metadata: metadata.mapValues { ChatMetadataValueEncodable($0) },
            created_at: now
        )
        let _ = try await supabase
            .from("chat_messages")
            .insert(body, returning: .minimal)
            .execute()
        return ChatMessage(id: id, chatId: chatId, senderId: nil, senderType: .assistant, content: content, createdAt: ChatDateFormatter.parse(now) ?? Date(), metadata: metadata)
    }
    
    /// Send a system message (e.g., summaries) with optional metadata
    func sendSystemMessage(chatId: UUID, content: String, metadata: [String: Any] = [:]) async throws -> ChatMessage {
        struct Insert: Encodable {
            let id: String
            let chat_id: String
            let sender_id: String?
            let sender_type: String
            let content: String
            let metadata: [String: ChatMetadataValueEncodable]
            let created_at: String
        }
        let now = ChatDateFormatter.string(from: Date())
        let id = UUID()
        let wrapped = metadata.mapValues { ChatMetadataValueEncodable($0) }
        let body = Insert(id: id.uuidString, chat_id: chatId.uuidString, sender_id: nil, sender_type: "system", content: content, metadata: wrapped, created_at: now)
        let _ = try await supabase
            .from("chat_messages")
            .insert(body, returning: .minimal)
            .execute()
        return ChatMessage(id: id, chatId: chatId, senderId: nil, senderType: .system, content: content, createdAt: ChatDateFormatter.parse(now) ?? Date(), metadata: metadata)
    }

    func updateMessageMetadata(messageId: UUID, metadata: [String: Any]) async throws {
        struct Update: Encodable {
            let metadata: [String: ChatMetadataValueEncodable]
        }

        let body = Update(metadata: metadata.mapValues { ChatMetadataValueEncodable($0) })
        let _ = try await supabase
            .from("chat_messages")
            .update(body)
            .eq("id", value: messageId.uuidString)
            .execute()
    }
    
    /// Delete a message
    func deleteMessage(messageId: UUID) async throws -> Bool {
        let _ = try await supabase
            .from("chat_messages")
            .delete()
            .eq("id", value: messageId.uuidString)
            .execute()
        return true
    }
    
    // MARK: - Utilities
    func countVisibleProjectsAccurate() async throws -> Int {
        let projects = try await Store.shared.projects()
        return projects.count
    }
}

