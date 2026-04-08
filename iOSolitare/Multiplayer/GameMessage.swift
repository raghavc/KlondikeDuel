import Foundation

enum GameMessage: Codable, Sendable {
    case hello(deviceName: String)
    case niToken(data: Data)                          // NearbyInteraction discovery token
    case bumpAck(timestamp: TimeInterval)             // bump handshake
    case gameStart(seed: UInt64)                      // host → peer; peer reproduces deal locally
    case moveApplied(move: Move, timestamp: TimeInterval)
    case opponentProgress(foundationCount: Int)       // 0–52, sent unreliably after each move
    case gameWon(winnerName: String, moveCount: Int, elapsedSeconds: Double)
    case rematch                                      // either player can request
}
