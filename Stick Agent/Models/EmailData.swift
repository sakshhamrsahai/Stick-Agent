import Foundation

struct EmailListData: Codable, Sendable {
    let type: String
    let emails: [EmailSummary]
    let query: String?
    let totalCount: Int

    init(emails: [EmailSummary], query: String?, totalCount: Int) {
        self.type = "emailList"
        self.emails = emails
        self.query = query
        self.totalCount = totalCount
    }
}

struct EmailSummary: Codable, Sendable, Identifiable {
    let id: String
    let from: String
    let subject: String
    let snippet: String
    let date: Date
    let isUnread: Bool
    let isStarred: Bool
    let labels: [String]
}

struct EmailDetailData: Codable, Sendable {
    let type: String
    let id: String
    let from: String
    let to: [String]
    let subject: String
    let body: String
    let date: Date
    let isUnread: Bool
    let labels: [String]

    init(id: String, from: String, to: [String], subject: String, body: String, date: Date, isUnread: Bool, labels: [String]) {
        self.type = "emailDetail"
        self.id = id
        self.from = from
        self.to = to
        self.subject = subject
        self.body = body
        self.date = date
        self.isUnread = isUnread
        self.labels = labels
    }
}
