struct GameState: Sendable {
    var tableau: [[Card]]           // 7 columns, index 0–6, bottom-to-top order
    var stock: [Card]               // top of stock = last element (.last)
    var waste: [Card]               // top of waste = last element (.last)
    var foundations: [Suit: [Card]] // keyed by suit; ace at [0], king at [12]

    var isWon: Bool {
        foundations.values.allSatisfy { $0.count == 13 }
    }

    var totalFoundationCards: Int {
        foundations.values.reduce(0) { $0 + $1.count }
    }
}

// MARK: - Hashable
extension GameState: Hashable {
    func hash(into hasher: inout Hasher) {
        hasher.combine(tableau)
        hasher.combine(stock)
        hasher.combine(waste)
        // Order foundations by suit rawValue for determinism
        for suit in Suit.allCases.sorted(by: { $0.rawValue < $1.rawValue }) {
            hasher.combine(foundations[suit] ?? [])
        }
    }

    static func == (lhs: GameState, rhs: GameState) -> Bool {
        lhs.tableau == rhs.tableau &&
        lhs.stock == rhs.stock &&
        lhs.waste == rhs.waste &&
        lhs.foundations == rhs.foundations
    }
}

// MARK: - Codable
// [Suit: [Card]] requires custom coding since dictionary keys must be String/Int for JSON
extension GameState: Codable {
    enum CodingKeys: String, CodingKey {
        case tableau, stock, waste, foundations
    }

    // Encode foundations as { "0": [...], "1": [...], "2": [...], "3": [...] }
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(tableau, forKey: .tableau)
        try container.encode(stock, forKey: .stock)
        try container.encode(waste, forKey: .waste)

        var foundationsDict: [String: [Card]] = [:]
        for (suit, pile) in foundations {
            foundationsDict["\(suit.rawValue)"] = pile
        }
        try container.encode(foundationsDict, forKey: .foundations)
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tableau = try container.decode([[Card]].self, forKey: .tableau)
        stock = try container.decode([Card].self, forKey: .stock)
        waste = try container.decode([Card].self, forKey: .waste)

        let foundationsDict = try container.decode([String: [Card]].self, forKey: .foundations)
        var result: [Suit: [Card]] = [:]
        for (key, pile) in foundationsDict {
            if let rawValue = Int(key), let suit = Suit(rawValue: rawValue) {
                result[suit] = pile
            }
        }
        // Ensure all suits present
        for suit in Suit.allCases {
            if result[suit] == nil { result[suit] = [] }
        }
        foundations = result
    }
}
