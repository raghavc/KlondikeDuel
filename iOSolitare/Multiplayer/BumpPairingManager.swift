import NearbyInteraction
import CoreMotion
import Observation

@Observable
final class BumpPairingManager: NSObject, @unchecked Sendable {

    enum PairingState: Sendable {
        case idle, scanning, closeEnough, paired, failed
    }

    // MARK: - Observable State
    var state: PairingState = .idle
    var isUWBAvailable: Bool = NISession.deviceCapabilities.supportsDirectionMeasurement

    // MARK: - Dependencies
    private let multipeerSession: MultipeerSession
    private let motionManager = CMMotionManager()
    private(set) var niSession: NISession?

    // MARK: - Internal State
    private var currentDistance: Float = .infinity
    private var localBumpTime: Date?

    // MARK: - Room Code (4 uppercase chars, derived from device name hash)
    var roomCode: String {
        let h = abs(multipeerSession.myPeerID.displayName.hashValue)
        let chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        let code = (0..<4).map { i -> Character in
            chars[chars.index(chars.startIndex, offsetBy: (h >> (i * 5)) % chars.count)]
        }
        return String(code)
    }

    // MARK: - Init

    init(multipeerSession: MultipeerSession) {
        self.multipeerSession = multipeerSession
    }

    // MARK: - Pairing Lifecycle

    func startPairing() {
        state = .scanning
        multipeerSession.startDiscovery()

        if isUWBAvailable {
            niSession = NISession()
            niSession?.delegate = self
            // Token exchange happens via GameViewModel when .hello is received
        }

        startAccelerometer()
    }

    func stopPairing() {
        motionManager.stopAccelerometerUpdates()
        niSession?.invalidate()
        niSession = nil
        multipeerSession.stopDiscovery()
    }

    /// Called by GameViewModel after receiving a .niToken message
    func configureNISession(with tokenData: Data) {
        guard let token = try? NSKeyedUnarchiver.unarchivedObject(
            ofClass: NIDiscoveryToken.self, from: tokenData
        ) else { return }
        let config = NINearbyPeerConfiguration(peerToken: token)
        niSession?.run(config)
    }

    // MARK: - Accelerometer

    private func startAccelerometer() {
        guard motionManager.isAccelerometerAvailable else { return }
        motionManager.accelerometerUpdateInterval = 0.02  // 50 Hz
        motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data else { return }
            let x = data.acceleration.x
            let y = data.acceleration.y
            let z = data.acceleration.z
            let mag = sqrt(x*x + y*y + z*z)
            // Threshold: 2.8g with phones within 15cm
            if mag > 2.8 && self.currentDistance < 0.15 {
                self.localBumpDetected()
            }
        }
    }

    // MARK: - Bump Detection

    private func localBumpDetected() {
        localBumpTime = Date()
        let timestamp = Date().timeIntervalSince1970
        try? multipeerSession.send(.bumpAck(timestamp: timestamp))
    }

    func handleRemoteBumpAck(timestamp: TimeInterval) {
        guard let localTime = localBumpTime else { return }
        let delta = abs(Date().timeIntervalSince1970 - timestamp)
        let _ = localTime  // suppress unused warning; used for guard above
        if delta < 0.40 && currentDistance < 0.15 {
            state = .paired
            HapticsManager.impact(.heavy)
            stopPairing()
        }
    }
}

// MARK: - NISessionDelegate

extension BumpPairingManager: NISessionDelegate {
    func session(_ session: NISession, didUpdate nearbyObjects: [NINearbyObject]) {
        currentDistance = nearbyObjects.first?.distance ?? .infinity
        if currentDistance < 0.20 {
            DispatchQueue.main.async { [weak self] in
                self?.state = .closeEnough
            }
        }
    }

    func session(_ session: NISession, didInvalidateWith error: Error) {
        // UWB unavailable — fall back to room-code pairing
        DispatchQueue.main.async { [weak self] in
            self?.isUWBAvailable = false
        }
    }

    func sessionWasSuspended(_ session: NISession) {}
    func sessionSuspensionEnded(_ session: NISession) {}
}
