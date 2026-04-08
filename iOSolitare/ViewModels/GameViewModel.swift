import Foundation
import SwiftUI
import Observation

@MainActor
@Observable
final class GameViewModel {

    // MARK: - Dependencies
    let multipeerSession: MultipeerSession
    let bumpPairingManager: BumpPairingManager
    private let solver = SolverEngine()

    // MARK: - Game State
    var gameState: GameState?
    var myMoveCount: Int = 0
    var gameStartTime: Date?
    var isGameOver: Bool = false
    var winnerName: String?
    var didLocalPlayerWin: Bool = false
    var opponentFoundationCount: Int = 0
    var hintMove: Move?
    var pendingRescue: Bool = false     // true when no legal moves
    var hasUsedRescue: Bool = false
    var connectionLostBanner: Bool = false
    var reconnectCountdown: Int = 0

    // MARK: - Game Role
    private var isHost: Bool = false

    // MARK: - Init

    init(multipeerSession: MultipeerSession, bumpPairingManager: BumpPairingManager) {
        self.multipeerSession = multipeerSession
        self.bumpPairingManager = bumpPairingManager
    }

    // MARK: - Game Setup

    /// Called on the host device: find a solvable seed, deal, send seed to peer.
    func hostGame() async {
        isHost = true
        let seed = await DealGenerator.findSolvableSeed(solver: solver)
        let state = DealGenerator.makeDeal(seed: seed)
        gameState = state
        gameStartTime = Date()
        try? multipeerSession.send(.gameStart(seed: seed))
        checkForStuck()
        startListening()
    }

    /// Called on the peer device when .gameStart is received.
    func joinGame(seed: UInt64) {
        isHost = false
        gameState = DealGenerator.makeDeal(seed: seed)
        gameStartTime = Date()
        checkForStuck()
        startListening()
    }

    /// Host can trigger when both devices are connected and user presses "Start".
    func startAsHost() {
        Task { await hostGame() }
    }

    // MARK: - Move Handling

    /// Called by UI on every player move attempt (drag/tap).
    func attemptMove(_ move: Move) {
        guard let state = gameState, !isGameOver else { return }

        // 1. Synchronous Klondike legality check
        guard let candidateState = try? KlondikeRules.apply(move, to: state) else {
            HapticsManager.notification(.error)
            return
        }

        // 2. Optimistically commit to UI
        withAnimation(.spring(duration: 0.25)) {
            gameState = candidateState
        }
        myMoveCount += 1
        hintMove = nil

        // 3. Check liveness asynchronously (solver)
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            let live = await self.solver.isLive(candidateState)

            await MainActor.run { [weak self] in
                guard let self else { return }
                if live {
                    // Broadcast move + progress
                    try? self.multipeerSession.send(
                        .moveApplied(move: move, timestamp: Date().timeIntervalSince1970)
                    )
                    try? self.multipeerSession.send(
                        .opponentProgress(foundationCount: candidateState.totalFoundationCards),
                        reliability: .unreliable
                    )
                    if candidateState.isWon {
                        self.handleLocalWin()
                    } else {
                        self.checkForStuck()
                    }
                } else {
                    // Silently revert — this path leads to dead state
                    withAnimation(.easeInOut(duration: 0.2)) {
                        self.gameState = state
                        self.myMoveCount -= 1
                    }
                }
            }
        }
    }

    // MARK: - Hint

    func requestHint() {
        guard let state = gameState else { return }
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            let hint = await self.solver.bestHint(for: state)
            await MainActor.run { [weak self] in
                self?.hintMove = hint
            }
        }
        // Auto-clear hint after 1.5 seconds
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            hintMove = nil
        }
    }

    // MARK: - Rescue (one-time reshuffle of face-down tableau cards)

    func applyRescue() {
        guard !hasUsedRescue, var state = gameState else { return }
        hasUsedRescue = true
        pendingRescue = false

        var faceDownCards: [Card] = []
        for col in 0..<7 {
            for i in state.tableau[col].indices where !state.tableau[col][i].isFaceUp {
                faceDownCards.append(state.tableau[col][i])
            }
        }
        var rng = SystemRandomNumberGenerator()
        faceDownCards.shuffle(using: &rng)
        var idx = 0
        for col in 0..<7 {
            for i in state.tableau[col].indices where !state.tableau[col][i].isFaceUp {
                state.tableau[col][i] = faceDownCards[idx]
                idx += 1
            }
        }
        withAnimation(.spring(duration: 0.3)) {
            gameState = state
        }
        HapticsManager.impact(.medium)
    }

    // MARK: - Stuck Detection

    private func checkForStuck() {
        guard let state = gameState, !isGameOver else { return }
        let moves = KlondikeRules.legalMoves(in: state)
        if moves.isEmpty && !hasUsedRescue {
            pendingRescue = true
        }
    }

    // MARK: - Win

    private func handleLocalWin() {
        isGameOver = true
        didLocalPlayerWin = true
        winnerName = multipeerSession.myPeerID.displayName
        let elapsed = Date().timeIntervalSince(gameStartTime ?? Date())
        try? multipeerSession.send(.gameWon(
            winnerName: winnerName!,
            moveCount: myMoveCount,
            elapsedSeconds: elapsed
        ))
        HapticsManager.notification(.success)
    }

    // MARK: - Message Listener

    private func startListening() {
        Task { [weak self] in
            guard let self else { return }
            for await message in self.multipeerSession.incomingMessages {
                await self.handle(message)
            }
        }
    }

    @MainActor
    private func handle(_ message: GameMessage) async {
        switch message {

        case .hello:
            // Exchange NI discovery token for UWB bump pairing
            if let token = bumpPairingManager.niSession?.discoveryToken,
               let data = try? NSKeyedArchiver.archivedData(
                    withRootObject: token, requiringSecureCoding: true
               ) {
                try? multipeerSession.send(.niToken(data: data))
            }

        case .niToken(let data):
            bumpPairingManager.configureNISession(with: data)

        case .bumpAck(let ts):
            bumpPairingManager.handleRemoteBumpAck(timestamp: ts)

        case .gameStart(let seed):
            joinGame(seed: seed)

        case .opponentProgress(let count):
            opponentFoundationCount = count

        case .moveApplied:
            break  // We track opponent only via opponentProgress

        case .gameWon(let name, _, _):
            if !isGameOver {
                isGameOver = true
                didLocalPlayerWin = false
                winnerName = name
                HapticsManager.notification(.warning)
            }

        case .rematch:
            resetGame()
            if isHost {
                await hostGame()
            }
            // Peer waits for .gameStart from host
        }
    }

    // MARK: - Rematch / Reset

    func requestRematch() {
        try? multipeerSession.send(.rematch)
        resetGame()
        if isHost {
            Task { await hostGame() }
        }
    }

    func resetGame() {
        gameState = nil
        myMoveCount = 0
        gameStartTime = nil
        isGameOver = false
        winnerName = nil
        didLocalPlayerWin = false
        opponentFoundationCount = 0
        hintMove = nil
        pendingRescue = false
        hasUsedRescue = false
        connectionLostBanner = false
        reconnectCountdown = 0
    }

    // MARK: - Elapsed Time (for display)

    var elapsedSeconds: Double {
        guard let start = gameStartTime else { return 0 }
        return Date().timeIntervalSince(start)
    }
}
