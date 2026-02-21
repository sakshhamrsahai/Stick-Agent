import SwiftUI

struct ActiveCallBanner: View {
    let call: CallSession
    var onDismiss: (() -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            Button {
                onDismiss?()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.white.opacity(0.8))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Calling \(call.businessName)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)

                Text(statusLabel)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
            }

            Spacer()

            Image(systemName: "phone.fill")
                .foregroundStyle(.white)
        }
        .padding()
        .background(Color.green.gradient)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
        .padding(.top, 8)
    }

    private var statusLabel: String {
        switch call.status {
        case "initiated": return "Setting up call..."
        case "calling", "ringing": return "Ringing..."
        case "in-progress": return "In progress"
        case "completed": return "Completed"
        case "failed": return "Failed"
        case "transferred": return "Transferring to you..."
        default: return call.status
        }
    }
}
