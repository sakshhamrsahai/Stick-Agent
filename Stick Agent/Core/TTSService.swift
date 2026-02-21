import Foundation

enum TTSService {
    nonisolated static func synthesize(_ text: String) async throws -> Data {
        let url = URL(string: "https://api.openai.com/v1/audio/speech")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(Config.openAIKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: String] = [
            "model": "tts-1",
            "voice": "nova",
            "input": text
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let error = String(data: data, encoding: .utf8) ?? "TTS failed"
            throw TTSError.synthesizeFailed(error)
        }
        return data
    }
}

enum TTSError: LocalizedError {
    case synthesizeFailed(String)
    var errorDescription: String? {
        switch self {
        case .synthesizeFailed(let msg): return msg
        }
    }
}
