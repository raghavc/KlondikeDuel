import SwiftUI

// MARK: - Card Size Environment

struct CardSizeKey: EnvironmentKey {
    static let defaultValue: CGSize = CGSize(width: 62, height: 88)
}

extension EnvironmentValues {
    var cardSize: CGSize {
        get { self[CardSizeKey.self] }
        set { self[CardSizeKey.self] = newValue }
    }
}
