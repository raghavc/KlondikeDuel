import Foundation

actor DealGenerator {

    // MARK: - Public API

    /// Generates a Klondike deal from the given seed (deterministic).
    /// Both devices call this with the same seed to get the same GameState.
    static func makeDeal(seed: UInt64) -> GameState {
        var rng = Xoshiro256(seed: seed)
        var deck = buildFullDeck()
        deck.shuffle(using: &rng)
        return layout(deck: deck)
    }

    /// Host-only: iterates seeds until the solver approves one.
    /// Returns the winning seed to share with the peer via MPC.
    static func findSolvableSeed(
        startingSeed: UInt64 = UInt64.random(in: 0...UInt64.max),
        solver: SolverEngine,
        maxAttempts: Int = 100
    ) async -> UInt64 {
        var seed = startingSeed
        for _ in 0..<maxAttempts {
            let state = makeDeal(seed: seed)
            let live = await solver.isLive(state)
            if live { return seed }
            seed &+= 1
        }
        // Fallback: last seed (extremely rare that 100 consecutive are unsolvable)
        return seed
    }

    // MARK: - Private Helpers

    private static func buildFullDeck() -> [Card] {
        Suit.allCases.flatMap { suit in
            Rank.allCases.map { rank in
                Card(id: UUID(), suit: suit, rank: rank, isFaceUp: false)
            }
        }
    }

    private static func layout(deck: [Card]) -> GameState {
        var remaining = deck
        var tableau: [[Card]] = []

        for col in 0..<7 {
            var column: [Card] = []
            for i in 0...col {
                var card = remaining.removeFirst()
                card.isFaceUp = (i == col) // only top card face-up
                column.append(card)
            }
            tableau.append(column)
        }

        let stock = remaining.map { var c = $0; c.isFaceUp = false; return c }

        return GameState(
            tableau: tableau,
            stock: stock,
            waste: [],
            foundations: Dictionary(uniqueKeysWithValues: Suit.allCases.map { ($0, []) })
        )
    }
}
