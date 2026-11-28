// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation
import Network

/// Says "this reader is here" every 2 s while the link panel is open: one
/// line of JSON by UDP to port 47820 of each BookManager heard - unicast
/// only, as the iPad does (no broadcast without Apple's multicast
/// entitlement). BookManager lists the reader from it and asks to pair
/// (notes/Link-protocol.md, section 3). Main thread only.
final class LinkAnnouncer {
    /// The UDP connections, by the BookManager's address.
    private var connections: [String: NWConnection] = [:]
    /// Sends every 2 s.
    private var timer: Timer?
    /// The announcement.
    private var text = Data()

    /// Starts announcing.
    /// - Parameters:
    ///   - name: this reader's name ("Apple TV").
    ///   - id: its id on the link.
    ///   - port: its HTTP server's port.
    func start(name: String, id: String, port: Int) {
        let object: [String: Any] = ["link": Link.version, "app": Link.appReader, "name": name, "id": id,
                                     "port": port]
        text = (try? JSONSerialization.data(withJSONObject: object)) ?? Data()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: Link.watchEvery, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.sendAll()
            }
        }
        sendAll()
    }

    /// The BookManagers to tell (their addresses, no port).
    /// - Parameter hosts: the addresses.
    func setHosts(_ hosts: [String]) {
        for (host, connection) in connections where !hosts.contains(host) {
            connection.cancel()
            connections.removeValue(forKey: host)
        }
        for host in hosts where connections[host] == nil {
            guard let port = NWEndpoint.Port(rawValue: UInt16(Link.discoveryPort)) else { continue }
            let connection = NWConnection(host: NWEndpoint.Host(host), port: port, using: .udp)
            connection.start(queue: .main)
            connections[host] = connection
            debugLog("link: announcing this reader to " + host + " (UDP \(Link.discoveryPort))")
        }
        sendAll()
    }

    /// Stops announcing.
    func stop() {
        timer?.invalidate()
        timer = nil
        for connection in connections.values {
            connection.cancel()
        }
        connections.removeAll()
    }

    /// Sends the announcement to every BookManager heard.
    private func sendAll() {
        guard timer != nil, !text.isEmpty else { return }
        for connection in connections.values {
            connection.send(content: text, completion: .idempotent)
        }
    }
}
