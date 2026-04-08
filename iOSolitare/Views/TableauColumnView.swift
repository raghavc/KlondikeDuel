import SwiftUI

struct TableauColumnView: View {
    let column: [Card]
    let columnIndex: Int
    let hintMove: Move?
    @Environment(GameViewModel.self) private var viewModel

    // Fan offsets
    private let faceDownOffset: CGFloat = 18
    private let faceUpOffset: CGFloat = 28

    var body: some View {
        ZStack(alignment: .top) {
            // Empty column placeholder
            RoundedRectangle(cornerRadius: 7)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
                .frame(width: CardView.width, height: CardView.height)

            ForEach(Array(column.enumerated()), id: \.element.id) { index, card in
                let isHinted = checkIfHinted(card: card, at: index)

                Group {
                    if card.isFaceUp {
                        CardView(card: card, isHinted: isHinted)
                            .offset(y: offsetFor(index: index))
                            .draggable(
                                CardStack(
                                    cards: Array(column[index...]),
                                    sourceColumn: columnIndex,
                                    cardIndex: index
                                )
                            ) {
                                // Drag preview — fanned stack
                                stackPreview(from: index)
                            }
                    } else {
                        CardView(card: card, isHinted: false)
                            .offset(y: offsetFor(index: index))
                    }
                }
            }
        }
        .frame(width: CardView.width, height: totalHeight + CardView.height)
        .contentShape(Rectangle())
        .dropDestination(for: CardStack.self) { stacks, _ in
            guard let stack = stacks.first,
                  let firstCard = stack.cards.first else { return false }

            // Validate before accepting
            guard KlondikeRules.canPlaceOnTableau(firstCard, column: column) else {
                return false
            }

            // Determine move type and apply
            if let srcCol = stack.sourceColumn, let cardIdx = stack.cardIndex {
                viewModel.attemptMove(
                    .tableauToTableau(fromCol: srcCol, cardIndex: cardIdx, toCol: columnIndex)
                )
            } else {
                // Came from waste
                viewModel.attemptMove(.wasteToTableau(column: columnIndex))
            }
            return true
        }
    }

    // MARK: - Helpers

    private func offsetFor(index: Int) -> CGFloat {
        guard index > 0 else { return 0 }
        var offset: CGFloat = 0
        for i in 0..<index {
            offset += column[i].isFaceUp ? faceUpOffset : faceDownOffset
        }
        return offset
    }

    private var totalHeight: CGFloat {
        guard !column.isEmpty else { return 0 }
        return offsetFor(index: column.count - 1)
    }

    private func checkIfHinted(card: Card, at index: Int) -> Bool {
        guard let hint = hintMove else { return false }
        switch hint {
        case .tableauToTableau(let fromCol, let cardIndex, _):
            return fromCol == columnIndex && index >= cardIndex && card.isFaceUp
        case .tableauToFoundation(let fromCol):
            return fromCol == columnIndex && index == column.count - 1
        default:
            return false
        }
    }

    @ViewBuilder
    private func stackPreview(from startIndex: Int) -> some View {
        ZStack(alignment: .top) {
            ForEach(Array(column[startIndex...].enumerated()), id: \.element.id) { i, card in
                CardView(card: card)
                    .offset(y: CGFloat(i) * 22)
            }
        }
        .frame(width: CardView.width,
               height: CardView.height + CGFloat(column.count - startIndex - 1) * 22)
    }
}
