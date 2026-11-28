// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation

/// Asks each address it is given for GET /info every 2 s, as Epubunum's
/// TLinkWatcher does (notes/Link-protocol.md, section 4): an address with
/// no port is tried on the port that answered last, then 47821 - 47830; a
/// refused port or an HTTP error goes on to the next port; anything else
/// (a timeout, no route) ends that address's round. A BookManager that
/// answers is heard; one that has not answered for 10 s is gone. Main
/// thread only (the calls themselves wait off it).
final class LinkWatcher {
    /// Told when a BookManager is heard for the first time, moves, or goes.
    var onChange: (() -> Void)?

    /// The addresses asked: "host" or "host:port".
    private(set) var hosts: [String] = []
    /// The BookManagers heard, by id.
    private(set) var peers: [String: LinkPeer] = [:]
    /// What the last round found, an address a part ("192.168.1.63 does
    /// not answer (...)").
    private(set) var note = ""

    /// The rounds (nil when stopped).
    private var task: Task<Void, Never>?
    /// The port each address answered on last.
    private var lastPort: [String: Int] = [:]
    /// The calls: short time-outs, nothing kept between them.
    private let session: URLSession

    /// Not started yet.
    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = Link.watchTimeout
        configuration.timeoutIntervalForResource = Link.watchTimeout
        configuration.waitsForConnectivity = false
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    /// The addresses to ask from now on. The rounds start with the first
    /// address and go on while there are none too, so a BookManager heard
    /// before still goes 10 s after its last answer.
    /// - Parameter newHosts: "host" or "host:port" each.
    func watch(_ newHosts: [String]) {
        guard newHosts != hosts else { return }
        hosts = newHosts
        if hosts.isEmpty {
            debugLog("link: no address to ask")
        } else {
            debugLog("link: asking " + hosts.joined(separator: ", ") + " every \(Int(Link.watchEvery)) s")
        }
        if task == nil, !hosts.isEmpty {
            task = Task { [weak self] in
                while !Task.isCancelled {
                    guard let watcher = self else { return }
                    await watcher.round()
                    try? await Task.sleep(nanoseconds: UInt64(Link.watchEvery * 1_000_000_000))
                }
            }
        }
    }

    /// Stops asking.
    func stop() {
        task?.cancel()
        task = nil
        hosts = []
    }

    /// One round: every address asked once, then the silent ones dropped.
    private func round() async {
        var notes: [String] = []
        for host in hosts {
            if Task.isCancelled { return }
            notes.append(await ask(host))
        }
        let joined = notes.joined(separator: "; ")
        if joined != note {
            note = joined
            if !joined.isEmpty {
                debugLog("link: " + joined)
            }
        }
        dropSilent()
    }

    /// Asks one address for /info.
    /// - Parameter spec: "host" or "host:port".
    /// - Returns: what was found, for the log.
    private func ask(_ spec: String) async -> String {
        var host = spec.trimmingCharacters(in: .whitespaces)
        var ports: [Int] = []
        if let colon = host.lastIndex(of: ":"), host.firstIndex(of: ":") == colon,
           let fixed = Int(host[host.index(after: colon)...]), fixed > 0, fixed < 65536 {
            ports = [fixed]
            host = String(host[..<colon])
        } else {
            if let last = lastPort[spec] {
                ports.append(last)
            }
            ports.append(contentsOf: Link.httpPorts.filter { $0 != lastPort[spec] })
        }
        var others: [String] = []
        for port in ports {
            if Task.isCancelled { return "" }
            guard let url = URL(string: "http://\(host):\(port)/info") else {
                return "\(host) is not an address"
            }
            let answer: (Data, URLResponse)
            do {
                answer = try await session.data(from: url)
            } catch let error as URLError where error.code == .cannotConnectToHost {
                // nobody on that port: the next one
                continue
            } catch {
                return "\(host) does not answer (\(error.localizedDescription))"
            }
            let (data, response) = answer
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                // another program's HTTP: the next port
                continue
            }
            let app = json["app"] as? String ?? ""
            let id = json["id"] as? String ?? ""
            guard app == Link.appManager, !id.isEmpty else {
                others.append("\(app.isEmpty ? "something" : app) on port \(port)")
                continue
            }
            lastPort[spec] = port
            let name = json["name"] as? String ?? ""
            heard(LinkPeer(id: id, name: name, host: host, port: port, seen: Date()))
            return "BookManager \"\(name)\" answers at \(host):\(port)"
        }
        var result = "no BookManager answers at \(host)"
        if ports.count == 1 {
            result += ":\(ports[0])"
        } else {
            result += " (ports \(Link.httpPorts.lowerBound) - \(Link.httpPorts.upperBound))"
        }
        if !others.isEmpty {
            result += " - there: " + others.joined(separator: ", ")
        }
        return result
    }

    /// A BookManager answered: kept, and told when it is new or moved.
    /// - Parameter peer: what it said, and where.
    private func heard(_ peer: LinkPeer) {
        let before = peers[peer.id]
        peers[peer.id] = peer
        if before == nil {
            debugLog("link: \"\(peer.name)\" is on the network (\(peer.host):\(peer.port))")
            onChange?()
        } else if before?.host != peer.host || before?.port != peer.port || before?.name != peer.name {
            debugLog("link: \"\(peer.name)\" now at \(peer.host):\(peer.port)")
            onChange?()
        }
    }

    /// The BookManagers not heard for 10 s are gone.
    private func dropSilent() {
        let now = Date()
        var gone = false
        for (id, peer) in peers where now.timeIntervalSince(peer.seen) > Link.goneSeconds {
            peers.removeValue(forKey: id)
            debugLog("link: \"\(peer.name)\" is no longer on the network")
            gone = true
        }
        if gone {
            onChange?()
        }
    }
}
