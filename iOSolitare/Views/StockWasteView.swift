import SwiftUI

struct StockWasteView: View {
    @Environment(GameViewModel.self) private var viewModel
    let namespace: Namespace.ID

    var body: some View {
        HStack(spacing: 8) {
            stockButton
            wasteCard
        }
    }

    private var stockButton: some View {
        Button {
            if let state = viewModel.gameState {
                if state.stock.isEmpty && !state.waste.isEmpty {
                    viewModel.attemptMove(.resetStock)
                } else if !state.stock.isEmpty {
                    viewModel.attemptMove(.drawFromStock)
                }
            }
        } label: {
            if let state = viewModel.gameState, state.stock.isEmpty {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.white.opacity(0.3), lineWidth: 1.5)
                        .frame(width: CardView.width, height: CardView.height)
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                }
            } else {
                ZStack {
                    ForEach(0..<min(3, viewModel.gameState?.stock.count ?? 0), id: \.self) { i in
                        CardView(card: Card(id: UUID(), suit: .clubs, rank: .ace, isFaceUp: false))
                            .offset(x: CGFloat(i) * 0.6, y: CGFloat(-i) * 1.0)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle().size(width: CardView.width + 12, height: CardView.height + 12))
    }

    @ViewBuilder
    private var wasteCard: some View {
        if let top = viewModel.gameState?.waste.last {
            let isHinted: Bool = {
                guard let hint = viewModel.hintMove else { return false }
                switch hint {
                case .wasteToFoundation, .wasteToTableau: return true
                default: return false
                }
            }()
            let isShaking = viewModel.shakingCard?.id == top.id

            CardView(card: top, isHinted: isHinted, shaking: isShaking)
                .matchedGeometryEffect(id: top.id, in: namespace)
                .draggable(CardStack(cards: [top], sourceColumn: nil, cardIndex: nil)) {
                    CardView(card: top)
                }
                .onTapGesture { viewModel.tapMoveWasteCard() }
                .contentShape(Rectangle().size(width: CardView.width + 12, height: CardView.height + 12))
        } else {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
                .frame(width: CardView.width, height: CardView.height)
        }
    }
}
