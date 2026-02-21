import SwiftUI

struct ConversationView: View {
    @Bindable var manager: ConversationManager
    @State private var inputText = ""
    @FocusState private var isTextFieldFocused: Bool

    private var showQuestionSheet: Binding<Bool> {
        Binding(
            get: { manager.activeCall?.pendingQuestion != nil },
            set: { if !$0 { manager.activeCall?.pendingQuestion = nil } }
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemBackground).ignoresSafeArea()

                VStack(spacing: 0) {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 12) {
                                ForEach(manager.messages.filter {
                                    $0.role == .user || $0.role == .assistant || ($0.role == .tool && $0.richContent != nil)
                                }) { message in
                                    MessageBubble(message: message, manager: manager)
                                        .id(message.id)
                                }

                                if manager.isStreaming, !manager.streamingText.isEmpty {
                                    StreamingView(text: manager.streamingText)
                                        .id("streaming")
                                }
                            }
                            .padding()
                        }
                        .scrollDismissesKeyboard(.interactively)
                        .onTapGesture { isTextFieldFocused = false }
                        .onChange(of: manager.messages.count) {
                            if let last = manager.messages.last(where: { $0.role == .user || $0.role == .assistant }) {
                                withAnimation {
                                    proxy.scrollTo(last.id, anchor: .bottom)
                                }
                            }
                        }
                        .onChange(of: manager.streamingText) {
                            if manager.isStreaming {
                                withAnimation {
                                    proxy.scrollTo("streaming", anchor: .bottom)
                                }
                            }
                        }
                    }

                    statusView
                        .padding(.bottom, 4)

                    inputBar
                        .padding(.horizontal)
                        .padding(.bottom, 16)
                }

                if let call = manager.activeCall {
                    VStack {
                        ActiveCallBanner(call: call) {
                            manager.dismissCallBanner()
                        }
                        Spacer()
                    }
                }
            }
            .sheet(isPresented: showQuestionSheet) {
                if let call = manager.activeCall, let q = call.pendingQuestion {
                    CallQuestionSheet(
                        question: q.question,
                        businessName: call.businessName
                    ) { answer in
                        Task { await manager.answerCallQuestion(answer) }
                    }
                }
            }
            .navigationTitle("Stick")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        ConversationListView(manager: manager)
                    } label: {
                        Image(systemName: "list.bullet")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        manager.newConversation()
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var statusView: some View {
        Group {
            if manager.isListening {
                Label("Listening...", systemImage: "waveform")
                    .foregroundStyle(.blue)
                    .font(.subheadline)
            } else if manager.isThinking {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Thinking...")
                        .font(.subheadline)
                        .foregroundStyle(.purple)
                }
            } else if manager.isStreaming {
                HStack(spacing: 6) {
                    PulsingDot()
                    Text("Responding...")
                        .font(.subheadline)
                        .foregroundStyle(.green)
                }
            } else if manager.isSpeaking {
                Button {
                    manager.stopSpeaking()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "speaker.wave.2.fill")
                            .symbolEffect(.variableColor.iterative)
                        Text("Speaking... tap to stop")
                            .font(.subheadline)
                    }
                    .foregroundStyle(.orange)
                }
                .buttonStyle(.plain)
            }
        }
        .animation(.smooth, value: manager.isListening)
        .animation(.smooth, value: manager.isThinking)
        .animation(.smooth, value: manager.isStreaming)
        .animation(.smooth, value: manager.isSpeaking)
        .transition(.opacity.combined(with: .scale))
    }

    private var inputBar: some View {
        HStack(spacing: 8) {
            TextField("Message Stick...", text: $inputText, axis: .vertical)
                .lineLimit(1...5)
                .focused($isTextFieldFocused)
                .onSubmit { sendCurrentText() }
                .disabled(manager.isListening)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

            Button {
                if manager.isListening {
                    Task { await manager.stopListeningAndProcess() }
                } else if hasText {
                    sendCurrentText()
                } else {
                    manager.startListening()
                }
            } label: {
                Image(systemName: actionIcon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(actionColor)
                    .clipShape(Circle())
            }
            .sensoryFeedback(.impact, trigger: manager.isListening)
            .padding(.trailing, 6)
        }
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(manager.isListening ? Color.red.opacity(0.8) : .clear, lineWidth: 2)
                .shadow(color: manager.isListening ? .red.opacity(0.5) : .clear, radius: 6)
        )
    }

    private var hasText: Bool {
        !inputText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var actionIcon: String {
        if manager.isListening { return "stop.fill" }
        if hasText { return "arrow.up" }
        return "mic.fill"
    }

    private var actionColor: Color {
        if manager.isListening { return .red }
        return .blue
    }

    private func sendCurrentText() {
        let text = inputText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        inputText = ""
        isTextFieldFocused = false
        Task { await manager.sendText(text) }
    }
}

struct MessageBubble: View {
    let message: Message
    let manager: ConversationManager

    private var isUser: Bool { message.role == .user }

    var body: some View {
        HStack(alignment: .bottom) {
            if isUser { Spacer(minLength: 60) }

            if let rich = message.richContent {
                RichContentView(content: rich, manager: manager)
            } else if isUser {
                Text(message.content)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.blue)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
            } else {
                // Assistant: adaptive content with left accent bar
                HStack(alignment: .top, spacing: 10) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(
                            LinearGradient(
                                colors: [.blue, .purple],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 2)

                    VStack(alignment: .leading, spacing: 0) {
                        AdaptiveMessageView(blocks: message.contentBlocks)

                        // Per-message play button
                        HStack {
                            Spacer()
                            Button {
                                manager.speakMessage(message)
                            } label: {
                                Image(systemName: manager.isSpeaking ? "stop.circle.fill" : "speaker.wave.2")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.top, 6)
                    }
                }
                .padding(.vertical, 4)
            }

            if !isUser && message.richContent == nil { Spacer() }
        }
    }
}

struct StreamingView: View {
    let text: String
    @State private var cursorVisible = true

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 1)
                .fill(
                    LinearGradient(
                        colors: [.blue, .purple],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 2)

            Text(text + (cursorVisible ? " |" : ""))
                .foregroundStyle(.primary)
                .animation(.smooth, value: text)
        }
        .padding(.vertical, 4)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.5).repeatForever()) {
                cursorVisible.toggle()
            }
        }
    }
}

struct PulsingDot: View {
    @State private var isAnimating = false

    var body: some View {
        Circle()
            .fill(.green)
            .frame(width: 8, height: 8)
            .scaleEffect(isAnimating ? 1.3 : 0.8)
            .opacity(isAnimating ? 1 : 0.5)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.8).repeatForever()) {
                    isAnimating = true
                }
            }
    }
}
