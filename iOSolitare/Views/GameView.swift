import SwiftUI

struct GameView: View {
    @Environment(GameViewModel.self) private var viewModel

    var body: some View {
        ZStack(alignment: .top) {
            // Casino green table
            Color(red: 0.18, green: 0.42, blue: 0.22)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // ── Opponent progress bar (top edge) ──
                opponentProgressBar
                    .frame(height: 5)

                // ── Game content ──
                GeometryReader { geo in
                    let spacing: CGFloat = 4
                    let cardW = (geo.size.width - spacing * 8) / 7
                    let scale = cardW / CardView.width

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 10) {

                            // ── Top row: Stock | Waste | gap | 4 Foundations ──
                            topRow
                                .padding(.horizontal, spacing)
                                .padding(.top, 10)

                            // ── Tableau ──
                            tableauRow(in: geo, spacing: spacing, scale: scale)
                                .padding(.horizontal, spacing)
                        }
                        .padding(.bottom, 80) // space for toolbar
                    }
                }

                // ── Bottom toolbar ──
                bottomToolbar
            }
        }
        .overlay(alignment: .top) {
            if viewModel.connectionLostBanner {
                connectionBanner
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

                // Label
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

    private var topRow: some View {
        HStack(spacing: 8) {
            StockWasteView()
            Spacer()
            // Foundations: clubs, diamonds, hearts, spades
            HStack(spacing: 6) {
                ForEach(Suit.allCases, id: \.rawValue) { suit in
                    FoundationPileView(suit: suit)
                }
            }
        }
    }

    // MARK: - Tableau

    private func tableauRow(in geo: GeometryProxy, spacing: CGFloat, scale: CGFloat) -> some View {
        let colWidth = (geo.size.width - spacing * 8) / 7
        return HStack(alignment: .top, spacing: spacing) {
            ForEach(0..<7, id: \.self) { col in
                if let state = viewModel.gameState {
                    TableauColumnView(
                        column: state.tableau[col],
                        columnIndex: col,
                        hintMove: viewModel.hintMove
                    )
                    .frame(width: colWidth)
                    .scaleEffect(scale, anchor: .top)
                    .frame(width: colWidth, alignment: .top)
                }
            }
        }
        .frame(width: geo.size.width - spacing * 2)
    }

    // MARK: - Bottom Toolbar

    private var bottomToolbar: some View {
        HStack(spacing: 16) {
            // Score / timer
            VStack(alignment: .leading, spacing: 2) {
                Text("Moves: \(viewModel.myMoveCount)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                Text(timeString)
                    .font(.system(size: 11, weight: .regular, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.6))
            }

            Spacer()

            // Rescue button
            if viewModel.pendingRescue && !viewModel.hasUsedRescue {
                Button {
                    viewModel.applyRescue()
                } label: {
                    Label("Rescue", systemImage: "shuffle")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            Capsule().fill(Color.orange.opacity(0.18))
                        )
                }
                .buttonStyle(.plain)
                .transition(.scale.combined(with: .opacity))
            }

            // Hint button
            Button {
                viewModel.requestHint()
            } label: {
                Label("Hint", systemImage: "lightbulb.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.yellow)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule().fill(Color.yellow.opacity(0.15))
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            Color.black.opacity(0.35)
                .background(.ultraThinMaterial)
        )
    }

    // MARK: - Connection Lost Banner

    private var connectionBanner: some View {
        HStack {
            Image(systemName: "wifi.exclamationmark")
            Text("Connection lost — reconnecting…")
                .font(.system(size: 13, weight: .medium))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Capsule().fill(Color.red.opacity(0.85)))
        .padding(.top, 8)
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    // MARK: - Timer

    private var timeString: String {
        let elapsed = Int(viewModel.elapsedSeconds)
        let mins = elapsed / 60
        let secs = elapsed % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
