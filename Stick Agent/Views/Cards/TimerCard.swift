import SwiftUI

struct TimerCard: View {
    let data: TimerData

    private var endDate: Date {
        data.scheduledAt.addingTimeInterval(TimeInterval(data.minutes * 60))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: "timer")
                    .font(.title3)
                    .foregroundStyle(.purple)

                Text(data.label)
                    .font(.subheadline.weight(.semibold))

                Spacer()
            }

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let remaining = endDate.timeIntervalSince(context.date)
                if remaining > 0 {
                    Text(formatted(remaining))
                        .font(.system(.title, design: .monospaced).weight(.medium))
                        .foregroundStyle(.purple)
                        .contentTransition(.numericText())
                } else {
                    Text("Done!")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.green)
                }
            }
        }
        .cardFrame(accent: .purple)
        .transition(.asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .opacity
        ))
    }

    private func formatted(_ interval: TimeInterval) -> String {
        let total = Int(interval)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }
}
