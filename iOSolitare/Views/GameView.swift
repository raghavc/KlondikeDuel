import SwiftUI

struct GameView: View {
    @Environment(GameViewModel.self) private var viewModel
    @Namespace private var cardNS  // shared namespace for cross-view card animation

    var body: some View {
        ZStack(alignment: .top) {
            Color(red: 0.18, green: 0.42, blue: 0.22).ignoresSafeArea()

            VStack(spacing: 0) {
                opponentProgressBar.frame(height: 5)

                GeometryReader { geo in
                    let spacing: CGFloat = 3
                    let cols: CGFloat = 7
                    // Compute card width so columns fill the screen without scaleEffect
                    let cardW = (geo.size.width - spacing * (cols + 1)) / cols
                    let cardH = cardW * (88.0 / 62.0)

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 8) {
                            topRow(cardW: cardW, cardH: cardH)
                                .padding(.horizontal, spacing)
                                .padding(.top, 10)

                            tableauRow(geo: geo, spacing: spacing, cardW: cardW, cardH: cardH)
                                .padding(.horizontal, spacing)
                        }
                        .padding(.bottom, 80)
                    }
                }

                bottomToolbar
            }
        }
        .overlay(alignment: .top) {
            if viewModel.connectionLostBanner { connectionBanner }
        }
        .overlay(alignment: .center) {
            if let toast = viewModel.badMoveToast {
                badMoveToastView(message: toast)
                    .animation(.spring(duration: 0.25), value: viewModel.badMoveToast)
            }
        }
    }

    // MARK: - Opponent Progress Bar

    private var opponentProgressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Color.white.opacity(0.08)
                Color.yellow.opacity(0.75)
                    .frame(width: geo.size.width * CGFloat(viewModel.opponentFoundationCount) / 52.0)
                    .animation(.linear(duration: 0.3), value: viewModel.opponentFoundationCount)
                HStack {
                    Text("Opponent: \(viewModel.opponentFoundationCount)/52")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.black.opacity(0.8))
                        .padding(.leading, 6)
                    Spacer()
                }
            }
        }
    }

    // MARK: - Top Row

    private func topRow(cardW: CGFloat, cardH: CGFloat) -> some View {
        HStack(spacing: 8) {
            StockWasteView(namespace: cardNS)
                .environment(\.cardSize, CGSize(width: cardW, height: cardH))
            Spacer()
            HStack(spacing: 6) {
                ForEach(Suit.allCases, id: \.rawValue) { suit in
                    FoundationPileView(suit: suit, namespace: cardNS)
                        .environment(\.cardSize, CGSize(width: cardW, height: cardH))
                }
            }
        }
    }

    // MARK: - Tableau

    private func tableauRow(geo: GeometryProxy, spacing: CGFloat, cardW: CGFloat, cardH: CGFloat) -> some View {
        HStack(alignment: .top, spacing: spacing) {
            ForEach(0..<7, id: \.self) { col in
                if let state = viewModel.gameState {
                    TableauColumnView(
                        column: state.tableau[col],
                        columnIndex: col,
                        hintMove: viewModel.hintMove,
                        namespace: cardNS
                    )
                    .environment(\.cardSize, CGSize(width: cardW, height: cardH))
                    .frame(width: cardW, alignment: .top)
                }
            }
        }
        .frame(width: geo.size.width - spacing * 2)
    }

    // MARK: - Bottom Toolbar

    private var bottomToolbar: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Moves: \(viewModel.myMoveCount)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                Text(timeString)
                    .font(.system(size: 11, weight: .regular, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.6))
            }
            Spacer()
            if viewModel.pendingRescue && !viewModel.hasUsedRescue {
                Button { viewModel.applyRescue() } label: {
                    Label("Rescue", systemImage: "shuffle")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(Capsule().fill(Color.orange.opacity(0.18)))
                }
                .buttonStyle(.plain)
                .transition(.scale.combined(with: .opacity))
            }
            Button { viewModel.requestHint() } label: {
                Label("Hint", systemImage: "lightbulb.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.yellow)
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(Capsule().fill(Color.yellow.opacity(0.15)))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(Color.black.opacity(0.35).background(.ultraThinMaterial))
    }

    // MARK: - Banners / Toasts

    private var connectionBanner: some View {
        HStack {
            Image(systemName: "wifi.exclamationmark")
            Text("Connection lost — reconnecting…").font(.system(size: 13, weight: .medium))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background(Capsule().fill(Color.red.opacity(0.85)))
        .padding(.top, 8)
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    private func badMoveToastView(message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "xmark.octagon.fill").foregroundStyle(.red)
            Text(message)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.black.opacity(0.82))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.red.opacity(0.5), lineWidth: 1))
        )
        .shadow(color: .black.opacity(0.4), radius: 8)
        .transition(.scale(scale: 0.85).combined(with: .opacity))
    }

    private var timeString: String {
        let e = Int(viewModel.elapsedSeconds)
        return String(format: "%d:%02d", e / 60, e % 60)
    }
}
