import SwiftUI

struct CallQuestionSheet: View {
    let question: String
    let businessName: String
    let onAnswer: (String) -> Void

    @State private var answer = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                VStack(spacing: 12) {
                    Image(systemName: "phone.bubble.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(.green)

                    Text("Call Agent needs your input")
                        .font(.headline)

                    Text("While on the call with \(businessName):")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Text(question)
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal)
                }
                .padding(.top, 32)

                TextField("Type your answer...", text: $answer, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(2...5)
                    .focused($isFocused)
                    .padding(.horizontal)
                    .onSubmit { sendAnswer() }

                Button(action: sendAnswer) {
                    Text("Send to Call Agent")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(canSend ? Color.green : Color.gray)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(!canSend)
                .padding(.horizontal)

                Spacer()
            }
            .navigationTitle("Call Question")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { isFocused = true }
        }
    }

    private var canSend: Bool {
        !answer.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func sendAnswer() {
        guard canSend else { return }
        onAnswer(answer.trimmingCharacters(in: .whitespaces))
    }
}
