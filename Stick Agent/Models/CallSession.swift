import Foundation

struct CallQuestion: Identifiable, Sendable {
    let id: String
    let question: String
}

@Observable
final class CallSession: Identifiable {
    let id: UUID
    let callId: String
    let businessName: String
    let businessPhone: String
    var status: String
    var transcript: String?
    var outcome: String?
    var pendingQuestion: CallQuestion?

    init(
        callId: String,
        businessName: String,
        businessPhone: String,
        status: String = "initiated"
    ) {
        self.id = UUID()
        self.callId = callId
        self.businessName = businessName
        self.businessPhone = businessPhone
        self.status = status
    }
}
