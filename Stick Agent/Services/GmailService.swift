import Foundation

@Observable
final class GmailService {
    static let shared = GmailService()

    var isSignedIn: Bool { GmailAuthService.shared.isSignedIn }

    private let baseURL = "https://gmail.googleapis.com/gmail/v1/users/me"

    // MARK: - Public API

    func getRecentEmails(count: Int = 10) async throws -> [EmailSummary] {
        let token = try await GmailAuthService.shared.validAccessToken()
        let json = try await request(path: "/messages?maxResults=\(count)", token: token)

        guard let messages = json["messages"] as? [[String: Any]] else { return [] }

        var results: [EmailSummary] = []
        for msg in messages.prefix(count) {
            guard let id = msg["id"] as? String else { continue }
            if let detail = try? await fetchMessageSummary(id: id, token: token) {
                results.append(detail)
            }
        }
        return results
    }

    func searchEmails(query: String, maxResults: Int = 20) async throws -> [EmailSummary] {
        let token = try await GmailAuthService.shared.validAccessToken()
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        let json = try await request(path: "/messages?q=\(encoded)&maxResults=\(maxResults)", token: token)

        guard let messages = json["messages"] as? [[String: Any]] else { return [] }

        var results: [EmailSummary] = []
        for msg in messages.prefix(maxResults) {
            guard let id = msg["id"] as? String else { continue }
            if let detail = try? await fetchMessageSummary(id: id, token: token) {
                results.append(detail)
            }
        }
        return results
    }

    func getEmailDetail(id: String) async throws -> EmailDetailData {
        let token = try await GmailAuthService.shared.validAccessToken()
        let json = try await request(path: "/messages/\(id)?format=full", token: token)

        let headers = extractHeaders(from: json)
        let body = extractBody(from: json)
        let labels = json["labelIds"] as? [String] ?? []

        return EmailDetailData(
            id: id,
            from: headers["From"] ?? "",
            to: (headers["To"] ?? "").components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) },
            subject: headers["Subject"] ?? "(no subject)",
            body: body,
            date: parseEmailDate(headers["Date"] ?? ""),
            isUnread: labels.contains("UNREAD"),
            labels: labels
        )
    }

    func modifyEmail(id: String, addLabels: [String], removeLabels: [String]) async throws {
        let token = try await GmailAuthService.shared.validAccessToken()
        let body: [String: Any] = [
            "addLabelIds": addLabels,
            "removeLabelIds": removeLabels
        ]
        _ = try await request(path: "/messages/\(id)/modify", token: token, method: "POST", body: body)
    }

    func getUnreadCount() async throws -> Int {
        let token = try await GmailAuthService.shared.validAccessToken()
        let json = try await request(path: "/messages?q=is:unread&maxResults=1", token: token)
        return json["resultSizeEstimate"] as? Int ?? 0
    }

    // MARK: - Private

    private func fetchMessageSummary(id: String, token: String) async throws -> EmailSummary {
        let json = try await request(path: "/messages/\(id)?format=metadata&metadataHeaders=From&metadataHeaders=Subject&metadataHeaders=Date", token: token)

        let headers = extractHeaders(from: json)
        let labels = json["labelIds"] as? [String] ?? []
        let snippet = json["snippet"] as? String ?? ""

        return EmailSummary(
            id: id,
            from: headers["From"] ?? "",
            subject: headers["Subject"] ?? "(no subject)",
            snippet: snippet,
            date: parseEmailDate(headers["Date"] ?? ""),
            isUnread: labels.contains("UNREAD"),
            isStarred: labels.contains("STARRED"),
            labels: labels
        )
    }

    @discardableResult
    private func request(path: String, token: String, method: String = "GET", body: [String: Any]? = nil) async throws -> [String: Any] {
        guard let url = URL(string: baseURL + path) else { throw GmailError.invalidURL }

        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        let (data, response) = try await URLSession.shared.data(for: req)

        if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode >= 400 {
            throw GmailError.apiFailed(httpResponse.statusCode)
        }

        return (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
    }

    private func extractHeaders(from json: [String: Any]) -> [String: String] {
        guard let payload = json["payload"] as? [String: Any],
              let headers = payload["headers"] as? [[String: Any]] else { return [:] }

        var result: [String: String] = [:]
        for header in headers {
            if let name = header["name"] as? String, let value = header["value"] as? String {
                result[name] = value
            }
        }
        return result
    }

    private func extractBody(from json: [String: Any]) -> String {
        guard let payload = json["payload"] as? [String: Any] else { return "" }

        // Try direct body
        if let body = payload["body"] as? [String: Any],
           let data = body["data"] as? String {
            return decodeBase64URL(data)
        }

        // Try parts
        if let parts = payload["parts"] as? [[String: Any]] {
            for part in parts {
                let mimeType = part["mimeType"] as? String ?? ""
                if mimeType == "text/plain",
                   let body = part["body"] as? [String: Any],
                   let data = body["data"] as? String {
                    return decodeBase64URL(data)
                }
            }
            // Fallback to first part with data
            for part in parts {
                if let body = part["body"] as? [String: Any],
                   let data = body["data"] as? String {
                    return decodeBase64URL(data)
                }
            }
        }

        return ""
    }

    private func decodeBase64URL(_ string: String) -> String {
        var base64 = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")

        let remainder = base64.count % 4
        if remainder > 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }

        guard let data = Data(base64Encoded: base64) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private func parseEmailDate(_ string: String) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        // Try common email date formats
        for format in [
            "EEE, d MMM yyyy HH:mm:ss Z",
            "d MMM yyyy HH:mm:ss Z",
            "EEE, d MMM yyyy HH:mm:ss z"
        ] {
            formatter.dateFormat = format
            if let date = formatter.date(from: string) { return date }
        }
        return Date()
    }
}

enum GmailError: LocalizedError {
    case invalidURL
    case apiFailed(Int)

    var errorDescription: String? {
        switch self {
        case .invalidURL: "Invalid Gmail API URL"
        case .apiFailed(let code): "Gmail API error (HTTP \(code))"
        }
    }
}
