// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation
import Network

/// Looks for BookManager by Bonjour (`_epubunum._tcp` in `local.`) and finds
/// each one's IPv4 address and port, as Epubunum's TBonjourBrowser does on
/// the iPad: every change is reported as the whole list of "address:port".
/// A service's address is found by connecting to it once (the connection
/// is closed as soon as it is up). While no service has an address, the
/// browse is started again every 10 s and each name is looked up again
/// (tvOS keeps names of a closed BookManager for a while). Main thread only.
final class BonjourFinder {
    /// A service seen by the browse.
    private struct Service {
        /// Where Bonjour says it is.
        var endpoint: NWEndpoint
        /// "address:port" once found ("" until then).
        var address: String = ""
        /// The connection that finds the address (nil when none is open).
        var resolving: NWConnection?
    }

    /// Told of every change: all the addresses found ("192.168.1.63:47821").
    var onFound: (([String]) -> Void)?

    /// The browse (nil when stopped).
    private var browser: NWBrowser?
    /// The services seen, by their names ("BookManager on MONSTER").
    private var services: [String: Service] = [:]
    /// Starts the browse again while nothing has an address.
    private var againTimer: Timer?
    /// The addresses last reported.
    private var reported: [String] = []

    /// Starts looking.
    func start() {
        browse()
        againTimer = Timer.scheduledTimer(withTimeInterval: Link.bonjourAgain, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.lookAgainIfNothing()
            }
        }
    }

    /// Stops looking (the addresses found are kept until started again).
    func stop() {
        againTimer?.invalidate()
        againTimer = nil
        endBrowse()
        for name in services.keys {
            if let connection = services[name]?.resolving {
                BonjourFinder.close(connection)
            }
            services[name]?.resolving = nil
        }
    }

    /// Starts the browse (again: a new browse asks the network at once).
    private func browse() {
        endBrowse()
        let parameters = NWParameters()
        parameters.includePeerToPeer = false
        let next = NWBrowser(for: .bonjourWithTXTRecord(type: Link.bonjourType, domain: Link.bonjourDomain),
                             using: parameters)
        next.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                self?.browserState(state)
            }
        }
        next.browseResultsChangedHandler = { [weak self] results, _ in
            MainActor.assumeIsolated {
                self?.resultsChanged(results)
            }
        }
        browser = next
        next.start(queue: .main)
    }

    /// Ends the browse; its handlers go with it (nothing from it comes after).
    private func endBrowse() {
        if let old = browser {
            old.stateUpdateHandler = nil
            old.browseResultsChangedHandler = nil
            old.cancel()
        }
        browser = nil
    }

    /// The browse's state, for the log (a refusal says why).
    /// - Parameter state: the new state.
    private func browserState(_ state: NWBrowser.State) {
        switch state {
        case .ready:
            debugLog("bonjour: looking for " + Link.bonjourType + " on this network")
        case .failed(let error):
            debugLog("bonjour: the browse failed - \(error)" + BonjourFinder.hint(error))
        case .waiting(let error):
            debugLog("bonjour: the browse waits - \(error)" + BonjourFinder.hint(error))
        default:
            break
        }
    }

    /// What a Bonjour error usually means here.
    /// - Parameter error: the error.
    /// - Returns: " (why)" or "".
    private static func hint(_ error: NWError) -> String {
        if case .dns(let code) = error {
            if code == -65555 {
                return " (NoAuth: NSBonjourServices is not in the Info.plist)"
            }
            if code == -65570 {
                return " (PolicyDenied: the local network is not allowed - Settings)"
            }
        }
        return ""
    }

    /// The browse's results changed: names added are looked up, names gone
    /// are dropped.
    /// - Parameter results: every service seen now.
    private func resultsChanged(_ results: Set<NWBrowser.Result>) {
        var seen: Set<String> = []
        for result in results {
            guard case .service(let name, _, _, _) = result.endpoint else { continue }
            seen.insert(name)
            if services[name] != nil { continue }
            var details = ""
            if case .bonjour(let txt) = result.metadata {
                details = " (app " + (txt["app"] ?? "?") + ", id " + (txt["id"] ?? "?") + ", version " +
                    (txt["v"] ?? "?") + ")"
            }
            debugLog("bonjour: \"" + name + "\" heard" + details)
            services[name] = Service(endpoint: result.endpoint)
            resolve(name)
        }
        for name in services.keys where !seen.contains(name) {
            debugLog("bonjour: \"" + name + "\" left the network")
            if let connection = services[name]?.resolving {
                BonjourFinder.close(connection)
            }
            services.removeValue(forKey: name)
        }
        report()
    }

    /// Finds a service's IPv4 address and port by connecting to it.
    /// - Parameter name: the service's name.
    private func resolve(_ name: String) {
        guard let service = services[name], service.resolving == nil else { return }
        let parameters = NWParameters.tcp
        if let ip = parameters.defaultProtocolStack.internetProtocol as? NWProtocolIP.Options {
            ip.version = .v4
        }
        let connection = NWConnection(to: service.endpoint, using: parameters)
        services[name]?.resolving = connection
        connection.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                self?.resolveState(name, connection, state)
            }
        }
        connection.start(queue: .main)
        DispatchQueue.main.asyncAfter(deadline: .now() + Link.resolveTimeout) { [weak self] in
            MainActor.assumeIsolated {
                self?.resolveTimedOut(name, connection)
            }
        }
    }

    /// A lookup's connection changed state: its address, once it is up.
    /// - Parameters:
    ///   - name: the service's name.
    ///   - connection: the lookup's connection.
    ///   - state: its new state.
    private func resolveState(_ name: String, _ connection: NWConnection, _ state: NWConnection.State) {
        guard services[name]?.resolving === connection else {
            BonjourFinder.close(connection)
            return
        }
        switch state {
        case .ready:
            var address = ""
            if case .hostPort(let host, let port) = connection.currentPath?.remoteEndpoint {
                address = BonjourFinder.hostText(host) + ":" + String(port.rawValue)
            }
            BonjourFinder.close(connection)
            services[name]?.resolving = nil
            if address.isEmpty || address.hasPrefix("169.254.") {
                debugLog("bonjour: \"" + name + "\" has no address to use here")
                return
            }
            services[name]?.address = address
            debugLog("bonjour: found \"" + name + "\" at " + address)
            report()
        case .failed(let error), .waiting(let error):
            debugLog("bonjour: \"" + name + "\" not reached - \(error)")
            BonjourFinder.close(connection)
            services[name]?.resolving = nil
        default:
            break
        }
    }

    /// A lookup that took too long is given up (looked up again later).
    /// - Parameters:
    ///   - name: the service's name.
    ///   - connection: the lookup's connection.
    private func resolveTimedOut(_ name: String, _ connection: NWConnection) {
        guard services[name]?.resolving === connection else { return }
        debugLog("bonjour: \"" + name + "\" gave no address in \(Int(Link.resolveTimeout)) s")
        BonjourFinder.close(connection)
        services[name]?.resolving = nil
    }

    /// Ends a lookup's connection; its handler goes with it (it holds the
    /// connection).
    /// - Parameter connection: the connection.
    private static func close(_ connection: NWConnection) {
        connection.stateUpdateHandler = nil
        connection.cancel()
    }

    /// An address as text, without a scope ("192.168.1.63").
    /// - Parameter host: the host.
    /// - Returns: the text.
    private static func hostText(_ host: NWEndpoint.Host) -> String {
        var text: String
        switch host {
        case .ipv4(let address):
            text = "\(address)"
        case .ipv6(let address):
            text = "\(address)"
        case .name(let name, _):
            text = name
        @unknown default:
            text = "\(host)"
        }
        if let cut = text.firstIndex(of: "%") {
            text = String(text[..<cut])
        }
        return text
    }

    /// Every 10 s: nothing with an address - the browse again and the names
    /// looked up again.
    private func lookAgainIfNothing() {
        guard browser != nil, !services.values.contains(where: { !$0.address.isEmpty }) else { return }
        browse()
        for name in services.keys {
            debugLog("bonjour: \"" + name + "\" looked up again")
            resolve(name)
        }
    }

    /// Tells of the addresses when they changed.
    private func report() {
        let found = services.values.map(\.address).filter { !$0.isEmpty }.sorted()
        guard found != reported else { return }
        reported = found
        onFound?(found)
    }
}
