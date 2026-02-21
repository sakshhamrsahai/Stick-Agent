import Foundation

enum MessageRole: String, Codable, Sendable {
    case system
    case user
    case assistant
    case tool
    case functionCall
}

struct Message: Identifiable, Codable, Sendable {
    let id: UUID
    let role: MessageRole
    let content: String
    let timestamp: Date
    let toolCallId: String?
    let functionCallName: String?
    let richContent: RichContent?

    init(role: MessageRole, content: String, toolCallId: String? = nil, functionCallName: String? = nil, richContent: RichContent? = nil) {
        self.id = UUID()
        self.role = role
        self.content = content
        self.timestamp = Date()
        self.toolCallId = toolCallId
        self.functionCallName = functionCallName
        self.richContent = richContent
    }

    var contentBlocks: [ContentBlock] {
        ContentParser.parse(content)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        role = try container.decode(MessageRole.self, forKey: .role)
        content = try container.decode(String.self, forKey: .content)
        timestamp = try container.decode(Date.self, forKey: .timestamp)
        toolCallId = try container.decodeIfPresent(String.self, forKey: .toolCallId)
        functionCallName = try container.decodeIfPresent(String.self, forKey: .functionCallName)
        richContent = try container.decodeIfPresent(RichContent.self, forKey: .richContent)
    }
}
