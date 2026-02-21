import SwiftUI

struct MemoryCard: View {
    let data: MemoryData

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "brain.head.profile")
                .font(.title3)
                .foregroundStyle(.mint)

            VStack(alignment: .leading, spacing: 6) {
                Text(data.content)
                    .font(.subheadline)
                    .lineLimit(3)

                Text(data.category)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.mint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.mint.opacity(0.15))
                    .clipShape(Capsule())
            }

            Spacer()
        }
        .cardFrame(accent: .mint)
        .transition(.asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .opacity
        ))
    }
}
