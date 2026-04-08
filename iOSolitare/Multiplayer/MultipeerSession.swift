import MultipeerConnectivity
import Observation

@Observable
final class MultipeerSession: NSObject, @unchecked Sendable {

    static let serviceType = "klondike-duel"  // ≤15 chars, lowercase + hyphens only

    // MARK: - Observable State
    var connectedPeer: MCPeerID? = nil
    var isConnected: Bool { connectedPeer != nil }

    // MARK: - Incoming Messages (AsyncStream)
    let incomingMessages: AsyncStream<GameMessage>
    private let messageContinuation: AsyncStream<GameMessage>.Continuation

    // MARK: - MPC Objects
    let myPeerID: MCPeerID
    private var session: MCSession
    private var advertiser: MCNearbyServiceAdvertiser
    private var browser: MCNearbyServiceBrowser

    // MARK: - Init

    override init() {
        myPeerID = MCPeerID(displayName: UIDevice.current.name)
        let sess = MCSession(peer: MCPeerID(displayName: UIDevice.current.name),
                            securityIdentity: nil,
                            encryptionPreference: .required)
        session = sess
        advertiser = MCNearbyServiceAdvertiser(peer: MCPeerID(displayName: UIDevice.current.name),
                                               discoveryInfo: nil,
                                               serviceType: MultipeerSession.serviceType)
        browser = MCNearbyServiceBrowser(peer: MCPeerID(displayName: UIDevice.current.name),
                                         serviceType: MultipeerSession.serviceType)
        (incomingMessages, messageContinuation) = AsyncStream.makeStream()
        super.init()
        session.delegate = self
        advertiser.delegate = self
        browser.delegate = self
    }

    // MARK: - Discovery

    func startDiscovery() {
        advertiser.startAdvertisingPeer()
        browser.startBrowsingForPeers()
    }

    func stopDiscovery() {
        advertiser.stopAdvertisingPeer()
        browser.stopBrowsingForPeers()
    }

    // MARK: - Sending

    func send(_ message: GameMessage, reliability: MCSessionSendDataMode = .reliable) throws {
        guard let peer = connectedPeer else { return }
        let data = try JSONEncoder().encode(message)
        try session.send(data, toPeers: [peer], with: reliability)
    }

    // MARK: - Disconnect

    func disconnect() {
        session.disconnect()
        messageContinuation.finish()
    }
}

// MARK: - MCNearbyServiceAdvertiserDelegate

extension MultipeerSession: MCNearbyServiceAdvertiserDelegate {
    func advertiser(
        _ advertiser: MCNearbyServiceAdvertiser,
        didReceiveInvitationFromPeer peerID: MCPeerID,
        withContext context: Data?,
        invitationHandler: @escaping (Bool, MCSession?) -> Void
    ) {
        // Auto-accept — security is handled by UWB proximity requirement
        invitationHandler(true, session)
    }

    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error) {
        // Swallow silently; user will see no connection
    }
}

// MARK: - MCNearbyServiceBrowserDelegate

extension MultipeerSession: MCNearbyServiceBrowserDelegate {
    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID,
                 withDiscoveryInfo info: [String: String]?) {
        browser.invitePeer(peerID, to: session, withContext: nil, timeout: 10)
    }

    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {}
    func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {}
}

// MARK: - MCSessionDelegate

extension MultipeerSession: MCSessionDelegate {
    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        // Extract the name before crossing actor boundaries (MCPeerID is not Sendable)
        let peerName = peerID.displayName
        let newState = state
        Task { @MainActor [weak self] in
            guard let self else { return }
            switch newState {
            case .connected:
                connectedPeer = MCPeerID(displayName: peerName)
                // Announce ourselves
                try? send(.hello(deviceName: myPeerID.displayName))
            case .notConnected:
                if connectedPeer?.displayName == peerName { connectedPeer = nil }
            default:
                break
            }
        }
    }

    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        guard let message = try? JSONDecoder().decode(GameMessage.self, from: data) else { return }
        messageContinuation.yield(message)
    }

    // Required no-op stubs
    func session(_ session: MCSession, didReceive stream: InputStream,
                 withName streamName: String, fromPeer peerID: MCPeerID) {}
    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String,
                 fromPeer peerID: MCPeerID, with progress: Progress) {}
    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String,
                 fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}
