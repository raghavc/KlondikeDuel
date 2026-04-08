import SwiftUI

struct ContentView: View {
    @Environment(GameViewModel.self) private var viewModel

    var body: some View {
        Group {
            if viewModel.isGameOver {
                ResultView()
                    .transition(.opacity)
            } else if viewModel.gameState != nil {
                GameView()
                    .transition(.opacity)
            } else {
                PairingView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: viewModel.gameState != nil)
        .animation(.easeInOut(duration: 0.35), value: viewModel.isGameOver)
    }
}

#Preview {
    let session = MultipeerSession()
    let pairing = BumpPairingManager(multipeerSession: session)
    let vm = GameViewModel(multipeerSession: session, bumpPairingManager: pairing)
    return ContentView()
        .environment(session)
        .environment(pairing)
        .environment(vm)
}
