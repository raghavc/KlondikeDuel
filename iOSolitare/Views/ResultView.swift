import SwiftUI

struct ResultView: View {
    @Environment(GameViewModel.self) private var viewModel

    @State private var showStats: Bool = false
    @State private var trophyScale: CGFloat = 0.1
    @State private var trophyOpacity: Double = 0

    private var didWin: Bool { viewModel.didLocalPlayerWin }
    private var winner: String { viewModel.winnerName ?? "Unknown" }

    var body: some View {
        ZStack {
            // Background
            LinearGradient(
                colors: didWin
                    ? [Color(red: 0.10, green: 0.20, blue: 0.10), Color(red: 0.18, green: 0.42, blue: 0.22)]
                    : [Color(red: 0.15, green: 0.08, blue: 0.08), Color(red: 0.35, green: 0.15, blue: 0.15)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer()

                // Trophy / defeat icon
                Image(systemName: didWin ? "trophy.fill" : "flag.fill")
                    .font(.system(size: 80))
                    .foregroundStyle(
                        LinearGradient(
                            colors: didWin ? [.yellow, .orange] : [.gray, .gray.opacity(0.6)],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                    .shadow(color: didWin ? .yellow.opacity(0.6) : .clear, radius: 20)
                    .scaleEffect(trophyScale)
                    .opacity(trophyOpacity)

                // Result headline
                VStack(spacing: 8) {
                    Text(didWin ? "You Won! 🎉" : "They Got It First")
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundStyle(.white)

                    Text(didWin
                         ? "You completed the deck before your opponent."
                         : "\(winner) won this round.")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                // Stats card
                if showStats {
                    statsCard
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                Spacer()

                // Buttons
                VStack(spacing: 12) {
                    Button {
                        viewModel.requestRematch()
                    } label: {
                        Text("Play Again")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                LinearGradient(colors: [.yellow, .orange],
                                               startPoint: .leading, endPoint: .trailing)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)

                    Button {
                        viewModel.resetGame()
                    } label: {
                        Text("Main Menu")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 40)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.65)) {
                trophyScale = 1.0
                trophyOpacity = 1.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                withAnimation(.spring(duration: 0.4)) {
                    showStats = true
                }
            }
        }
    }

    // MARK: - Stats Card

    private var statsCard: some View {
        VStack(spacing: 0) {
            statRow(
                icon: "move.3d",
                label: "Moves",
                value: "\(viewModel.myMoveCount)"
            )
            Divider().background(Color.white.opacity(0.12))
            statRow(
                icon: "clock.fill",
                label: "Time",
                value: timeString
            )
            Divider().background(Color.white.opacity(0.12))
            statRow(
                icon: "person.fill",
                label: "Player",
                value: viewModel.multipeerSession.myPeerID.displayName
            )
        }
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
        )
        .padding(.horizontal, 32)
    }

    private func statRow(icon: String, label: String, value: String) -> some View {
        HStack {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundStyle(.white.opacity(0.55))
                .frame(width: 28)

            Text(label)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))

            Spacer()

            Text(value)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private var timeString: String {
        let elapsed = Int(viewModel.elapsedSeconds)
        let mins = elapsed / 60
        let secs = elapsed % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
