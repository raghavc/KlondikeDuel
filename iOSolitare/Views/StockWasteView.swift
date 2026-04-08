import SwiftUI

struct StockWasteView: View {
    @Environment(GameViewModel.self) private var viewModel

    var body: some View {
        HStack(spacing: 8) {
            // MARK: Stock Pile
            stockButton

            // MARK: Waste Pile
            wasteCard
        }
    }

    // MARK: - Stock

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
            Group {
                if let state = viewModel.gameState, state.stock.isEmpty {
                    // Stock exhausted — show recycle icon
                    ZStack {
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(Color.white.opacity(0.3), lineWidth: 1.5)
                            .frame(width: CardView.width, height: CardView.height)
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                } else {
                    // Cards remain
                    ZStack {
                        ForEach(0..<min(3, viewModel.gameState?.stock.count ?? 0), id: \.self) { i in
                            CardView(card: Card(id: UUID(), suit: .clubs, rank: .ace, isFaceUp: false))
                                .offset(x: CGFloat(i) * 0.5, y: CGFloat(-i) * 0.8)
                        }
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Waste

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

            CardView(card: top, isHinted: isHinted)
                .draggable(
                    CardStack(cards: [top], sourceColumn: nil, cardIndex: nil)
                ) {
                    CardView(card: top)
                }
                .onTapGesture {
                    // Quick tap to auto-move to foundation if possible
                    viewModel.attemptMove(.wasteToFoundation)
                }
        } else {
            // Empty waste placeholder
            RoundedRectangle(cornerRadius: 7)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
                .frame(width: CardView.width, height: CardView.height)
        }
    }
}
