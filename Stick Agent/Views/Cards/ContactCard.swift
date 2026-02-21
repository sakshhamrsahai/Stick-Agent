import SwiftUI

struct ContactCard: View {
    let contacts: [ContactData]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(contacts.enumerated()), id: \.element.phone) { index, contact in
                if index > 0 {
                    Divider().padding(.horizontal, 12)
                }

                HStack(spacing: 12) {
                    // Initials avatar
                    Text(initials(for: contact.name))
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(.blue.gradient)
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text(contact.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Text(contact.phone)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    // Action buttons
                    Button {
                        if let url = URL(string: "tel:\(contact.phone)") {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Image(systemName: "phone.fill")
                            .font(.caption)
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(.green)
                            .clipShape(Circle())
                    }

                    Button {
                        if let url = URL(string: "sms:\(contact.phone)") {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Image(systemName: "message.fill")
                            .font(.caption)
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(.blue)
                            .clipShape(Circle())
                    }
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 16)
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

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ")
        let first = parts.first?.prefix(1) ?? ""
        let last = parts.count > 1 ? parts.last!.prefix(1) : ""
        return "\(first)\(last)".uppercased()
    }
}
