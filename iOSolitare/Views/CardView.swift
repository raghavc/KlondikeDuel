import SwiftUI

/// A transferable wrapper for dragging one or more cards.
struct CardStack: Transferable, Codable, Sendable {
    let cards: [Card]
    let sourceColumn: Int?  // nil if from waste
    let cardIndex: Int?     // index in source column of the bottom card of the stack

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .data)
    }
}

// MARK: - CardView

struct CardView: View {
    let card: Card
    var isHinted: Bool = false

    static let width: CGFloat = 56
    static let height: CGFloat = 80

    var body: some View {
        RoundedRectangle(cornerRadius: 7)
            .fill(card.isFaceUp ? Color.white : Color(red: 0.15, green: 0.30, blue: 0.60))
            .overlay {
                if card.isFaceUp {
                    CardFaceView(card: card)
                } else {
                    CardBackView()
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 7)
                    .stroke(Color.black.opacity(0.18), lineWidth: 0.5)
            }
            .overlay {
                if isHinted {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color.yellow.opacity(0.40))
                        .animation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true),
                                   value: isHinted)
                }
            }
            .frame(width: Self.width, height: Self.height)
            .shadow(color: .black.opacity(0.25), radius: 2, x: 0, y: 1)
    }
}

#Preview {
    HStack(spacing: 8) {
        CardView(card: Card(id: UUID(), suit: .hearts, rank: .ace, isFaceUp: true))
        CardView(card: Card(id: UUID(), suit: .spades, rank: .king, isFaceUp: true), isHinted: true)
        CardView(card: Card(id: UUID(), suit: .diamonds, rank: .ten, isFaceUp: false))
    }
    .padding()
    .background(Color(red: 0.18, green: 0.42, blue: 0.22))
}
