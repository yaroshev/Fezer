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

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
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
        case user, assistant, system, tool
    }

    static func == (lhs: ChatMessage, rhs: ChatMessage) -> Bool { lhs.id == rhs.id }
}

struct AIProposalField: Codable, Equatable, Identifiable {
    let label: String
    let value: String

    /// Field labels are unique within a proposal, so `label` is a safe identity key for `.sheet(item:)`.
    var id: String { label }
}

struct AICommandPayload: Codable, Equatable {
    let type: String
    let parameters: [String: JSONValue]
}

/// Immutable snapshot of the proposal at a point in time — lets the UI render an audit trail and roll back.
struct ProposalVersion: Codable, Equatable {
    enum Kind: String, Codable {
        case input        // raw user input (voice transcript / text)
        case proposal     // AI's first structured pass
        case edit         // user field-level edit or AI refinement
        case execution    // approved + executed
        case rollback     // reversal event
        case rejection    // user rejected
    }

    let id: UUID
    let kind: Kind
    let timestamp: Date
    /// Raw user text (input) or refinement instruction (edit via chat). Nil for pure AI passes / executions.
    let input: String?
    /// Snapshot of the bound command at this version (nil for input-only entries and rollbacks).
    let snapshot: AICommandPayload?
    /// Snapshot of the visible fields at this version.
    let fields: [AIProposalField]
    /// Populated on `.execution` — the object the executor created/updated. Used by rollback.
    let executedObjectId: UUID?
    /// Short human-readable annotation (e.g. "Assignee updated", "Created on server").
    let note: String?

    init(
        id: UUID = UUID(),
        kind: Kind,
        timestamp: Date = Date(),
        input: String? = nil,
        snapshot: AICommandPayload? = nil,
        fields: [AIProposalField] = [],
        executedObjectId: UUID? = nil,
        note: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.timestamp = timestamp
        self.input = input
        self.snapshot = snapshot
        self.fields = fields
        self.executedObjectId = executedObjectId
        self.note = note
    }
}

struct AIProposalCard: Codable, Equatable {
    enum Status: String, Codable {
        case pending
        case executing
        case approved
        case rejected
        case superseded
        case failed
    }

    let kind: String
    let title: String
    let summary: String
    let pills: [String]
    let fields: [AIProposalField]
    let sourcePrompt: String
    let command: AICommandPayload
    let approvalLabel: String
    let status: Status
    /// Labels of fields whose values the AI inferred from context rather than explicit input. UI highlights these in amber.
    let inferredFields: [String]
    /// Labels of required fields still missing. Non-empty ⇒ approve button is blocked.
    let missingRequired: [String]
    /// Human-readable side effects the user should eyeball before approving (notifications, permission changes).
    let sideEffects: [String]
    /// Full audit trail. Oldest (usually the user input) first.
    let versions: [ProposalVersion]
    /// Post-execution — set by the executor via `approveProposal` so rollback can target the correct object.
    let executedObjectId: UUID?

    init(
        kind: String,
        title: String,
        summary: String,
        pills: [String],
        fields: [AIProposalField],
        sourcePrompt: String,
        command: AICommandPayload,
        approvalLabel: String,
        status: Status,
        inferredFields: [String] = [],
        missingRequired: [String] = [],
        sideEffects: [String] = [],
        versions: [ProposalVersion] = [],
        executedObjectId: UUID? = nil
    ) {
        self.kind = kind
        self.title = title
        self.summary = summary
        self.pills = pills
        self.fields = fields
        self.sourcePrompt = sourcePrompt
        self.command = command
        self.approvalLabel = approvalLabel
        self.status = status
        self.inferredFields = inferredFields
        self.missingRequired = missingRequired
        self.sideEffects = sideEffects
        self.versions = versions
        self.executedObjectId = executedObjectId
    }

    /// Backward compatible decoder — earlier proposal metadata shapes lacked versions/inferred/etc.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.kind = try c.decode(String.self, forKey: .kind)
        self.title = try c.decode(String.self, forKey: .title)
        self.summary = try c.decode(String.self, forKey: .summary)
        self.pills = try c.decodeIfPresent([String].self, forKey: .pills) ?? []
        self.fields = try c.decodeIfPresent([AIProposalField].self, forKey: .fields) ?? []
        self.sourcePrompt = try c.decodeIfPresent(String.self, forKey: .sourcePrompt) ?? ""
        self.command = try c.decode(AICommandPayload.self, forKey: .command)
        self.approvalLabel = try c.decodeIfPresent(String.self, forKey: .approvalLabel) ?? "Approve"
        self.status = try c.decodeIfPresent(Status.self, forKey: .status) ?? .pending
        self.inferredFields = try c.decodeIfPresent([String].self, forKey: .inferredFields) ?? []
        self.missingRequired = try c.decodeIfPresent([String].self, forKey: .missingRequired) ?? []
        self.sideEffects = try c.decodeIfPresent([String].self, forKey: .sideEffects) ?? []
        self.versions = try c.decodeIfPresent([ProposalVersion].self, forKey: .versions) ?? []
        self.executedObjectId = try c.decodeIfPresent(UUID.self, forKey: .executedObjectId)
    }

    private enum CodingKeys: String, CodingKey {
        case kind, title, summary, pills, fields, sourcePrompt, command, approvalLabel, status
        case inferredFields, missingRequired, sideEffects, versions, executedObjectId
    }

    /// True when the card is ready for the user to approve — no missing required fields and the status is pending.
    var isApprovable: Bool {
        status == .pending && missingRequired.isEmpty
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

    var proposalCard: AIProposalCard? {
        guard let proposalRaw = metadata["proposal"] else { return nil }
        return Self.decode(AIProposalCard.self, from: proposalRaw)
    }

    func updatingProposalStatus(_ status: AIProposalCard.Status, executedObjectId: UUID? = nil, appendVersion: ProposalVersion? = nil) -> ChatMessage {
        guard let proposal = proposalCard else { return self }
        var versions = proposal.versions
        if let v = appendVersion { versions.append(v) }
        let updated = AIProposalCard(
            kind: proposal.kind,
            title: proposal.title,
            summary: proposal.summary,
            pills: proposal.pills,
            fields: proposal.fields,
            sourcePrompt: proposal.sourcePrompt,
            command: proposal.command,
            approvalLabel: proposal.approvalLabel,
            status: status,
            inferredFields: proposal.inferredFields,
            missingRequired: proposal.missingRequired,
            sideEffects: proposal.sideEffects,
            versions: versions,
            executedObjectId: executedObjectId ?? proposal.executedObjectId
        )
        return replacing(proposal: updated)
    }

    /// Replaces the embedded proposal wholesale (e.g. after a field edit regenerates the card).
    func replacing(proposal: AIProposalCard) -> ChatMessage {
        var updatedMetadata = metadata
        updatedMetadata["proposal"] = Self.encodeToJSONObject(proposal)
        return ChatMessage(
            id: id,
            chatId: chatId,
            senderId: senderId,
            senderType: senderType,
            content: content,
            createdAt: createdAt,
            metadata: updatedMetadata
        )
    }

    private static func decode<T: Decodable>(_ type: T.Type, from raw: Any) -> T? {
        guard JSONSerialization.isValidJSONObject(raw),
              let data = try? JSONSerialization.data(withJSONObject: raw) else {
            return nil
        }
        return try? JSONDecoder().decode(type, from: data)
    }

    private static func encodeToJSONObject<T: Encodable>(_ value: T) -> Any? {
        guard let data = try? JSONEncoder().encode(value),
              let object = try? JSONSerialization.jsonObject(with: data) else {
            return nil
        }
        return object
    }
}
