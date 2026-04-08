enum Rank: Int, CaseIterable, Codable, Hashable, Sendable {
    case ace = 1, two, three, four, five, six, seven,
         eight, nine, ten, jack, queen, king

    var display: String {
        switch self {
        case .ace:   return "A"
        case .jack:  return "J"
        case .queen: return "Q"
        case .king:  return "K"
        default:     return "\(rawValue)"
        }
    }
}
