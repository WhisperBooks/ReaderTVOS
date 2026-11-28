// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation
import Network

/// The reader's side of the link while its panel is open: an HTTP server on
/// 47821 (or the next free port up to 47830) that BookManager calls to pair,
/// as Epubunum's TLinkServer does for a reader (notes/Link-protocol.md,
/// sections 5 and 6). It answers /info, /pair, /pair/confirm, /bye, and for
/// a paired BookManager /space and /books (nothing kept here: books are
/// streamed); uploads are refused (507). One request a connection, then
/// closed. Main thread only.
final class LinkServer {
    /// A request read from a connection.
    private struct Request {
        /// GET or POST.
        var method = ""
        /// The path, lower case ("/pair/confirm").
        var path = ""
        /// The path as sent (for "no such call").
        var rawPath = ""
        /// The query's values, decoded.
        var query: [String: String] = [:]
        /// The headers, by lower-case name.
        var headers: [String: String] = [:]
        /// Where it came from, for the log.
        var from = ""
    }

    /// BookManager asked to pair: show the code (its name, the code).
    var onPairCode: ((String, String) -> Void)?
    /// Paired: its name and the token (kept by the caller).
    var onPaired: ((String, String) -> Void)?
    /// The code stopped working without a pairing (its name, why).
    var onPairEnded: ((String, String) -> Void)?
    /// A paired BookManager is closing (its name).
    var onBye: ((String) -> Void)?

    /// The port listened on (0 = not listening).
    private(set) var port = 0

    /// The listener (nil when stopped).
    private var listener: NWListener?
    /// Told once whether the server started (true) or why not.
    private var startDone: ((Bool, String) -> Void)?
    /// The connections open now (closed at the end).
    private var connections: [ObjectIdentifier: NWConnection] = [:]
    /// This reader's name on the link ("Apple TV").
    private let name: String
    /// This reader's id on the link.
    private let id: String
    /// The pairing code offered now ("" = none).
    private var pairCode = ""
    /// Who it was offered to.
    private var pairClient = ""
    /// Until when it is good.
    private var pairUntil = Date.distantPast
    /// Wrong codes sent for it.
    private var pairWrong = 0
    /// The last code was refused here: BookManager is told so.
    private var pairRefused = false

    /// The most a request's headers may take, bytes.
    private static let maxHeader = 65536
    /// A pairing code's life, seconds (LINK_PAIR_MINUTES).
    private static let pairSeconds: TimeInterval = 5 * 60

    /// Not started yet.
    /// - Parameters:
    ///   - name: this reader's name on the link.
    ///   - id: this reader's id on the link.
    init(name: String, id: String) {
        self.name = name
        self.id = id
    }

    /// Listens on the first free port of 47821 - 47830.
    /// - Parameter done: told once: started, or why not.
    func start(_ done: @escaping (Bool, String) -> Void) {
        startDone = done
        listen(on: Link.httpPorts.lowerBound)
    }

    /// Stops listening and closes every connection.
    func stop() {
        if let old = listener {
            old.stateUpdateHandler = nil
            old.newConnectionHandler = nil
            old.cancel()
        }
        listener = nil
        port = 0
        for connection in connections.values {
            connection.stateUpdateHandler = nil
            connection.cancel()
        }
        connections.removeAll()
        startDone = nil
    }

    /// The code offered is refused here: BookManager is told so when it
    /// sends it; it may ask again.
    func refusePair() {
        pairCode = ""
        pairRefused = true
    }

