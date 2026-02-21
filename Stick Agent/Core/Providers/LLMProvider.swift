import Foundation

// MARK: - Shared Types

struct ToolCall: @unchecked Sendable {
    nonisolated let id: String
    nonisolated let name: String
    nonisolated let arguments: [String: Any]
}

struct LLMResponse: @unchecked Sendable {
    nonisolated let text: String?
    nonisolated let toolCalls: [ToolCall]
}

enum LLMError: LocalizedError {
    case requestFailed(String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .requestFailed(let msg): msg
        case .invalidResponse: "Invalid response from LLM"
        }
    }
}

enum StreamEvent: Sendable {
    case text(String)
    case toolCall(ToolCall)
    case done
}

struct ToolParameter: Sendable {
    let name: String
    let type: String
    let description: String
}

enum ToolDefinition: Sendable {
    case builtIn(String)
    case function(name: String, description: String, parameters: [ToolParameter], required: [String])
}

// MARK: - Provider Protocol

protocol LLMProvider: Sendable {
    nonisolated var name: String { get }
    nonisolated func chat(messages: [Message], tools: [ToolDefinition], systemPrompt: String) async throws -> LLMResponse
    nonisolated func stream(messages: [Message], tools: [ToolDefinition], systemPrompt: String) -> AsyncThrowingStream<StreamEvent, Error>
}
