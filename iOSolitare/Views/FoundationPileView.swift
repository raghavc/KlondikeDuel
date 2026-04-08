import SwiftUI

struct FoundationPileView: View {
    let suit: Suit
    @Environment(GameViewModel.self) private var viewModel

    private var pile: [Card] {
        viewModel.gameState?.foundations[suit] ?? []
    }

    private var topCard: Card? { pile.last }

    private var isHinted: Bool {
        guard let hint = viewModel.hintMove else { return false }
        switch hint {
        case .tableauToFoundation(let col):
            guard let gameState = viewModel.gameState,
                  let top = gameState.tableau[col].last else { return false }
            return top.suit == suit
        case .wasteToFoundation:
            return viewModel.gameState?.waste.last?.suit == suit
        default:
            return false
        }
    }

    var body: some View {
        ZStack {
            // Base slot
            RoundedRectangle(cornerRadius: 7)
                .stroke(Color.white.opacity(0.22), lineWidth: 1)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color.white.opacity(0.04))
                )
                .frame(width: CardView.width, height: CardView.height)

            // Suit symbol placeholder
            if topCard == nil {
                Image(systemName: suit.filledSymbol)
                    .font(.system(size: 22))
                    .foregroundStyle(.white.opacity(0.25))
            }

            // Top card of pile
            if let card = topCard {
                CardView(card: card, isHinted: isHinted)
            }

            // Hint highlight on empty pile (for aces)
            if topCard == nil && isHinted {
                RoundedRectangle(cornerRadius: 7)
                    .fill(Color.yellow.opacity(0.35))
                    .frame(width: CardView.width, height: CardView.height)
            }
        }
        .frame(width: CardView.width, height: CardView.height)
        .dropDestination(for: CardStack.self) { stacks, _ in
            guard let stack = stacks.first,
                  let card = stack.cards.first,
                  stack.cards.count == 1, // only single cards go to foundation
                  card.suit == suit else { return false }

            let foundations = viewModel.gameState?.foundations ?? [:]
            guard KlondikeRules.canFoundation(card, foundations: foundations) else {
                return false
            }

            if let srcCol = stack.sourceColumn {
                // From tableau — need to confirm it's the top card
                let col = viewModel.gameState?.tableau[srcCol]
                if col?.last?.id == card.id {
                    viewModel.attemptMove(.tableauToFoundation(fromCol: srcCol))
                    return true
                }
            } else {
                // From waste
                viewModel.attemptMove(.wasteToFoundation)
                return true
            }
            return false
        }
    }
}
