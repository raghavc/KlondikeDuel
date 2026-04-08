import SwiftUI

/// A transferable wrapper for dragging one or more cards.
struct CardStack: Transferable, Codable, Sendable {
    let cards: [Card]
    let sourceColumn: Int?
    let cardIndex: Int?

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .data)
    }
}

// MARK: - Shake Modifier

struct ShakeEffect: GeometryEffect {
    var amount: CGFloat = 8
    var shakesPerUnit: CGFloat = 3
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let angle = sin(animatableData * .pi * shakesPerUnit) * amount
        return ProjectionTransform(CGAffineTransform(translationX: angle, y: 0))
    }
}

// MARK: - CardView

struct CardView: View {
    let card: Card
    var isHinted: Bool = false
    var shaking: Bool = false

    // Static defaults used for layout calculations before environment is injected
    static let width: CGFloat  = 62
    static let height: CGFloat = 88

    @Environment(\.cardSize) private var size
    @State private var shakePhase: CGFloat = 0

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(card.isFaceUp ? Color.white : Color(red: 0.15, green: 0.28, blue: 0.62))
                .shadow(color: .black.opacity(0.28), radius: 3, x: 0, y: 2)

            if card.isFaceUp { CardFaceView(card: card) } else { CardBackView() }

            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.black.opacity(0.12), lineWidth: 0.5)

            if isHinted {
                RoundedRectangle(cornerRadius: 8).stroke(Color.yellow, lineWidth: 2.5).opacity(0.9)
                RoundedRectangle(cornerRadius: 8).fill(Color.yellow.opacity(0.15))
            }
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle().inset(by: -4))
        .modifier(ShakeEffect(animatableData: shakePhase))
        .onChange(of: shaking) { _, trigger in
            guard trigger else { return }
            shakePhase = 0
            withAnimation(.linear(duration: 0.45)) { shakePhase = 1 }
        }
    }
}

#Preview {
    HStack(spacing: 12) {
        CardView(card: Card(id: UUID(), suit: .hearts, rank: .ace,   isFaceUp: true))
        CardView(card: Card(id: UUID(), suit: .spades, rank: .king,  isFaceUp: true), isHinted: true)
        CardView(card: Card(id: UUID(), suit: .diamonds, rank: .ten, isFaceUp: false))
    }
    .padding()
    .background(Color(red: 0.18, green: 0.42, blue: 0.22))
}
