import SwiftUI

struct CallCard: View {
    let data: CallData
    var activeCall: CallSession?
    @State private var isPulsing = false

    private var isActive: Bool { activeCall != nil }

    private var statusText: String {
        guard let call = activeCall else { return "Ended" }
        switch call.status {
        case "calling", "ringing": return "Calling..."
        case "in-progress": return "In progress"
        case "completed": return "Completed"
        case "failed": return "Failed"
        case "transferred": return "Transferred"
        default: return call.status.capitalized
        }
    }

    private var statusColor: Color {
        guard let call = activeCall else { return .secondary }
        switch call.status {
        case "failed": return .red
        case "completed", "ended": return .secondary
        default: return .green
        }
    }

    private var iconName: String {
        guard activeCall != nil else { return "phone.down" }
        return "phone.arrow.up.right"
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .font(.title3)
                .foregroundStyle(statusColor)
                .scaleEffect(isPulsing && isActive ? 1.15 : 1.0)

            VStack(alignment: .leading, spacing: 2) {
                Text(data.businessName)
                    .font(.subheadline.weight(.semibold))
                Text(data.phone)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(statusText)
                .font(.caption)
                .foregroundStyle(statusColor)
        }
        .cardFrame(accent: statusColor)
        .transition(.asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .opacity
        ))
        .onAppear {
            guard isActive else { return }
            withAnimation(.easeInOut(duration: 0.8).repeatForever()) {
                isPulsing = true
            }
        }
        .onChange(of: isActive) {
            if !isActive {
                withAnimation { isPulsing = false }
            }
        }
    }
}
