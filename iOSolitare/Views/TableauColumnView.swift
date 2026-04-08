import SwiftUI

struct TableauColumnView: View {
    let column: [Card]
    let columnIndex: Int
    let hintMove: Move?
    let namespace: Namespace.ID
    @Environment(GameViewModel.self) private var viewModel
    @Environment(\.cardSize) private var cardSize

    private var faceDownOffset: CGFloat { cardSize.height * 0.18 }
    private var faceUpOffset:   CGFloat { cardSize.height * 0.34 }

    var body: some View {
        ZStack(alignment: .top) {
            // Empty column placeholder
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
                .frame(width: cardSize.width, height: cardSize.height)

            ForEach(Array(column.enumerated()), id: \.element.id) { index, card in
                let isHinted  = checkIfHinted(card: card, at: index)
                let isShaking = viewModel.shakingCard?.id == card.id

                Group {
                    if card.isFaceUp {
                        CardView(card: card, isHinted: isHinted, shaking: isShaking)
                            .draggable(
                                CardStack(cards: Array(column[index...]),
                                          sourceColumn: columnIndex,
                                          cardIndex: index)
                            ) { stackPreview(from: index) }
                            .onTapGesture {
                                viewModel.tapMove(card: card,
                                                  fromTableauCol: columnIndex,
                                                  cardIndex: index)
                            }
                    } else {
                        CardView(card: card, isHinted: false, shaking: false)
                    }
                }
                // Use padding instead of offset so matchedGeometryEffect sees
                // the correct absolute position (offset() doesn't change layout frame)
                .padding(.top, offsetFor(index: index))
                .matchedGeometryEffect(id: card.id, in: namespace)
                .zIndex(Double(index))
                .frame(width: cardSize.width, alignment: .top)
            }
        }
        .frame(width: cardSize.width, height: totalHeight + cardSize.height, alignment: .top)
        .contentShape(Rectangle())
        .dropDestination(for: CardStack.self) { stacks, _ in
            guard let stack = stacks.first,
                  let firstCard = stack.cards.first else { return false }
            guard KlondikeRules.canPlaceOnTableau(firstCard, column: column) else { return false }
            if let srcCol = stack.sourceColumn, let cardIdx = stack.cardIndex {
                viewModel.attemptMove(.tableauToTableau(fromCol: srcCol,
                                                        cardIndex: cardIdx,
                                                        toCol: columnIndex))
            } else {
                viewModel.attemptMove(.wasteToTableau(column: columnIndex))
            }
            return true
        }
    }

    // MARK: - Helpers

    private func offsetFor(index: Int) -> CGFloat {
        (0..<index).reduce(0) { acc, i in
            acc + (column[i].isFaceUp ? faceUpOffset : faceDownOffset)
        }
    }

    private var totalHeight: CGFloat {
        column.isEmpty ? 0 : offsetFor(index: column.count - 1)
    }

    private func checkIfHinted(card: Card, at index: Int) -> Bool {
        guard let hint = hintMove else { return false }
        switch hint {
        case .tableauToTableau(let fromCol, let cardIndex, _):
            return fromCol == columnIndex && index >= cardIndex && card.isFaceUp
        case .tableauToFoundation(let fromCol):
            return fromCol == columnIndex && index == column.count - 1
        default: return false
        }
    }

    @ViewBuilder
    private func stackPreview(from startIndex: Int) -> some View {
        ZStack(alignment: .top) {
            ForEach(Array(column[startIndex...].enumerated()), id: \.element.id) { i, card in
                CardView(card: card)
                    .padding(.top, CGFloat(i) * faceUpOffset)
                    .frame(width: cardSize.width, alignment: .top)
            }
        }
        .frame(width: cardSize.width,
               height: cardSize.height + CGFloat(column.count - startIndex - 1) * faceUpOffset)
    }
}