    /// Tries to listen on a port, else the next.
    /// - Parameter number: the port.
    private func listen(on number: Int) {
        guard number <= Link.httpPorts.upperBound else {
            finishStart(false, "no free port from \(Link.httpPorts.lowerBound) to \(Link.httpPorts.upperBound)")
            return
        }
        guard let nwPort = NWEndpoint.Port(rawValue: UInt16(number)) else { return }
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        let next: NWListener
        do {
            next = try NWListener(using: parameters, on: nwPort)
        } catch {
            debugLog("link: port \(number) not taken - \(error)")
            listen(on: number + 1)
            return
        }
        next.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                self?.listenerState(next, number, state)
            }
        }
        next.newConnectionHandler = { [weak self] connection in
            MainActor.assumeIsolated {
                self?.accept(connection)
            }
        }
        listener = next
        next.start(queue: .main)
    }

    /// The listener's state: ready = started; failed = the next port.
    /// - Parameters:
    ///   - which: the listener.
    ///   - number: its port.
    ///   - state: the new state.
    private func listenerState(_ which: NWListener, _ number: Int, _ state: NWListener.State) {
        guard listener === which else { return }
        switch state {
        case .ready:
            port = number
            finishStart(true, "listening on port \(number)")
        case .failed(let error), .waiting(let error):
            which.stateUpdateHandler = nil
            which.newConnectionHandler = nil
            which.cancel()
            listener = nil
            if port == 0 {
                debugLog("link: port \(number) not taken - \(error)")
                listen(on: number + 1)
            } else {
                debugLog("link: the server stopped - \(error)")
                port = 0
            }
        default:
            break
        }
    }

    /// Tells the caller once how the start went.
    /// - Parameters:
    ///   - ok: listening.
    ///   - text: what happened.
    private func finishStart(_ ok: Bool, _ text: String) {
        let done = startDone
        startDone = nil
        done?(ok, text)
    }

    /// A connection came: its request is read.
    /// - Parameter connection: the connection.
    private func accept(_ connection: NWConnection) {
        connections[ObjectIdentifier(connection)] = connection
        connection.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .failed, .cancelled:
                    self?.forget(connection)
                default:
                    break
                }
            }
        }
        connection.start(queue: .main)
        read(connection, Data())
    }

    /// Reads more of a request.
    /// - Parameters:
    ///   - connection: the connection.
    ///   - buffer: what came so far.
    private func read(_ connection: NWConnection, _ buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, complete, error in
            MainActor.assumeIsolated {
                self?.received(connection, buffer, data, complete, error)
            }
        }
    }

    /// Part of a request came: answered once its headers (and its small
    /// body) are here.
    /// - Parameters:
    ///   - connection: the connection.
    ///   - before: what came before.
    ///   - data: what came now.
    ///   - complete: the other side has finished sending.
    ///   - error: what went wrong, if anything.
    private func received(_ connection: NWConnection, _ before: Data, _ data: Data?, _ complete: Bool,
                          _ error: NWError?) {
        var buffer = before
        if let data {
            buffer.append(data)
        }
        guard let end = buffer.range(of: Data("\r\n\r\n".utf8)) else {
            if error != nil || complete || buffer.count > LinkServer.maxHeader {
                close(connection)
            } else {
                read(connection, buffer)
            }
            return
        }
        var request = LinkServer.parse(buffer[..<end.lowerBound])
        request.from = LinkServer.remoteText(connection)
        // a small body (none is expected) is read first, so the answer is
        // not cut off; an upload's body is not: it is refused at once
        let length = Int(request.headers["content-length"] ?? "") ?? 0
        let bodyHere = buffer.count - end.upperBound
        if length > bodyHere, length <= LinkServer.maxHeader, request.headers["x-link-upload"] != "1",
           error == nil, !complete {
            read(connection, buffer)
            return
        }
        let (status, answer) = handle(request)
        send(connection, status, answer)
    }

    /// The request line and headers taken apart.
    /// - Parameter head: the bytes before the blank line.
    /// - Returns: the request.
    private static func parse(_ head: Data) -> Request {
        var request = Request()
        let lines = String(decoding: head, as: UTF8.self).components(separatedBy: "\r\n")
        let first = lines.first?.split(separator: " ") ?? []
        if first.count >= 2 {
            request.method = String(first[0]).uppercased()
            let target = first[1]
            if let mark = target.firstIndex(of: "?") {
                request.rawPath = String(target[..<mark])
                for pair in target[target.index(after: mark)...].split(separator: "&") {
                    if let equals = pair.firstIndex(of: "=") {
                        request.query[decode(pair[..<equals]).lowercased()] = decode(pair[pair.index(after: equals)...])
                    } else {
                        request.query[decode(pair).lowercased()] = ""
                    }
                }
            } else {
                request.rawPath = String(target)
            }
            request.path = request.rawPath.lowercased()
        }
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            request.headers[key] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }
        return request
    }

    /// A query value decoded: "+" is a space (Delphi's URL encoding), then
    /// the %xx.
    /// - Parameter text: the value as sent.
    /// - Returns: the value.
    private static func decode(_ text: Substring) -> String {
        let spaced = text.replacingOccurrences(of: "+", with: " ")
        return spaced.removingPercentEncoding ?? spaced
    }

    /// Where a connection came from ("192.168.1.63").
    /// - Parameter connection: the connection.
    /// - Returns: the address, or "?".
    private static func remoteText(_ connection: NWConnection) -> String {
        if case .hostPort(let host, _) = connection.endpoint {
            var text = "\(host)"
            if let cut = text.firstIndex(of: "%") {
                text = String(text[..<cut])
            }
            return text
        }
        return "?"
    }

    /// The token sent is a paired BookManager's.
    /// - Parameter token: the token.
    /// - Returns: the BookManager's name, or "" when it is not.
    private static func pairedName(_ token: String) -> String {
        guard token.count >= 16 else { return "" }
        for line in LinkSettings.tokensText.split(separator: "\n").reversed() {
            guard let equals = line.firstIndex(of: "=") else { continue }
            if line[..<equals] == token {
                return String(line[line.index(after: equals)...])
            }
        }
        return ""
    }

    /// Answers a request (Epubunum's TLinkServer.CommandGet, a reader's part).
    /// - Parameter request: the request.
    /// - Returns: the HTTP status and the JSON object to send.
    private func handle(_ request: Request) -> (Int, [String: Any]) {
        debugLog("link: \(request.method) \(request.rawPath) from \(request.from)")
        var token = request.headers["x-link-token"] ?? ""
        if token.isEmpty {
            token = request.query["token"] ?? ""
        }
        let paired = LinkServer.pairedName(token)
        switch request.path {
        case "/info":
            return (200, ["link": Link.version, "app": Link.appReader, "name": name, "id": id,
                          "paired": !paired.isEmpty, "ticket": false])
        case "/pair":
            var client = (request.query["client"] ?? "").trimmingCharacters(in: .whitespaces)
            if client.isEmpty {
                client = request.from
            }
            pairCode = String(format: "%06d", Int.random(in: 0..<1_000_000))
            pairClient = client
            pairUntil = Date().addingTimeInterval(LinkServer.pairSeconds)
            pairWrong = 0
            pairRefused = false
            onPairCode?(client, pairCode)
            return (200, ["ok": true, "message": "Type the code " + Link.appReader + " shows"])
        case "/pair/confirm":
            return confirm(request)
        case "/pair/ticket":
            return (404, ["ok": false, "error": Link.appReader + " takes no tickets: pair with the code"])
        default:
            break
        }
        guard !paired.isEmpty else {
            return (401, ["ok": false, "error": "not paired - pair with this " + Link.appReader + " first"])
        }
        switch request.path {
        case "/space":
            let free = LinkServer.freeBytes()
            let space: [String: Any] = ["folder": "", "free": free]
            return (200, ["books": space, "audio": space, "reserve": 1024 * 1024 * 1024])
        case "/books":
            return (200, ["books": [Any](), "offers": [Any]()])
        case "/upload/check", "/upload":
            return (507, ["ok": false, "error": "an Apple TV keeps no books sent to it: it streams them " +
                "(Send while it streams offers them)"])
        case "/bye":
            onBye?(paired)
            return (200, ["ok": true])
        default:
            return (404, ["ok": false, "error": "no such call: " + request.rawPath])
        }
    }

    /// /pair/confirm: the code checked; the token made and kept when it is
    /// right (five wrong codes end it).
    /// - Parameter request: the request.
    /// - Returns: the HTTP status and the JSON object to send.
    private func confirm(_ request: Request) -> (Int, [String: Any]) {
        var client = (request.query["client"] ?? "").trimmingCharacters(in: .whitespaces)
        let code = (request.query["code"] ?? "").trimmingCharacters(in: .whitespaces)
        if client.isEmpty {
            client = pairClient
        }
        if pairRefused {
            return (403, ["ok": false, "error": "the connection was refused on " + Link.appReader])
        }
        if pairCode.isEmpty || Date() > pairUntil {
            pairCode = ""
            return (403, ["ok": false, "error": "no code is offered now: ask again"])
        }
        if code != pairCode {
            pairWrong += 1
            if pairWrong >= 5 {
                pairCode = ""
                onPairEnded?(client, "wrong code five times")
                return (403, ["ok": false, "error": "wrong code five times: ask again"])
            }
            return (403, ["ok": false, "error": "wrong code"])
        }
        pairCode = ""
        let token = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        onPaired?(client, token)
        return (200, ["ok": true, "token": token])
    }

    /// The free space of the device (Caches' volume), bytes.
    /// - Returns: the bytes, or -1 when not known.
    private static func freeBytes() -> Int {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first,
              let values = try? caches.resourceValues(forKeys: [.volumeAvailableCapacityKey]),
              let free = values.volumeAvailableCapacity else {
            return -1
        }
        return free
    }

    /// Sends the answer, then closes the connection.
    /// - Parameters:
    ///   - connection: the connection.
    ///   - status: the HTTP status.
    ///   - answer: the JSON object.
    private func send(_ connection: NWConnection, _ status: Int, _ answer: [String: Any]) {
        let body = (try? JSONSerialization.data(withJSONObject: answer)) ?? Data("{}".utf8)
        let reasons = [200: "OK", 401: "Unauthorized", 403: "Forbidden", 404: "Not Found", 507: "Insufficient Storage"]
        let head = "HTTP/1.1 \(status) \(reasons[status] ?? "Error")\r\n" +
            "Content-Type: application/json; charset=utf-8\r\n" +
            "Content-Length: \(body.count)\r\n" +
            "Connection: close\r\n\r\n"
        connection.send(content: Data(head.utf8) + body, completion: .contentProcessed { [weak self] _ in
            MainActor.assumeIsolated {
                self?.close(connection)
            }
        })
    }

    /// Closes a connection.
    /// - Parameter connection: the connection.
    private func close(_ connection: NWConnection) {
        connection.stateUpdateHandler = nil
        connection.cancel()
        forget(connection)
    }

    /// A connection is no longer kept.
    /// - Parameter connection: the connection.
    private func forget(_ connection: NWConnection) {
        connections.removeValue(forKey: ObjectIdentifier(connection))
    }
}
