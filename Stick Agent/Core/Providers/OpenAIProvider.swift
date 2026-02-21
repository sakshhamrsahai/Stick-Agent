import Foundation

struct OpenAIProvider: LLMProvider {
    nonisolated let name = "OpenAI"

    nonisolated func chat(messages: [Message], tools: [ToolDefinition], systemPrompt: String) async throws -> LLMResponse {
        let body = buildBody(messages: messages, tools: tools, systemPrompt: systemPrompt, stream: false)
        let request = try buildRequest(body: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let error = String(data: data, encoding: .utf8) ?? "LLM request failed"
            throw LLMError.requestFailed(error)
        }
        return try Self.parseResponse(data)
    }

    nonisolated func stream(messages: [Message], tools: [ToolDefinition], systemPrompt: String) -> AsyncThrowingStream<StreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let body = buildBody(messages: messages, tools: tools, systemPrompt: systemPrompt, stream: true)
                    let request = try buildRequest(body: body)
                    let (bytes, response) = try await URLSession.shared.bytes(for: request)

                    guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                        throw LLMError.requestFailed("Stream request failed")
                    }

                    var pendingCalls: [Int: PendingCall] = [:]

                    for try await line in bytes.lines {
                        guard line.hasPrefix("data: ") else { continue }
                        let payload = String(line.dropFirst(6))
                        guard payload != "[DONE]",
                              let data = payload.data(using: .utf8),
                              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                              let choices = json["choices"] as? [[String: Any]],
                              let choice = choices.first else { continue }

                        if let finishReason = choice["finish_reason"] as? String, !finishReason.isEmpty {
                            // Emit completed tool calls
                            for (_, pending) in pendingCalls.sorted(by: { $0.key < $1.key }) {
                                let args = (try? JSONSerialization.jsonObject(with: Data(pending.arguments.utf8)) as? [String: Any]) ?? [:]
                                continuation.yield(.toolCall(ToolCall(id: pending.callId, name: pending.name, arguments: args)))
                            }
                            continuation.yield(.done)
                            continuation.finish()
                            return
                        }

                        guard let delta = choice["delta"] as? [String: Any] else { continue }

                        if let content = delta["content"] as? String {
                            continuation.yield(.text(content))
                        }

                        if let toolCallDeltas = delta["tool_calls"] as? [[String: Any]] {
                            for tc in toolCallDeltas {
                                let index = tc["index"] as? Int ?? 0
                                if let id = tc["id"] as? String {
                                    let fn = tc["function"] as? [String: Any]
                                    let name = fn?["name"] as? String ?? ""
                                    pendingCalls[index] = PendingCall(callId: id, name: name)
                                }
                                if let fn = tc["function"] as? [String: Any],
                                   let argsDelta = fn["arguments"] as? String {
                                    pendingCalls[index]?.arguments += argsDelta
                                }
                            }
                        }
                    }

                    continuation.yield(.done)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

// MARK: - Private

private struct PendingCall: Sendable {
    let callId: String
    let name: String
    var arguments = ""
}

private extension OpenAIProvider {
    nonisolated func buildBody(messages: [Message], tools: [ToolDefinition], systemPrompt: String, stream: Bool) -> [String: Any] {
        var converted: [[String: Any]] = [["role": "system", "content": systemPrompt]]

        for msg in messages {
            switch msg.role {
            case .system:
                converted.append(["role": "system", "content": msg.content])
            case .user:
                converted.append(["role": "user", "content": msg.content])
            case .assistant:
                converted.append(["role": "assistant", "content": msg.content])
            case .functionCall:
                converted.append([
                    "role": "assistant",
                    "tool_calls": [[
                        "id": msg.toolCallId ?? "",
                        "type": "function",
                        "function": [
                            "name": msg.functionCallName ?? "",
                            "arguments": msg.content
                        ] as [String: Any]
                    ] as [String: Any]]
                ])
            case .tool:
                converted.append([
                    "role": "tool",
                    "tool_call_id": msg.toolCallId ?? "",
                    "content": msg.content
                ])
            }
        }

        let encodedTools = Self.encodeTools(tools)
        var body: [String: Any] = [
            "model": Config.openAIModel,
            "messages": converted
        ]
        if !encodedTools.isEmpty { body["tools"] = encodedTools }
        if stream { body["stream"] = true }
        return body
    }

    nonisolated func buildRequest(body: [String: Any]) throws -> URLRequest {
        let url = URL(string: "https://api.openai.com/v1/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(Config.openAIKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return request
    }

    nonisolated static func encodeTools(_ tools: [ToolDefinition]) -> [[String: Any]] {
        tools.compactMap { tool in
            switch tool {
            case .builtIn:
                return nil // OpenAI chat completions has no built-in tools
            case .function(let name, let description, let parameters, let required):
                var properties: [String: [String: String]] = [:]
                for param in parameters {
                    properties[param.name] = ["type": param.type, "description": param.description]
                }
                return [
                    "type": "function",
                    "function": [
                        "name": name,
                        "description": description,
                        "parameters": [
                            "type": "object",
                            "properties": properties,
                            "required": required
                        ] as [String: Any]
                    ] as [String: Any]
                ] as [String: Any]
            }
        }
    }

    nonisolated static func parseResponse(_ data: Data) throws -> LLMResponse {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any] else {
            throw LLMError.invalidResponse
        }

        let text = message["content"] as? String
        var toolCalls: [ToolCall] = []

        if let tcs = message["tool_calls"] as? [[String: Any]] {
            for tc in tcs {
                let id = tc["id"] as? String ?? UUID().uuidString
                let fn = tc["function"] as? [String: Any] ?? [:]
                let name = fn["name"] as? String ?? ""
                let argsString = fn["arguments"] as? String ?? "{}"
                let args = (try? JSONSerialization.jsonObject(with: Data(argsString.utf8)) as? [String: Any]) ?? [:]
                toolCalls.append(ToolCall(id: id, name: name, arguments: args))
            }
        }

        return LLMResponse(text: text, toolCalls: toolCalls)
    }
}
