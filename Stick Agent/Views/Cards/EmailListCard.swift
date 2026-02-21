import SwiftUI

struct EmailListCard: View {
    let data: EmailListData
    var manager: ConversationManager?

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Image(systemName: "envelope.fill")
                    .foregroundStyle(.blue)
                Text(data.query != nil ? "Search: \(data.query!)" : "Recent Emails")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(data.totalCount)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(.secondary.opacity(0.1))
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            // Email list
            VStack(spacing: 0) {
                ForEach(data.emails) { email in
                    EmailRow(email: email, manager: manager)

                    if email.id != data.emails.last?.id {
                        Divider().padding(.leading, 48)
                    }
                }
            }
        }
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
        .transition(.asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .opacity
        ))
    }
}

private struct EmailRow: View {
    let email: EmailSummary
    var manager: ConversationManager?

    private var initials: String {
        let name = email.from.components(separatedBy: "<").first?.trimmingCharacters(in: .whitespaces) ?? email.from
        let words = name.components(separatedBy: " ")
        if words.count >= 2 {
            return String(words[0].prefix(1) + words[1].prefix(1)).uppercased()
        }
        return String(name.prefix(2)).uppercased()
    }

    var body: some View {
        Button {
            if let manager {
                Task { await manager.sendText("Read email \(email.id)") }
            }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                // Unread dot
                ZStack {
                    Text(initials)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(email.isUnread ? .blue : .gray)
                        .clipShape(Circle())

                    if email.isUnread {
                        Circle()
                            .fill(.blue)
                            .frame(width: 8, height: 8)
                            .offset(x: -18)
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(email.from.components(separatedBy: "<").first?.trimmingCharacters(in: .whitespaces) ?? email.from)
                            .font(.subheadline.weight(email.isUnread ? .semibold : .regular))
                            .lineLimit(1)

                        Spacer()

                        Text(relativeDate)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Text(email.subject)
                        .font(.subheadline.weight(email.isUnread ? .medium : .regular))
                        .lineLimit(1)
                        .foregroundStyle(.primary)

                    Text(email.snippet)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .buttonStyle(.plain)
    }

    private var relativeDate: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: email.date, relativeTo: Date())
    }
}
