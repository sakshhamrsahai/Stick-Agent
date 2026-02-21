import Foundation

final class RealtimeService {
    static let shared = RealtimeService()

    private var webSocket: URLSessionWebSocketTask?
    private var ref = 0
    private var handlers: [String: ([String: Any]) -> Void] = [:]
    private var heartbeatTask: Task<Void, Never>?
    private var receiveTask: Task<Void, Never>?
    var onDisconnect: (() -> Void)?

    private init() {}

    func connect() {
        guard webSocket == nil else { return }

        let host = Config.supabaseURL.replacingOccurrences(of: "https://", with: "wss://")
        guard let url = URL(string: "\(host)/realtime/v1/websocket?apikey=\(Config.supabaseAnonKey)&vsn=1.0.0") else { return }

        let ws = URLSession.shared.webSocketTask(with: url)
        ws.resume()
        webSocket = ws

        receiveTask = Task { [weak self] in
            await self?.receiveLoop()
        }
        heartbeatTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                self?.sendHeartbeat()
            }
        }
    }

    func subscribe(
        channel: String,
        table: String,
        event: String,
        filter: String? = nil,
        handler: @escaping ([String: Any]) -> Void
    ) {
        handlers["\(table):\(event)"] = handler

        ref += 1
        var pgChange: [String: Any] = [
            "event": event,
            "schema": "public",
            "table": table
        ]
        if let filter { pgChange["filter"] = filter }

        send([
            "topic": "realtime:\(channel)",
            "event": "phx_join",
            "payload": [
                "config": ["postgres_changes": [pgChange]],
                "access_token": Config.supabaseAnonKey
            ] as [String: Any],
            "ref": "\(ref)"
        ])
    }

    func disconnect() {
        heartbeatTask?.cancel()
        receiveTask?.cancel()
        heartbeatTask = nil
        receiveTask = nil
        handlers.removeAll()
        webSocket?.cancel(with: .normalClosure, reason: nil)
        webSocket = nil
    }

    // MARK: - Private

    private func send(_ message: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: message),
              let string = String(data: data, encoding: .utf8) else { return }
        webSocket?.send(.string(string)) { error in
            if let error { print("Realtime send error: \(error)") }
        }
    }

    private func sendHeartbeat() {
        ref += 1
        send([
            "topic": "phoenix",
            "event": "heartbeat",
            "payload": [:] as [String: Any],
            "ref": "\(ref)"
        ])
    }

    private func receiveLoop() async {
        while !Task.isCancelled {
            guard let ws = webSocket else { break }
            do {
                let message = try await ws.receive()
                if case .string(let text) = message {
                    processMessage(text)
                }
            } catch {
                print("Realtime connection lost: \(error)")
                break
            }
        }
        onDisconnect?()
    }

    private func processMessage(_ text: String) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let event = json["event"] as? String,
              event == "postgres_changes",
              let payload = json["payload"] as? [String: Any],
              let changeData = payload["data"] as? [String: Any] else { return }

        let table = changeData["table"] as? String ?? ""
        let type = changeData["type"] as? String ?? ""
        handlers["\(table):\(type)"]?(changeData)
    }
}
