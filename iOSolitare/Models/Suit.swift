import SwiftUI

enum Suit: Int, CaseIterable, Codable, Hashable, Sendable {
    case clubs = 0, diamonds, hearts, spades

    var isRed: Bool { self == .diamonds || self == .hearts }

    /// SF Symbol names — same approach AndrewHocking uses
    var filledSymbol: String {
        switch self {
        case .clubs:    return "suit.club.fill"
        case .diamonds: return "suit.diamond.fill"
        case .hearts:   return "suit.heart.fill"
        case .spades:   return "suit.spade.fill"
        }
    }

    var displayName: String {
        switch self {
        case .clubs:    return "♣"
        case .diamonds: return "♦"
        case .hearts:   return "♥"
        case .spades:   return "♠"
        }
    }
}
