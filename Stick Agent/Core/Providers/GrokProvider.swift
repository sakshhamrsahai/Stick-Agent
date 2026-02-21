import Foundation

struct GrokProvider: LLMProvider {
    nonisolated let name = "Grok"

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

                    var pendingCalls: [String: PendingCall] = [:]

                    for try await line in bytes.lines {
                        guard line.hasPrefix("data: ") else { continue }
                        let payload = String(line.dropFirst(6))
                        guard payload != "[DONE]",
                              let data = payload.data(using: .utf8),
                              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                              let type = json["type"] as? String else { continue }

                        switch type {
                        case "response.output_text.delta":
                            if let delta = json["delta"] as? String {
                                continuation.yield(.text(delta))
                            }

                        case "response.output_item.added":
                            if let item = json["item"] as? [String: Any],
                               item["type"] as? String == "function_call" {
                                let itemId = json["item_id"] as? String ?? item["id"] as? String ?? UUID().uuidString
                                let callId = item["call_id"] as? String ?? itemId
                                let name = item["name"] as? String ?? ""
                                pendingCalls[itemId] = PendingCall(callId: callId, name: name)
                            }

                        case "response.function_call_arguments.delta":
                            if let delta = json["delta"] as? String,
                               let itemId = json["item_id"] as? String {
                                pendingCalls[itemId]?.arguments += delta
                            }

                        case "response.output_item.done":
                            if let item = json["item"] as? [String: Any],
                               item["type"] as? String == "function_call" {
                                let callId = item["call_id"] as? String ?? ""
                                let name = item["name"] as? String ?? ""
                                let argsString = item["arguments"] as? String ?? "{}"
                                let args = (try? JSONSerialization.jsonObject(with: Data(argsString.utf8)) as? [String: Any]) ?? [:]
                                continuation.yield(.toolCall(ToolCall(id: callId, name: name, arguments: args)))
                            }

                        case "response.completed":
                            continuation.yield(.done)
                            continuation.finish()
                            return

                        default:
                            break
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

private extension GrokProvider {
    nonisolated func buildBody(messages: [Message], tools: [ToolDefinition], systemPrompt: String, stream: Bool) -> [String: Any] {
        var input: [[String: Any]] = [["role": "system", "content": systemPrompt]]

        for msg in messages {
            switch msg.role {
            case .system:
                input.append(["role": "system", "content": msg.content])
            case .functionCall:
                input.append([
                    "type": "function_call",
                    "call_id": msg.toolCallId ?? "",
                    "name": msg.functionCallName ?? "",
                    "arguments": msg.content
                ])
            case .tool:
                input.append([
                    "type": "function_call_output",
                    "call_id": msg.toolCallId ?? "",
                    "output": msg.content
                ])
            default:
                input.append(["role": msg.role.rawValue, "content": msg.content])
            }
        }

        var body: [String: Any] = [
            "model": Config.grokModel,
            "input": input,
            "tools": Self.encodeTools(tools)
        ]
        if stream { body["stream"] = true }
        return body
    }

    nonisolated func buildRequest(body: [String: Any]) throws -> URLRequest {
        let url = URL(string: "https://api.x.ai/v1/responses")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(Config.grokKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return request
    }

    nonisolated static func encodeTools(_ tools: [ToolDefinition]) -> [[String: Any]] {
        tools.map { tool in
            switch tool {
            case .builtIn(let type):
                return ["type": type]
            case .function(let name, let description, let parameters, let required):
                var properties: [String: [String: String]] = [:]
                for param in parameters {
                    properties[param.name] = ["type": param.type, "description": param.description]
                }
                return [
                    "type": "function",
                    "name": name,
                    "description": description,
                    "parameters": [
                        "type": "object",
                        "properties": properties,
                        "required": required
                    ] as [String: Any]
                ] as [String: Any]
            }
        }
    }

    nonisolated static func parseResponse(_ data: Data) throws -> LLMResponse {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let output = json["output"] as? [[String: Any]] else {
            throw LLMError.invalidResponse
        }

        var text: String?
        var toolCalls: [ToolCall] = []

        for item in output {
            guard let type = item["type"] as? String else { continue }

            if type == "message", let content = item["content"] as? [[String: Any]] {
                for part in content {
                    if let partText = part["text"] as? String {
                        text = (text ?? "") + partText
                    }
                }
            } else if type == "function_call" {
                let callId = item["call_id"] as? String ?? UUID().uuidString
                let name = item["name"] as? String ?? ""
                let argsString = item["arguments"] as? String ?? "{}"
                let args = (try? JSONSerialization.jsonObject(with: Data(argsString.utf8)) as? [String: Any]) ?? [:]
                toolCalls.append(ToolCall(id: callId, name: name, arguments: args))
            }
        }

        return LLMResponse(text: text, toolCalls: toolCalls)
    }
}
