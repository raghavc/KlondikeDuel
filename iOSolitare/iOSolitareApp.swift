import SwiftUI

@main
struct KlondikeDuelApp: App {
    @State private var multipeerSession: MultipeerSession
    @State private var bumpPairingManager: BumpPairingManager
    @State private var gameViewModel: GameViewModel

    init() {
        let session = MultipeerSession()
        let pairing = BumpPairingManager(multipeerSession: session)
        let vm = GameViewModel(multipeerSession: session, bumpPairingManager: pairing)
        _multipeerSession = State(initialValue: session)
        _bumpPairingManager = State(initialValue: pairing)
        _gameViewModel = State(initialValue: vm)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(multipeerSession)
                .environment(bumpPairingManager)
                .environment(gameViewModel)
        }
    }
}
