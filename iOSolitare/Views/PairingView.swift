import SwiftUI

struct PairingView: View {
    @Environment(GameViewModel.self) private var viewModel
    @Environment(MultipeerSession.self) private var multipeerSession
    @Environment(BumpPairingManager.self) private var pairingManager

    @State private var pulseScale: CGFloat = 1.0
    @State private var manualCode: String = ""
    @State private var showManualEntry: Bool = false
    @State private var autoDismissing: Bool = false

    var body: some View {
        ZStack {
            // Background
            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.10, blue: 0.20),
                    Color(red: 0.12, green: 0.18, blue: 0.32)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                // ── App title ──
                VStack(spacing: 6) {
                    Text("KlondikeDuel")
                        .font(.system(size: 36, weight: .black, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(colors: [.yellow, .orange], startPoint: .leading, endPoint: .trailing)
                        )
                    Text("Two-player solitaire race")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }

                // ── Pairing indicator ──
                pairingIndicator

                // ── Status text ──
                statusText

                // Connection status info
                if multipeerSession.isConnected {
                    connectedBadge
                }

                Spacer()

                // ── Host / Join controls ──
                if multipeerSession.isConnected {
                    VStack(spacing: 12) {
                        Button {
                            viewModel.startAsHost()
                        } label: {
                            Text("Start Game (Host)")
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
                        .padding(.horizontal, 32)

                        Text("Or wait for the other player to start")
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                }

                // ── Room code & manual entry ──
                VStack(spacing: 14) {
                    roomCodeDisplay
                    manualJoinSection
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 20)
                
#if DEBUG
                // ── Debug options ──
                Button {
                    viewModel.startSoloDebugGame()
                } label: {
                    Text("Debug: Start Solo")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 20)
                        .background(Color.red.opacity(0.8))
                        .clipShape(Capsule())
                }
                .padding(.bottom, 10)
#endif
            }
        }
        .onAppear {
            pairingManager.startPairing()
            startPulse()
        }
        .onDisappear {
            pairingManager.stopPairing()
        }
        .onChange(of: pairingManager.state) { _, newState in
            if newState == .paired && !autoDismissing {
                autoDismissing = true
                // Auto-dismiss: GameViewModel handles host/join via message stream
            }
        }
    }

    // MARK: - Pairing Indicator

    @ViewBuilder
    private var pairingIndicator: some View {
        ZStack {
            switch pairingManager.state {
            case .idle, .scanning:
                // Pulsing ring
                Circle()
                    .stroke(Color.white.opacity(0.12), lineWidth: 28)
                    .frame(width: 140, height: 140)

                Circle()
                    .stroke(
                        LinearGradient(colors: [.blue, .cyan], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 4
                    )
                    .frame(width: 140, height: 140)
                    .scaleEffect(pulseScale)
                    .opacity(2.2 - Double(pulseScale))

                Image(systemName: "iphone.radiowaves.left.and.right")
                    .font(.system(size: 42))
                    .foregroundStyle(.white.opacity(0.8))

            case .closeEnough:
                // Green ring
                Circle()
                    .stroke(Color.green.opacity(0.3), lineWidth: 28)
                    .frame(width: 140, height: 140)
                Circle()
                    .stroke(Color.green, lineWidth: 4)
                    .frame(width: 140, height: 140)
                Image(systemName: "iphone.and.arrow.left.and.iphone.and.arrow.right")
                    .font(.system(size: 36))
                    .foregroundStyle(.green)

            case .paired:
                Circle()
                    .fill(Color.green.opacity(0.2))
                    .frame(width: 140, height: 140)
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.green)
                    .transition(.scale.combined(with: .opacity))

            case .failed:
                Circle()
                    .fill(Color.red.opacity(0.15))
                    .frame(width: 140, height: 140)
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.red)
            }
        }
        .animation(.spring(duration: 0.4), value: pairingManager.state)
    }

    // MARK: - Status Text

    @ViewBuilder
    private var statusText: some View {
        switch pairingManager.state {
        case .idle:
            Text("Searching for nearby players…")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white.opacity(0.65))
        case .scanning:
            Text("Hold phones close, then bump")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
        case .closeEnough:
            Text("Now bump!")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.green)
        case .paired:
            Text("Paired! ✓")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.green)
        case .failed:
            Text("Pairing failed. Try again or use room code.")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.red.opacity(0.85))
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Connected Badge

    private var connectedBadge: some View {
        HStack(spacing: 6) {
            Circle().fill(Color.green).frame(width: 8, height: 8)
            Text("Connected to \(multipeerSession.connectedPeer?.displayName ?? "peer")")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Capsule().fill(Color.green.opacity(0.12)))
    }

    // MARK: - Room Code

    private var roomCodeDisplay: some View {
        VStack(spacing: 6) {
            Text("Your Room Code")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.45))
                .textCase(.uppercase)
                .tracking(1.5)

            Text(pairingManager.roomCode)
                .font(.system(size: 34, weight: .black, design: .monospaced))
                .foregroundStyle(.white)
                .tracking(8)
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
        )
    }

    // MARK: - Manual Join

    @ViewBuilder
    private var manualJoinSection: some View {
        if showManualEntry {
            VStack(spacing: 10) {
                TextField("Enter room code", text: $manualCode)
                    .textCase(.uppercase)
                    .autocorrectionDisabled()
                    .font(.system(size: 22, weight: .bold, design: .monospaced))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                    .tint(.yellow)
                    .onChange(of: manualCode) { _, v in
                        manualCode = String(v.uppercased().prefix(4))
                    }

                Button("Join with Code") {
                    // Try to match — MPC handles actual connection;
                    // this just signals intent via discovery info in real impl
                    HapticsManager.impact(.light)
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.yellow)
                .disabled(manualCode.count < 4)
            }
            .padding(.vertical, 10)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
            Button("Join with code instead") {
                withAnimation(.spring(duration: 0.3)) {
                    showManualEntry = true
                }
            }
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(.white.opacity(0.45))
        }
    }

    // MARK: - Pulse Animation

    private func startPulse() {
        withAnimation(
            .easeInOut(duration: 1.2)
            .repeatForever(autoreverses: true)
        ) {
            pulseScale = 1.18
        }
    }
}
