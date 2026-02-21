import Foundation
import AuthenticationServices

struct GoogleTokens: Codable, Sendable {
    let accessToken: String
    let refreshToken: String
    let expiresAt: Date
    let email: String
}

@Observable
final class GmailAuthService: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = GmailAuthService()

    var isSignedIn: Bool { tokens != nil }
    var email: String { tokens?.email ?? "" }

    private(set) var tokens: GoogleTokens?

    // OAuth config — set these in Config.swift or here
    private let clientId = "" // Set your Google OAuth iOS client ID
    private let redirectScheme = "com.sticklLC.stick-agent"
    private let redirectURI = "com.sticklLC.stick-agent:/oauth2callback"
    private let scopes = "https://www.googleapis.com/auth/gmail.readonly https://www.googleapis.com/auth/gmail.modify"

    private let keychainKey = "gmail_tokens"

    override init() {
        super.init()
        loadTokens()
    }

    // MARK: - Sign In

    func signIn() async throws -> GoogleTokens {
        let authURL = buildAuthURL()

        let callbackURL: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: authURL, callback: .customScheme(redirectScheme)) { url, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let url {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(throwing: GmailAuthError.cancelled)
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            session.start()
        }

        guard let code = extractCode(from: callbackURL) else {
            throw GmailAuthError.noCode
        }

        let tokens = try await exchangeCode(code)
        self.tokens = tokens
        saveTokens(tokens)
        return tokens
    }

    func signOut() {
        tokens = nil
        KeychainHelper.delete(key: keychainKey)
    }

    // MARK: - Token Refresh

    func validAccessToken() async throws -> String {
        guard var currentTokens = tokens else { throw GmailAuthError.notSignedIn }

        if currentTokens.expiresAt > Date().addingTimeInterval(60) {
            return currentTokens.accessToken
        }

        // Refresh
        let newTokens = try await refreshAccessToken(currentTokens.refreshToken)
        currentTokens = GoogleTokens(
            accessToken: newTokens.accessToken,
            refreshToken: currentTokens.refreshToken,
            expiresAt: newTokens.expiresAt,
            email: currentTokens.email
        )
        self.tokens = currentTokens
        saveTokens(currentTokens)
        return currentTokens.accessToken
    }

    // MARK: - ASWebAuthenticationPresentationContextProviding

    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
            if let window = scene?.keyWindow { return window }
            return UIWindow(windowScene: scene!)
        }
    }

    // MARK: - Private

    private func buildAuthURL() -> URL {
        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: scopes),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent")
        ]
        return components.url!
    }

    private func extractCode(from url: URL) -> String? {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "code" })?
            .value
    }

    private func exchangeCode(_ code: String) async throws -> GoogleTokens {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let body = [
            "code=\(code)",
            "client_id=\(clientId)",
            "redirect_uri=\(redirectURI)",
            "grant_type=authorization_code"
        ].joined(separator: "&")
        request.httpBody = body.data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]

        guard let accessToken = json["access_token"] as? String,
              let refreshToken = json["refresh_token"] as? String,
              let expiresIn = json["expires_in"] as? Int else {
            throw GmailAuthError.tokenExchangeFailed
        }

        let email = try await fetchEmail(accessToken: accessToken)

        return GoogleTokens(
            accessToken: accessToken,
            refreshToken: refreshToken,
            expiresAt: Date().addingTimeInterval(TimeInterval(expiresIn)),
            email: email
        )
    }

    private func refreshAccessToken(_ refreshToken: String) async throws -> (accessToken: String, expiresAt: Date) {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let body = [
            "refresh_token=\(refreshToken)",
            "client_id=\(clientId)",
            "grant_type=refresh_token"
        ].joined(separator: "&")
        request.httpBody = body.data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]

        guard let accessToken = json["access_token"] as? String,
              let expiresIn = json["expires_in"] as? Int else {
            throw GmailAuthError.refreshFailed
        }

        return (accessToken, Date().addingTimeInterval(TimeInterval(expiresIn)))
    }

    private func fetchEmail(accessToken: String) async throws -> String {
        var request = URLRequest(url: URL(string: "https://www.googleapis.com/oauth2/v2/userinfo")!)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        return json["email"] as? String ?? ""
    }

    private func saveTokens(_ tokens: GoogleTokens) {
        guard let data = try? JSONEncoder().encode(tokens) else { return }
        KeychainHelper.save(key: keychainKey, data: data)
    }

    private func loadTokens() {
        guard let data = KeychainHelper.load(key: keychainKey),
              let saved = try? JSONDecoder().decode(GoogleTokens.self, from: data) else { return }
        tokens = saved
    }
}

enum GmailAuthError: LocalizedError {
    case cancelled, noCode, tokenExchangeFailed, refreshFailed, notSignedIn

    var errorDescription: String? {
        switch self {
        case .cancelled: "Sign-in was cancelled"
        case .noCode: "No authorization code received"
        case .tokenExchangeFailed: "Failed to exchange authorization code"
        case .refreshFailed: "Failed to refresh access token"
        case .notSignedIn: "Not signed in to Gmail"
        }
    }
}
