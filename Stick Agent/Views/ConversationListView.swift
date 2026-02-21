import SwiftUI

struct ConversationListView: View {
    @Bindable var manager: ConversationManager
    @Environment(\.dismiss) private var dismiss
    @State private var conversations: [Conversation] = []

    var body: some View {
        List {
            ForEach(conversations) { conversation in
                Button {
                    manager.switchConversation(to: conversation.id)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(conversation.title)
                                .font(.headline)
                                .lineLimit(1)
                            Spacer()
                            if conversation.id == manager.currentConversationId {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.blue)
                                    .font(.caption)
                            }
                        }
                        if !conversation.lastMessage.isEmpty {
                            Text(conversation.lastMessage)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Text(conversation.timestamp, style: .relative)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 4)
                }
                .tint(.primary)
            }
            .onDelete { offsets in
                for index in offsets {
                    let id = conversations[index].id
                    if id == manager.currentConversationId {
                        manager.newConversation()
                    }
                    ConversationStore.delete(id: id)
                }
                conversations = ConversationStore.list()
            }
        }
        .overlay {
            if conversations.isEmpty {
                ContentUnavailableView(
                    "No Conversations",
                    systemImage: "message",
                    description: Text("Start chatting to create your first conversation.")
                )
            }
        }
        .navigationTitle("Conversations")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    manager.newConversation()
                    dismiss()
                } label: {
                    Image(systemName: "square.and.pencil")
                }
            }
        }
        .onAppear {
            conversations = ConversationStore.list()
        }
    }
}
