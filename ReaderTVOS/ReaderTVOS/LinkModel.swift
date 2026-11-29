// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation
import Observation
import UIKit

/// The link as the screens see it: the BookManagers on the network, and the
/// link panel (Select Library > BookManager) with its pairing. Bonjour finds
/// BookManager's addresses, the watcher asks each one /info every 2 s (as
/// Epubunum's TReaderStreams on the iPad: no UDP taken in). While the panel
/// is open the reader's server answers BookManager and the announcer tells
/// it where the reader is; after a pairing the panel closes by itself, as
/// a TV's does (zip 432). The paired BookManagers' books: StreamLibrary. Main
/// thread only.
@Observable
final class LinkModel {
    /// The app's one link.
    static let shared = LinkModel()
    /// This reader's name on the link (BookManager's Reader tab shows it).
    static let deviceName = "Apple TV"
    /// The panel closes this long after a pairing, seconds (as zip 432).
    static let closeAfterPairing: TimeInterval = 1.5

    /// The BookManagers heard now, by name.
    private(set) var managers: [LinkPeer] = []
    /// The addresses Bonjour found ("192.168.1.63:47821").
    private(set) var found: [String] = []
    /// Looking has started.
    private(set) var started = false
    /// The link panel is open.
    private(set) var panelOpen = false
    /// What the panel says.
    private(set) var panelStatus = ""
    /// The pairing code shown ("" = none).
    private(set) var panelCode = ""
    /// Counts the pairings made this run: the screens read the paired state
    /// again when it changes.
    private(set) var pairings = 0

    /// Finds BookManager by Bonjour.
    private let finder = BonjourFinder()
    /// Asks the addresses found for /info.
    private let watcher = LinkWatcher()
    /// Tells BookManager where the reader is while the panel is open.
    private let announcer = LinkAnnouncer()
    /// The reader's server while the panel is open (nil otherwise).
    private var server: LinkServer?

    /// Made once, by `shared`.
    private init() {}

    /// Starts looking for BookManager (once).
    func start() {
        guard !started else { return }
        started = true
        debugLog("link: looking for BookManager - Bonjour, then /info every \(Int(Link.watchEvery)) s " +
            "(no UDP taken in, as on the iPad)")
        finder.onFound = { [weak self] addresses in
            self?.bonjourFound(addresses)
        }
        watcher.onChange = { [weak self] in
            self?.peersChanged()
        }
        finder.start()
    }

    /// The BookManager `peer` is paired with this reader.
    /// - Parameter peer: the BookManager.
    /// - Returns: the answer.
    func isPaired(_ peer: LinkPeer) -> Bool {
        // read so a view showing this is drawn again after a pairing
        _ = pairings
        return !LinkSettings.token(for: peer.name).isEmpty
    }

    /// Opens the link panel: the server starts, BookManager is told where
    /// the reader is, and asks to pair by itself when it has not paired.
    func openPanel() {
        guard !panelOpen else { return }
        panelOpen = true
        panelCode = ""
        panelStatus = "Starting..."
        UIApplication.shared.isIdleTimerDisabled = true
        let next = LinkServer(name: LinkModel.deviceName, id: LinkSettings.linkId)
        next.onPairCode = { [weak self] client, code in
            self?.pairCodeShown(client, code)
        }
        next.onPaired = { [weak self] client, token in
            self?.paired(client, token)
        }
        next.onPairEnded = { [weak self] client, why in
            self?.pairEnded(client, why)
        }
        next.onBye = { [weak self] name in
            self?.closePanel(why: name + " closed")
        }
        server = next
        next.start { [weak self] ok, text in
            self?.serverStarted(ok, text)
        }
    }

    /// Closes the link panel: the server and the announcement stop.
    /// - Parameter why: for the log ("Cancel", "paired", ...).
    func closePanel(why: String) {
        guard panelOpen else { return }
        announcer.stop()
        server?.stop()
        server = nil
        panelOpen = false
        panelCode = ""
        panelStatus = ""
        UIApplication.shared.isIdleTimerDisabled = false
        debugLog("link: stopped - " + why)
    }

