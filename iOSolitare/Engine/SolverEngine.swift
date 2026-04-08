import Foundation

/// DFS solver with Zobrist hashing and a transposition table.
/// Runs as a Swift `actor` so it is naturally thread-safe.
actor SolverEngine {

    // MARK: - Zobrist Table
    // Pre-generated at init: one random UInt64 per (cardIndex 0–51, position 0–13, faceUp 0|1)
    // Positions: tableau col 0–6 (0–6), stock (7), waste (8), foundation suit 0–3 (9–12)
    // Total: 52 × 14 × 2 = 1,456 entries
    private let zobrist: [[[UInt64]]]  // [cardIndex][position][faceUp]

    init() {
        var rng = Xoshiro256(seed: 0xDEADBEEFCAFEBABE)
        zobrist = (0..<52).map { _ in
            (0..<14).map { _ in
                [rng.next(), rng.next()]
            }
        }
    }

    // MARK: - Public API

    /// Returns true if the state has at least one path to a win.
    /// Conservative: returns true on budget exhaustion (never blocks play on timeout).
    /// Node budget: 300,000. Typical mid-game check: <5ms on A13+.
    func isLive(_ state: GameState) -> Bool {
        var visited = Set<UInt64>()
        var nodeCount = 0
        return dfs(state: state, visited: &visited, nodeCount: &nodeCount, budget: 300_000)
    }

    /// Returns the best next move for the hint system.
    func bestHint(for state: GameState) -> Move? {
        let moves = KlondikeRules.legalMoves(in: state)
        guard !moves.isEmpty else { return nil }

        func score(_ move: Move) -> Int {
            guard let next = try? KlondikeRules.apply(move, to: state) else { return -1 }

            // Check if this move flips a previously face-down card
            let flipsCard = next.tableau.enumerated().contains { i, col in
                i < state.tableau.count &&
                col.last?.isFaceUp == true &&
                state.tableau[i].last?.isFaceUp == false
            }
            // Check if this move empties a column
            let emptiesCol = next.tableau.contains { $0.isEmpty }

            switch (flipsCard, emptiesCol) {
            case (true, _):  return 100
            case (_, true):  return 80
            default: break
            }
            switch move {
            case .drawFromStock:         return 40
            case .tableauToFoundation,
                 .wasteToFoundation:    return 20
            default:                     return 10
            }
        }

        return moves.max(by: { score($0) < score($1) })
    }

    // MARK: - DFS

    private func dfs(
        state: GameState,
        visited: inout Set<UInt64>,
        nodeCount: inout Int,
        budget: Int
    ) -> Bool {
        if state.isWon { return true }
        if nodeCount >= budget { return true } // conservative on timeout
        nodeCount += 1

        let hash = zobristHash(state)
        if visited.contains(hash) { return false }
        visited.insert(hash)

        let moves = KlondikeRules.legalMoves(in: state)
            .sorted { moveScore($0) > moveScore($1) }

        for move in moves {
            guard let next = try? KlondikeRules.apply(move, to: state) else { continue }
            if dfs(state: next, visited: &visited, nodeCount: &nodeCount, budget: budget) {
                return true
            }
        }
        return false
    }

    private func moveScore(_ move: Move) -> Int {
        switch move {
        case .tableauToFoundation, .wasteToFoundation: return 4
        case .tableauToTableau:                         return 3
        case .wasteToTableau:                           return 2
        case .drawFromStock:                            return 1
        case .resetStock:                               return 0
        }
    }

    // MARK: - Zobrist Hashing

    private func zobristHash(_ state: GameState) -> UInt64 {
        var hash: UInt64 = 0

        func xorCard(_ card: Card, position: Int) {
            let cardIdx = card.suit.rawValue * 13 + card.rank.rawValue - 1
            hash ^= zobrist[cardIdx][position][card.isFaceUp ? 1 : 0]
        }

        for (col, column) in state.tableau.enumerated() {
            for card in column { xorCard(card, position: col) }
        }
        for card in state.stock  { xorCard(card, position: 7) }
        for card in state.waste  { xorCard(card, position: 8) }
        for (suit, pile) in state.foundations {
            for card in pile { xorCard(card, position: 9 + suit.rawValue) }
        }
        return hash
    }
}
