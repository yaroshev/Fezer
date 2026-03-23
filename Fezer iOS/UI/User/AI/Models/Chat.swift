import Foundation

enum ChatDateFormatter {
    private static let withFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let withoutFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()
    
    static func parse(_ string: String) -> Date? {
        withFractional.date(from: string) ?? withoutFractional.date(from: string)
    }
    
    static func string(from date: Date) -> String {
        withoutFractional.string(from: date)
    }
}

struct Chat: Identifiable, Equatable, Hashable {
    let id: UUID
    let title: String?
    let createdBy: UUID
    let createdAt: Date
    let updatedAt: Date
    let isArchived: Bool
    let lastMessageContent: String?
    let lastMessageAt: Date?

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

struct ChatMessage: Identifiable, Equatable {
    let id: UUID
    let chatId: UUID
    let senderId: UUID?
    let senderType: SenderType
    let content: String
    let createdAt: Date
    let metadata: [String: Any]
    
    enum SenderType: String {
        case user
        case assistant
        case system
        case tool
    }
}

// MARK: - DB Responses

struct ChatResponse: Codable {
    let id: String
    let title: String?
    let created_by: String
    let is_archived: Bool
    let created_at: String
    let updated_at: String
    let last_message_content: String?
    let last_message_at: String?
}

struct ChatMessageResponse: Codable {
    let id: String
    let chat_id: String
    let sender_id: String?
    let sender_type: String
    let content: String
    let metadata: [String: AnyCodable]?
    let created_at: String
}

// Lightweight AnyCodable for metadata
struct AnyCodable: Codable {
    let value: Any
    init(_ value: Any) { self.value = value }
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) { value = intVal; return }
        if let dblVal = try? container.decode(Double.self) { value = dblVal; return }
        if let boolVal = try? container.decode(Bool.self) { value = boolVal; return }
        if let strVal = try? container.decode(String.self) { value = strVal; return }
        if let dictVal = try? container.decode([String: AnyCodable].self) { value = dictVal.mapValues { $0.value }; return }
        if let arrVal = try? container.decode([AnyCodable].self) { value = arrVal.map { $0.value }; return }
        value = NSNull()
    }
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case let v as Int: try container.encode(v)
        case let v as Double: try container.encode(v)
        case let v as Bool: try container.encode(v)
        case let v as String: try container.encode(v)
        case let v as [String: Any]: try container.encode(v.mapValues { AnyCodable($0) })
        case let v as [Any]: try container.encode(v.map { AnyCodable($0) })
        default: try container.encodeNil()
        }
    }
}

extension Chat {
    static func fromResponse(_ r: ChatResponse) -> Chat? {
        guard let id = UUID(uuidString: r.id),
              let createdBy = UUID(uuidString: r.created_by),
              let createdAt = ChatDateFormatter.parse(r.created_at),
              let updatedAt = ChatDateFormatter.parse(r.updated_at) else { return nil }
        let lastAt = r.last_message_at.flatMap { ChatDateFormatter.parse($0) }
        return Chat(
            id: id,
            title: r.title,
            createdBy: createdBy,
            createdAt: createdAt,
            updatedAt: updatedAt,
            isArchived: r.is_archived,
            lastMessageContent: r.last_message_content,
            lastMessageAt: lastAt
        )
    }
}

extension ChatMessage {
    static func == (lhs: ChatMessage, rhs: ChatMessage) -> Bool {
        return lhs.id == rhs.id
    }
    static func fromResponse(_ r: ChatMessageResponse) -> ChatMessage? {
        guard let id = UUID(uuidString: r.id),
              let chatId = UUID(uuidString: r.chat_id),
              let createdAt = ChatDateFormatter.parse(r.created_at),
              let senderType = SenderType(rawValue: r.sender_type) else { return nil }
        let senderId = r.sender_id.flatMap { UUID(uuidString: $0) }
        let metadata: [String: Any] = r.metadata?.mapValues { $0.value } ?? [:]
        return ChatMessage(
            id: id,
            chatId: chatId,
            senderId: senderId,
            senderType: senderType,
            content: r.content,
            createdAt: createdAt,
            metadata: metadata
        )
    }
}


