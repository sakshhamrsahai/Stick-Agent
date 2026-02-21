import SwiftUI

struct ReminderCard: View {
    let data: ReminderData

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "circle")
                .font(.title3)
                .foregroundStyle(.yellow)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(data.title)
                        .font(.subheadline.weight(.semibold))

                    if let list = data.list {
                        Text(list)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.yellow)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.yellow.opacity(0.15))
                            .clipShape(Capsule())
                    }
                }

                if let due = data.dueDate {
                    Text(relativeDue(due))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let notes = data.notes {
                    Text(notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }

            Spacer()
        }
        .cardFrame(accent: .yellow)
        .transition(.asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .opacity
        ))
    }

    private func relativeDue(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return "Due \(formatter.localizedString(for: date, relativeTo: Date()))"
    }
}
