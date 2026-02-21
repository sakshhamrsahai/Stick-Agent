import AVFoundation
import Foundation
import UIKit

@Observable
final class ConversationManager {
    var messages: [Message] = []
    var isListening = false
    var isSpeaking = false
    var isThinking = false
    var isStreaming = false
    var streamingText = ""
    var activeCall: CallSession?
    var userProfile = UserProfile.loadSaved()
    private(set) var currentConversationId: UUID = UUID()

    private let recorder = AudioRecorder()
    private let player = AudioPlayer()
    private(set) var memories: [[String: Any]] = []
    private var silenceObserver: Any?
    private var callTimeoutTask: Task<Void, Never>?
    private var ttsTask: Task<Void, Never>?
    private var processingTask: Task<Void, Never>?
    private var pollingTask: Task<Void, Never>?
    private var autoSpeak = false
    private var conversationTimestamp = Date()

    var isRecording: Bool { recorder.isRecording }

    // MARK: - Session Lifecycle

    func startSession() async {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
        } catch {
            print("Audio session setup error: \(error)")
        }

        loadConversation()
        await loadMemories()
        silenceObserver = NotificationCenter.default.addObserver(
            forName: .silenceDetected,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, self.isListening else { return }
            Task { await self.stopListeningAndProcess() }
        }
    }

    func clearConversation() {
        messages = []
        saveConversation()
    }

    func newConversation() {
        saveConversation()
        currentConversationId = UUID()
        messages = []
        conversationTimestamp = Date()
    }

    func switchConversation(to id: UUID) {
        saveConversation()
        currentConversationId = id
        if let conversation = ConversationStore.load(id: id) {
            messages = conversation.messages
            conversationTimestamp = conversation.timestamp
        } else {
            messages = []
            conversationTimestamp = Date()
        }
    }

    // MARK: - Voice Input

    func startListening() {
        guard !isListening else { return }
        interruptCurrentResponse()
        do {
            try recorder.startRecording()
            isListening = true
        } catch {
            print("Recording error: \(error)")
        }
    }

    func stopListeningAndProcess() async {
        guard isListening else { return }
        isListening = false
        guard let audioData = recorder.stopRecording() else { return }

        isThinking = true
        autoSpeak = true

        do {
            let transcript = try await WhisperService.transcribe(audioData)
            guard !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                isThinking = false
                return
            }

            conversationTimestamp = Date()
            messages.append(Message(role: .user, content: transcript))
            processingTask = Task {
                do {
                    try await processLLMResponse()
                } catch {
                    if !Task.isCancelled {
                        print("Processing error: \(error)")
                        messages.append(Message(role: .assistant, content: "Error: \(error.localizedDescription)"))
                    }
                }
                isThinking = false
                saveConversation()
            }
        } catch {
            print("Transcription error: \(error)")
            messages.append(Message(role: .assistant, content: "Error: \(error.localizedDescription)"))
            isThinking = false
            saveConversation()
        }
    }

    // MARK: - Text Input

    func sendText(_ text: String) async {
        interruptCurrentResponse()
        autoSpeak = false

        conversationTimestamp = Date()
        messages.append(Message(role: .user, content: text))

        isThinking = true

        processingTask = Task {
            do {
                try await processLLMResponse()
            } catch {
                if !Task.isCancelled {
                    print("Processing error: \(error)")
                    messages.append(Message(role: .assistant, content: "Error: \(error.localizedDescription)"))
                }
            }
            isThinking = false
            saveConversation()
        }
    }

    // MARK: - Speaking

    func speak(_ text: String) async {
        isSpeaking = true
        do {
            let audioData = try await TTSService.synthesize(text)
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                do {
                    try player.play(audioData) {
                        continuation.resume()
                    }
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        } catch {
            print("TTS error: \(error)")
        }
        isSpeaking = false
    }

    func speakMessage(_ message: Message) {
        if isSpeaking {
            stopSpeaking()
            return
        }
        let spoken = TTSSanitizer.summarize(message.content)
        guard !spoken.isEmpty else { return }
        ttsTask = Task {
            await speak(spoken)
        }
    }

    func stopSpeaking() {
        ttsTask?.cancel()
        ttsTask = nil
        player.stop()
        isSpeaking = false
    }

    func interruptCurrentResponse() {
        processingTask?.cancel()
        processingTask = nil
        ttsTask?.cancel()
        ttsTask = nil
        player.stop()

        if isStreaming, !streamingText.isEmpty {
            messages.append(Message(role: .assistant, content: streamingText + " [interrupted]"))
        }

        isSpeaking = false
        isStreaming = false
        isThinking = false
        streamingText = ""
    }

    // MARK: - Streaming LLM Processing

    private func processLLMResponse() async throws {
        var shouldContinue = true

        while shouldContinue {
            guard !Task.isCancelled else { return }
            shouldContinue = false
            streamingText = ""
            var accumulatedText = ""
            var toolCalls: [ToolCall] = []

            let stream = LLMService.stream(
                messages: messages,
                memories: memories,
                userProfile: userProfile
            )

            isThinking = false
            isStreaming = true

            for try await event in stream {
                guard !Task.isCancelled else { return }
                switch event {
                case .text(let token):
                    accumulatedText += token
                    streamingText = accumulatedText

                case .toolCall(let call):
                    toolCalls.append(call)

                case .done:
                    break
                }
            }

            isStreaming = false
            streamingText = ""

            if !toolCalls.isEmpty {
                for call in toolCalls {
                    guard !Task.isCancelled else { return }
                    let argsJSON = (try? JSONSerialization.data(withJSONObject: call.arguments))
                        .flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
                    messages.append(Message(
                        role: .functionCall,
                        content: argsJSON,
                        toolCallId: call.id,
                        functionCallName: call.name
                    ))

                    let (result, richContent) = await ToolHandler.handle(
                        call,
                        userPhone: userProfile.phone,
                        userName: userProfile.name,
                        messages: messages,
                        userLatitude: userProfile.latitude,
                        userLongitude: userProfile.longitude
                    )
                    messages.append(Message(role: .tool, content: result, toolCallId: call.id, richContent: richContent))

                    if call.name == "make_call" {
                        if let callId = extractCallId(from: result), callId != "unknown" {
                            let business = call.arguments["business_name"] as? String ?? "Business"
                            let phone = call.arguments["phone_number"] as? String ?? ""
                            print("[Call] Starting monitoring for callId: \(callId), business: \(business)")
                            activeCall = CallSession(callId: callId, businessName: business, businessPhone: phone, status: "calling")
                            startCallMonitoring(callId: callId)
                        } else {
                            print("[Call] Warning: No valid call ID extracted from result, monitoring disabled")
                        }
                    }
                }

                isThinking = true
                shouldContinue = true
            } else if !accumulatedText.isEmpty {
                messages.append(Message(role: .assistant, content: accumulatedText))

                if autoSpeak {
                    let spoken = TTSSanitizer.summarize(accumulatedText)
                    enqueueTTS(spoken)
                    await waitForTTSCompletion()
                }
            }

            if toolCalls.contains(where: { $0.name == "save_memory" || $0.name == "delete_memory" }) {
                await loadMemories()
            }
        }
    }

    // MARK: - TTS Queue

    private func enqueueTTS(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        isSpeaking = true
        let previous = ttsTask
        ttsTask = Task {
            await previous?.value
            guard !Task.isCancelled else { return }
            do {
                let audioData = try await TTSService.synthesize(trimmed)
                guard !Task.isCancelled else { return }
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                    do {
                        try player.play(audioData) { continuation.resume() }
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            } catch {
                if !Task.isCancelled { print("TTS chunk error: \(error)") }
            }
        }
    }

    private func waitForTTSCompletion() async {
        await ttsTask?.value
        ttsTask = nil
        isSpeaking = false
    }

    // MARK: - Call Monitoring (Supabase Realtime)

    private func startCallMonitoring(callId: String) {
        print("[Call] Starting call monitoring for callId: \(callId)")
        RealtimeService.shared.connect()

        RealtimeService.shared.subscribe(
            channel: "call-status-\(callId)",
            table: "call_logs",
            event: "UPDATE",
            filter: "vapi_call_id=eq.\(callId)"
        ) { [weak self] data in
            guard let self, let record = data["record"] as? [String: Any] else { return }
            Task { await self.handleCallStatusUpdate(record) }
        }

        RealtimeService.shared.subscribe(
            channel: "call-questions-\(callId)",
            table: "call_questions",
            event: "INSERT",
            filter: "call_id=eq.\(callId)"
        ) { [weak self] data in
            guard let self, let record = data["record"] as? [String: Any] else { return }
            Task { self.handleCallQuestion(record) }
        }

        callTimeoutTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(120))
            guard let self, self.activeCall != nil else { return }
            self.endCallMonitoring()
        }

        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard let self, self.activeCall != nil else { return }
                print("[Call] Polling call_logs for callId: \(callId)")
                if let rows = try? await SupabaseService.shared.query(
                    path: "call_logs?vapi_call_id=eq.\(callId)&select=*"
                ), let record = rows.first,
                   let status = record["status"] as? String {
                    print("[Call] Poll result — status: \(status)")
                    if ["completed", "failed", "ended", "transferred"].contains(status) {
                        let hasContent = (record["transcript"] as? String)?.isEmpty == false
                                      || (record["outcome"] as? String)?.isEmpty == false
                        if hasContent || status == "transferred" {
                            await self.handleCallStatusUpdate(record)
                            return
                        }
                        // Data not ready yet — keep polling
                    }
                }
            }
        }
    }

    private func handleCallStatusUpdate(_ record: [String: Any]) async {
        guard activeCall != nil else {
            print("[Call] handleCallStatusUpdate ignored — activeCall already nil")
            return
        }
        let status = record["status"] as? String ?? "unknown"
        print("[Call] Status update received: \(status)")
        activeCall?.status = status

        switch status {
        case "transferred":
            let businessName = activeCall?.businessName ?? "the business"
            endCallMonitoring()

            messages.append(Message(
                role: .system,
                content: "The call with \(businessName) is being transferred to the user's phone. Let them know their phone will ring shortly."
            ))
            autoSpeak = true
            isThinking = true
            processingTask?.cancel()
            processingTask = Task {
                do {
                    try await processLLMResponse()
                } catch {
                    if !Task.isCancelled {
                        messages.append(Message(role: .assistant, content: "The call with \(businessName) is being transferred to your phone. It should ring shortly."))
                    }
                }
                isThinking = false
                saveConversation()
            }

        case "completed", "failed", "ended":
            let businessName = activeCall?.businessName ?? "Unknown"
            let transcript = record["transcript"] as? String
            let outcome = record["outcome"] as? String
            endCallMonitoring()

            var resultParts = ["Call with \(businessName) \(status)."]
            if let outcome, !outcome.isEmpty { resultParts.append("Outcome: \(outcome)") }
            if let transcript, !transcript.isEmpty { resultParts.append("Transcript:\n\(transcript)") }
            if resultParts.count == 1 { resultParts.append("No further details available.") }

            let callSummary = resultParts.joined(separator: "\n")
            messages.append(Message(role: .system, content: callSummary))

            autoSpeak = true
            isThinking = true
            processingTask?.cancel()
            processingTask = Task {
                do {
                    try await processLLMResponse()
                } catch {
                    if !Task.isCancelled {
                        messages.append(Message(role: .assistant, content: callSummary))
                    }
                }
                isThinking = false
                saveConversation()
            }

        default:
            break
        }
    }

    private func handleCallQuestion(_ record: [String: Any]) {
        let questionId = record["id"] as? String ?? ""
        let question = record["question"] as? String ?? ""
        guard !question.isEmpty else { return }
        activeCall?.pendingQuestion = CallQuestion(id: questionId, question: question)
    }

    func answerCallQuestion(_ answer: String) async {
        guard let question = activeCall?.pendingQuestion else { return }

        do {
            try await SupabaseService.shared.update(
                table: "call_questions",
                column: "id",
                value: question.id,
                set: ["answer": answer, "status": "answered"]
            )
        } catch {
            print("Failed to send answer: \(error)")
        }

        messages.append(Message(
            role: .system,
            content: "During the call, the agent asked: \"\(question.question)\" — You answered: \"\(answer)\""
        ))
        saveConversation()
        activeCall?.pendingQuestion = nil
    }

    func dismissCallBanner() {
        endCallMonitoring()
    }

    private func endCallMonitoring() {
        callTimeoutTask?.cancel()
        callTimeoutTask = nil
        pollingTask?.cancel()
        pollingTask = nil
        activeCall = nil
        RealtimeService.shared.disconnect()
    }

    // MARK: - Scene Phase

    func appDidEnterBackground() {
        guard activeCall != nil else { return }
        beginBackgroundCallMonitoring()
    }

    func appDidBecomeActive() {
        guard activeCall != nil else { return }
        RealtimeService.shared.connect()
    }

    private func beginBackgroundCallMonitoring() {
        let taskId = UIApplication.shared.beginBackgroundTask(withName: "CallMonitoring")
        guard taskId != .invalid else { return }

        Task {
            while activeCall != nil {
                try? await Task.sleep(for: .seconds(1))
            }
            UIApplication.shared.endBackgroundTask(taskId)
        }
    }

    // MARK: - Persistence

    private func saveConversation() {
        guard !messages.isEmpty else { return }
        let title = autoTitle()
        let lastMessage = messages.last(where: { $0.role == .user || $0.role == .assistant })?.content ?? ""
        let conversation = Conversation(
            id: currentConversationId,
            title: title,
            lastMessage: String(lastMessage.prefix(100)),
            timestamp: conversationTimestamp,
            messages: messages
        )
        ConversationStore.save(conversation)
    }

    private func loadConversation() {
        // Start fresh on launch — existing conversations accessible from the list
    }

    private func autoTitle() -> String {
        if let firstUser = messages.first(where: { $0.role == .user }) {
            return String(firstUser.content.prefix(40))
        }
        return "New Conversation"
    }

    // MARK: - Memory

    func refreshMemories() async {
        await loadMemories()
    }

    private func loadMemories() async {
        do {
            memories = try await SupabaseService.shared.select(from: "memories")
        } catch {
            print("Failed to load memories: \(error)")
        }
    }

    // MARK: - Helpers

    private func extractCallId(from result: String) -> String? {
        guard let range = result.range(of: "Call ID: ") else { return nil }
        let id = String(result[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        return id.isEmpty ? nil : id
    }

    deinit {
        if let observer = silenceObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}
