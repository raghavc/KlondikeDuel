import SwiftUI

/// Card face rendering — rank + SF Symbol suit top-left, mirrored 180° bottom-right.
/// Inspired by AndrewHocking's SF Symbols approach (no image assets).
struct CardFaceView: View {
    let card: Card

    private var rankFont: Font {
        .system(size: 14, weight: .bold, design: .rounded)
    }
    private var suitFont: Font {
        .system(size: 11, weight: .regular)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // ── Top-left pip ──
            pip
                .padding(.top, 3)
                .padding(.leading, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            // ── Bottom-right pip (rotated 180°) ──
            pip
                .rotationEffect(.degrees(180))
                .padding(.bottom, 3)
                .padding(.trailing, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)

            // ── Center suit symbol ──
            Image(systemName: card.suit.filledSymbol)
                .font(.system(size: 24, weight: .regular))
                .foregroundStyle(card.color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var pip: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(card.rank.display)
                .font(rankFont)
                .foregroundStyle(card.color)
            Image(systemName: card.suit.filledSymbol)
                .font(suitFont)
                .foregroundStyle(card.color)
        }
    }
}

#Preview {
    HStack(spacing: 6) {
        ForEach([Suit.hearts, .clubs, .diamonds, .spades], id: \.rawValue) { suit in
            VStack(spacing: 6) {
                ForEach([Rank.ace, .king, .queen, .ten], id: \.rawValue) { rank in
                    ZStack {
                        RoundedRectangle(cornerRadius: 7).fill(.white)
                        CardFaceView(card: Card(id: UUID(), suit: suit, rank: rank, isFaceUp: true))
                    }
                    .frame(width: 56, height: 80)
                    .shadow(radius: 2)
                }
            }
        }
    }
    .padding()
    .background(Color(red: 0.18, green: 0.42, blue: 0.22))
}
