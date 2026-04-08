import SwiftUI

struct Card: Identifiable, Hashable, Codable, Sendable {
    let id: UUID          // assigned once at deal time, never changes
    let suit: Suit
    let rank: Rank
    var isFaceUp: Bool

    var color: Color { suit.isRed ? .red : Color(red: 0.1, green: 0.1, blue: 0.1) }
}
