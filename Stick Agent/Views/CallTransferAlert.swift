import SwiftUI

struct CallTransferAlert: ViewModifier {
    let call: CallSession?

    private var isTransferred: Bool {
        call?.status == "transferred"
    }

    func body(content: Content) -> some View {
        content
            .alert("Call Transfer", isPresented: .constant(isTransferred)) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("\(call?.businessName ?? "The business") needs to speak with you — your phone will ring shortly.")
            }
    }
}

extension View {
    func callTransferAlert(call: CallSession?) -> some View {
        modifier(CallTransferAlert(call: call))
    }
}
