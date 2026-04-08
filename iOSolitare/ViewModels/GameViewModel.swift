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
    var isSoloDebug: Bool = false        // set true in debug solo mode — skips all MPC calls
    var shakingCard: Card? = nil         // card currently shaking (no valid move)
    var badMoveToast: String? = nil      // dead-move warning toast message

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

#if DEBUG
    /// Simulator / debug only — starts a solo game with no MPC, no CoreMotion, no NI, no solver.
    /// Deliberately skips DealGenerator.findSolvableSeed (which calls the recursive DFS solver
    /// — that recursion stack-overflows on the cooperative thread pool's 512KB stack).
    func startSoloDebugGame() {
        isHost = true
        isSoloDebug = true
        // Deal from a random seed with no solvability check — fine for UI testing
        let seed = UInt64.random(in: 0...UInt64.max)
        gameState = DealGenerator.makeDeal(seed: seed)
        gameStartTime = Date()
        checkForStuck()
    }
#endif

    // MARK: - Tap-to-Auto-Move

    /// Tap a face-up tableau card: try foundation, then best tableau dest, else shake.
    func tapMove(card: Card, fromTableauCol: Int, cardIndex: Int) {
        guard let state = gameState, !isGameOver else { return }
        guard card.isFaceUp else { return }

        // Single-card moves only try foundation; stacks only try tableau
        let isStack = cardIndex < state.tableau[fromTableauCol].count - 1

        if !isStack {
            // Try foundation first (only for top card)
            if KlondikeRules.canFoundation(card, foundations: state.foundations) {
                attemptMove(.tableauToFoundation(fromCol: fromTableauCol))
                return
            }
        }

        // Try each tableau column (best: one that flips a card or fills a gap)
        let destinations = (0..<7).filter { $0 != fromTableauCol }
        if let bestCol = bestTableauDestination(for: card, in: state, excluding: fromTableauCol,
                                                 destinations: destinations) {
            attemptMove(.tableauToTableau(fromCol: fromTableauCol, cardIndex: cardIndex, toCol: bestCol))
            return
        }

        // No move available — shake
        triggerShake(card: card)
    }

    /// Tap waste top card: try foundation, then any tableau, else shake.
    func tapMoveWasteCard() {
        guard let state = gameState, let top = state.waste.last, !isGameOver else { return }

        // Foundation first
        if KlondikeRules.canFoundation(top, foundations: state.foundations) {
            attemptMove(.wasteToFoundation)
            return
        }

        // Best tableau destination
        if let bestCol = bestTableauDestination(
            for: top, in: state, excluding: -1, destinations: Array(0..<7)) {
            attemptMove(.wasteToTableau(column: bestCol))
            return
        }

        triggerShake(card: top)
    }

    private func bestTableauDestination(
        for card: Card,
        in state: GameState,
        excluding: Int,
        destinations: [Int]
    ) -> Int? {
        // Score each valid destination: prefer columns that flip a card, then non-empty, then Kings to empty
        var best: (col: Int, score: Int)? = nil
        for col in destinations where col != excluding {
            guard KlondikeRules.canPlaceOnTableau(card, column: state.tableau[col]) else { continue }
            var score = 0
            // Placing here flips a previously face-down card
            if !state.tableau[col].isEmpty { score += 10 }
            // Destination already has some face-up cards (progress indicator)
            if state.tableau[col].last?.isFaceUp == true { score += 5 }
            if best == nil || score > best!.score { best = (col, score) }
        }
        return best?.col
    }

    private func triggerShake(card: Card) {
        HapticsManager.notification(.error)
        shakingCard = card
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            shakingCard = nil
        }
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

        // 2. Optimistically commit to UI with a crisp spring
        withAnimation(.interpolatingSpring(stiffness: 280, damping: 26)) {
            gameState = candidateState
        }
        myMoveCount += 1
        hintMove = nil

        // 3. Check liveness asynchronously (solver) — skipped in solo debug mode
        //    (the DFS recurses 300k nodes and stack-overflows the actor thread on simulator)
        if isSoloDebug {
            if candidateState.isWon {
                handleLocalWin()
            } else {
                checkForStuck()
            }
            return
        }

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
                    // Silently revert AND show dead-move toast
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.9)) {
                        self.gameState = state
                        self.myMoveCount -= 1
                    }
                    // Show card-specific shake (first card of the move)
                    let cardToShake = self.cardForMove(move, in: state)
                    self.triggerShake(card: cardToShake ?? state.waste.last ?? state.tableau.flatMap { $0 }.last!)
                    self.showBadMoveToast("That move leads to a dead end")
                }
            }
        }
    }

    private func cardForMove(_ move: Move, in state: GameState) -> Card? {
        switch move {
        case .tableauToFoundation(let col): return state.tableau[col].last
        case .tableauToTableau(let col, let idx, _): return state.tableau[col][safe: idx]
        case .wasteToFoundation, .wasteToTableau: return state.waste.last
        default: return nil
        }
    }

    private func showBadMoveToast(_ message: String) {
        withAnimation(.spring(duration: 0.25)) {
            badMoveToast = message
        }
        Task {
            try? await Task.sleep(for: .seconds(2))
            withAnimation(.easeOut(duration: 0.3)) {
                badMoveToast = nil
            }
        }
    }

    // MARK: - Hint

    func requestHint() {
        guard let state = gameState else { return }
        // Run on the solver actor (not detached — we need actor isolation for bestHint)
        Task { [weak self] in
            guard let self else { return }
            let hint = await self.solver.bestHint(for: state)
            withAnimation(.spring(duration: 0.3)) {
                self.hintMove = hint
            }
            HapticsManager.impact(.light)
            // Auto-clear after 2.5 seconds
            try? await Task.sleep(for: .seconds(2.5))
            withAnimation(.easeOut(duration: 0.3)) {
                self.hintMove = nil
            }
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
        withAnimation(.interpolatingSpring(stiffness: 280, damping: 26)) {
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
        if !isSoloDebug {
            let elapsed = Date().timeIntervalSince(gameStartTime ?? Date())
            try? multipeerSession.send(.gameWon(
                winnerName: winnerName!,
                moveCount: myMoveCount,
                elapsedSeconds: elapsed
            ))
        }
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
        isSoloDebug = false
        shakingCard = nil
        badMoveToast = nil
    }

    // MARK: - Elapsed Time (for display)

    var elapsedSeconds: Double {
        guard let start = gameStartTime else { return 0 }
        return Date().timeIntervalSince(start)
    }
}
