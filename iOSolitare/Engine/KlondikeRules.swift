import Foundation

// MARK: - Move Error

enum MoveError: Error, Sendable {
    case illegalMove(String)
}

// MARK: - Klondike Rules Engine

struct KlondikeRules: Sendable {

    // MARK: - Move Enumeration

    static func legalMoves(in state: GameState) -> [Move] {
        var moves: [Move] = []

        // Draw from stock
        if !state.stock.isEmpty {
            moves.append(.drawFromStock)
        }

        // Reset stock (waste → stock)
        if state.stock.isEmpty && !state.waste.isEmpty {
            moves.append(.resetStock)
        }

        // Waste → foundation
        if let top = state.waste.last, canFoundation(top, foundations: state.foundations) {
            moves.append(.wasteToFoundation)
        }

        // Waste → tableau
        if let top = state.waste.last {
            for col in 0..<7 {
                if canPlaceOnTableau(top, column: state.tableau[col]) {
                    moves.append(.wasteToTableau(column: col))
                }
            }
        }

        // Tableau → foundation
        for col in 0..<7 {
            if let top = state.tableau[col].last, top.isFaceUp,
               canFoundation(top, foundations: state.foundations) {
                moves.append(.tableauToFoundation(fromCol: col))
            }
        }

        // Tableau → tableau
        for fromCol in 0..<7 {
            let column = state.tableau[fromCol]
            if let firstFaceUp = column.firstIndex(where: { $0.isFaceUp }) {
                for cardIndex in firstFaceUp..<column.count {
                    let movingCard = column[cardIndex]
                    for toCol in 0..<7 where toCol != fromCol {
                        if canPlaceOnTableau(movingCard, column: state.tableau[toCol]) {
                            moves.append(.tableauToTableau(
                                fromCol: fromCol,
                                cardIndex: cardIndex,
                                toCol: toCol
                            ))
                        }
                    }
                }
            }
        }

        return moves
    }

    // MARK: - Move Application

    static func apply(_ move: Move, to state: GameState) throws -> GameState {
        var s = state
        switch move {

        case .drawFromStock:
            guard var card = s.stock.popLast() else {
                throw MoveError.illegalMove("Stock empty")
            }
            card.isFaceUp = true
            s.waste.append(card)

        case .resetStock:
            guard s.stock.isEmpty else {
                throw MoveError.illegalMove("Stock not empty")
            }
            s.stock = s.waste.reversed().map { var c = $0; c.isFaceUp = false; return c }
            s.waste = []

        case .wasteToFoundation:
            guard let card = s.waste.last,
                  canFoundation(card, foundations: s.foundations)
            else { throw MoveError.illegalMove("Cannot foundation waste top") }
            s.waste.removeLast()
            s.foundations[card.suit, default: []].append(card)

        case .wasteToTableau(let col):
            guard let card = s.waste.last,
                  canPlaceOnTableau(card, column: s.tableau[col])
            else { throw MoveError.illegalMove("Cannot place waste on column \(col)") }
            s.waste.removeLast()
            s.tableau[col].append(card)

        case .tableauToFoundation(let fromCol):
            guard let card = s.tableau[fromCol].last, card.isFaceUp,
                  canFoundation(card, foundations: s.foundations)
            else { throw MoveError.illegalMove("Cannot foundation column \(fromCol)") }
            s.tableau[fromCol].removeLast()
            s.foundations[card.suit, default: []].append(card)
            flipNewTop(&s.tableau[fromCol])

        case .tableauToTableau(let fromCol, let cardIndex, let toCol):
            let column = s.tableau[fromCol]
            guard cardIndex < column.count, column[cardIndex].isFaceUp,
                  canPlaceOnTableau(column[cardIndex], column: s.tableau[toCol])
            else { throw MoveError.illegalMove("Cannot move stack") }
            let stack = Array(column[cardIndex...])
            s.tableau[fromCol] = Array(column[..<cardIndex])
            flipNewTop(&s.tableau[fromCol])
            s.tableau[toCol].append(contentsOf: stack)
        }

        return s
    }

    // MARK: - Predicates

    static func canStack(bottom: Card, on top: Card) -> Bool {
        bottom.rank.rawValue == top.rank.rawValue - 1 &&
        bottom.suit.isRed != top.suit.isRed
    }

    static func canFoundation(_ card: Card, foundations: [Suit: [Card]]) -> Bool {
        let pile = foundations[card.suit] ?? []
        return pile.isEmpty
            ? card.rank == .ace
            : card.rank.rawValue == ((pile.last?.rank.rawValue ?? 0) + 1)
    }

    static func canPlaceOnTableau(_ card: Card, column: [Card]) -> Bool {
        if column.isEmpty { return card.rank == .king }
        guard let top = column.last, top.isFaceUp else { return false }
        return canStack(bottom: card, on: top)
    }

    // MARK: - Helpers

    private static func flipNewTop(_ column: inout [Card]) {
        guard !column.isEmpty, !column[column.count - 1].isFaceUp else { return }
        column[column.count - 1].isFaceUp = true
    }
}
