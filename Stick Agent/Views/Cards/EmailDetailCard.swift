import SwiftUI

struct EmailDetailCard: View {
    let data: EmailDetailData
    @State private var isBodyExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(data.subject)
                        .font(.headline)

                    Text("From: \(data.from)")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if !data.to.isEmpty {
                        Text("To: \(data.to.joined(separator: ", "))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Text(data.date.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                Spacer()

                if data.isUnread {
                    Circle()
                        .fill(.blue)
                        .frame(width: 8, height: 8)
                }
            }

            Divider()

            // Body
            Text(data.body)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .lineLimit(isBodyExpanded ? nil : 10)
                .frame(maxHeight: isBodyExpanded ? .infinity : 200)

            if data.body.count > 300 {
                Button {
                    withAnimation(.smooth) { isBodyExpanded.toggle() }
                } label: {
                    Text(isBodyExpanded ? "Show less" : "Show more")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.blue)
                }
            }

            Divider()

            // Actions
            HStack(spacing: 16) {
                ActionButton(icon: "star", label: "Star", color: .orange)
                ActionButton(icon: "archivebox", label: "Archive", color: .gray)
                ActionButton(icon: "exclamationmark.triangle", label: "Spam", color: .red)

                Spacer()

                Button {
                    if let url = URL(string: "mailto:\(data.from)?subject=Re: \(data.subject)") {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Label("Reply", systemImage: "arrowshape.turn.up.left")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.blue)
                }
            }
        }
        .padding(16)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
        .transition(.asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .opacity
        ))
    }
}

private struct ActionButton: View {
    let icon: String
    let label: String
    let color: Color

    var body: some View {
        Button {
            // Action handled via manager in parent context
        } label: {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .font(.subheadline)
                Text(label)
                    .font(.caption2)
            }
            .foregroundStyle(color)
        }
        .buttonStyle(.plain)
    }
}
