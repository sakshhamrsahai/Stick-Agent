import Foundation

struct Conversation: Identifiable, Codable {
    let id: UUID
    var title: String
    var lastMessage: String
    var timestamp: Date
    var messages: [Message]

    init(id: UUID = UUID(), title: String = "New Conversation", lastMessage: String = "", timestamp: Date = Date(), messages: [Message] = []) {
        self.id = id
        self.title = title
        self.lastMessage = lastMessage
        self.timestamp = timestamp
        self.messages = messages
    }
}
