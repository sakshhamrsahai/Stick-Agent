import SwiftUI

struct CardFrame: ViewModifier {
    var accent: Color = .clear

    func body(content: Content) -> some View {
        HStack(spacing: 0) {
            if accent != .clear {
                RoundedRectangle(cornerRadius: 2)
                    .fill(accent)
                    .frame(width: 3)
                    .padding(.vertical, 8)
            }

            content
                .padding(EdgeInsets(
                    top: 16,
                    leading: accent == .clear ? 16 : 12,
                    bottom: 16,
                    trailing: 16
                ))
        }
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
    }
}

extension View {
    func cardFrame(accent: Color = .clear) -> some View {
        modifier(CardFrame(accent: accent))
    }
}