    /// Refuse on the panel: BookManager is told when it sends the code; the
    /// panel stays and waits.
    func refuse() {
        server?.refusePair()
        panelCode = ""
        panelStatus = "Refused. Waiting for BookManager..."
        debugLog("link: pairing refused here")
    }

    /// The app left the screen: the panel closes (as on the other readers).
    func appLeft() {
        closePanel(why: "the app left the screen")
    }

    /// The server started, or could not.
    /// - Parameters:
    ///   - ok: listening.
    ///   - text: what happened.
    private func serverStarted(_ ok: Bool, _ text: String) {
        guard panelOpen, let server else { return }
        guard ok else {
            debugLog("link: not started - " + text)
            panelStatus = "The link could not start: " + text
            return
        }
        debugLog("link: started - " + Link.appReader + " as \"" + LinkModel.deviceName + "\", " + text)
        announcer.start(name: LinkModel.deviceName, id: LinkSettings.linkId, port: server.port)
        announcer.setHosts(managers.map(\.host))
        waitingStatus()
    }

    /// The panel's text while it waits for BookManager.
    private func waitingStatus() {
        guard panelOpen, panelCode.isEmpty, (server?.port ?? 0) > 0 else { return }
        if managers.isEmpty {
            panelStatus = "Looking for BookManager on this network... Start BookManager on your computer " +
                "(on the same network)."
        } else {
            panelStatus = "Waiting for " + managers.map(\.name).joined(separator: ", ") +
                ": open its Reader tab and choose this Apple TV there."
        }
    }

    /// BookManager asked to pair: the code is shown.
    /// - Parameters:
    ///   - client: who asked ("BookManager on MONSTER").
    ///   - code: the code.
    private func pairCodeShown(_ client: String, _ code: String) {
        panelCode = code
        panelStatus = client + " asks to pair. Type this code there:"
        debugLog("link: " + client + " asks to pair - the code is shown")
    }

    /// Paired: the token kept; the panel closes by itself shortly after
    /// (after the token's answer has gone - the server is never stopped
    /// inside its own event).
    /// - Parameters:
    ///   - client: the BookManager's name.
    ///   - token: the token.
    private func paired(_ client: String, _ token: String) {
        LinkSettings.keep(token: token, for: client)
        pairings += 1
        // its books asked for at once
        StreamLibrary.shared.peersChanged(managers)
        panelCode = ""
        panelStatus = "Paired with " + client + ". Its books are streamed to this Apple TV."
        debugLog("link: paired with " + client + " - its books are streamed; the panel closes")
        DispatchQueue.main.asyncAfter(deadline: .now() + LinkModel.closeAfterPairing) { [weak self] in
            MainActor.assumeIsolated {
                self?.closePanel(why: "paired - its books are streamed, the panel closed by itself")
            }
        }
    }

    /// The code stopped working without a pairing.
    /// - Parameters:
    ///   - client: the BookManager's name.
    ///   - why: why.
    private func pairEnded(_ client: String, _ why: String) {
        panelCode = ""
        panelStatus = "Not paired (" + why + "). " + client + " can ask again."
        debugLog("link: pairing with " + client + " ended - " + why)
    }

    /// Bonjour's addresses changed: they are the ones asked from now on.
    /// - Parameter addresses: all of them.
    private func bonjourFound(_ addresses: [String]) {
        found = addresses
        if addresses.isEmpty {
            debugLog("link: Bonjour finds no BookManager now")
        } else {
            debugLog("link: Bonjour finds BookManager at " + addresses.joined(separator: ", "))
        }
        watcher.watch(addresses)
    }

    /// The watcher heard a BookManager, or one went.
    private func peersChanged() {
        managers = watcher.peers.values.sorted { $0.name < $1.name }
        StreamLibrary.shared.peersChanged(managers)
        if panelOpen {
            announcer.setHosts(managers.map(\.host))
            waitingStatus()
        }
    }
}
