enum Move: Codable, Equatable, Hashable, Sendable {
    case drawFromStock
    case resetStock                               // waste → stock when stock empty
    case wasteToTableau(column: Int)
    case wasteToFoundation
    case tableauToTableau(fromCol: Int, cardIndex: Int, toCol: Int)
    // cardIndex = index of the bottommost card being moved in the source column
    case tableauToFoundation(fromCol: Int)
}
