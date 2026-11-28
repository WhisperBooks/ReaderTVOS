// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation
import Observation

/// A book a BookManager lists (its /books), as the library shows it.
nonisolated struct StreamBook: Codable, Equatable, Sendable {
    /// Its path on BookManager's computer (Windows' \ or a Mac's /).
    var path: String
    /// Its size, bytes (-1 = not given).
    var size: Int64

    /// Its file name ("Night Watch.epub"): the path's last part.
    var fileName: String {
        if let cut = path.lastIndex(where: { $0 == "\\" || $0 == "/" }) {
            return String(path[path.index(after: cut)...])
        }
        return path
    }

    /// Its title for now: the file name without ".epub" (the package's
    /// title comes when the book itself is read - step 3).
    var title: String {
        let name = fileName
        if name.lowercased().hasSuffix(".epub") {
            return String(name.dropLast(5))
        }
        return name
    }
}

/// A BookManager's list as last given, kept between runs.
nonisolated struct StreamList: Codable, Equatable, Sendable {
    /// "BookManager on MONSTER".
    var name: String
    /// Its books.
    var books: [StreamBook]
}

/// One cover of the library: a book and whether it can be read now.
struct LibraryEntry: Identifiable, Equatable {
    /// bookmanager://ID/PATH (the other readers' name for a streamed book).
    var id: String
    /// The BookManager's id.
    var managerId: String
    /// The book.
    var book: StreamBook
    /// Its BookManager is on the network, paired, and has answered.
    var available: Bool
}

/// BookManager's books, streamed (notes/Link-protocol.md, section 7; on the
/// other readers uStreamBook and uReaderStreams). Each paired BookManager on
/// the network is asked GET /books when it comes and every 20 s after (a
/// reader with no call for 30 s is not "streaming" on BookManager's Reader
/// tab). Its books are reachable once it has ANSWERED (zip 431) until it
/// goes (10 s unheard). The lists are kept between runs in UserDefaults, so
/// the library shows them, faint, while BookManager is away. Main thread
/// only.
@Observable
final class StreamLibrary {
    /// The app's one library of streamed books.
    static let shared = StreamLibrary()
    /// A paired BookManager is asked for its books this often, seconds.
    static let lookEvery: TimeInterval = 20
    /// UserDefaults' key of the lists.
    private static let listsKey = "streamLists"
    /// How long one /books may take, seconds.
    private static let listTimeout: TimeInterval = 10

    /// The lists by BookManager id, as each gave them last.
    private(set) var lists: [String: StreamList] = [:]
    /// The BookManagers whose books can be read now (ids).
    private(set) var reachable: Set<String> = []

    /// The paired BookManagers on the network now (from the link).
    private var upPeers: [LinkPeer] = []
    /// The ids being asked now (one call each at a time).
    private var asking: Set<String> = []
    /// Asks again every 20 s.
    private var timer: Timer?
    /// The calls.
    private let session: URLSession

    /// Made once, by `shared`: the lists of the last run read back.
    private init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = StreamLibrary.listTimeout
        configuration.timeoutIntervalForResource = StreamLibrary.listTimeout
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
        if let data = UserDefaults.standard.data(forKey: StreamLibrary.listsKey),
           let kept = try? JSONDecoder().decode([String: StreamList].self, from: data) {
            lists = kept
        }
        let count = lists.values.reduce(0) { $0 + $1.books.count }
        debugLog("stream: \(lists.count) BookManager list(s) kept from before, \(count) book(s) - faint until " +
            "BookManager answers")
    }

    /// The paired BookManagers on the network whose list has not come yet
    /// (their names): the library says it is getting their books.
    var waitingFor: [String] {
        upPeers.filter { !reachable.contains($0.id) }.map(\.name)
    }

    /// Every book of every list, by title; available or not.
    var entries: [LibraryEntry] {
        var result: [LibraryEntry] = []
        for (id, list) in lists {
            for book in list.books {
                result.append(LibraryEntry(id: StreamLibrary.bookName(id, book.path), managerId: id, book: book,
                                           available: reachable.contains(id)))
            }
        }
        return result.sorted {
            $0.book.title.localizedStandardCompare($1.book.title) == .orderedAscending
        }
    }

    /// The bytes of a book in the library, read from its BookManager (nil
    /// when that BookManager is not on the network, or not paired).
    /// - Parameter entry: the book.
    /// - Returns: the source.
    func source(for entry: LibraryEntry) -> RemoteFile? {
        guard reachable.contains(entry.managerId),
              let peer = upPeers.first(where: { $0.id == entry.managerId }) else { return nil }
        let token = LinkSettings.token(for: peer.name)
        guard !token.isEmpty, entry.book.size > 0 else { return nil }
        return RemoteFile(host: peer.host, port: peer.port, token: token, path: entry.book.path,
                          size: entry.book.size)
    }

    /// A streamed book's file name from its name ("Night Watch.epub").
    /// - Parameter name: bookmanager://ID/PATH.
    /// - Returns: the file name.
    nonisolated static func fileName(of name: String) -> String {
        var path = name
        if name.hasPrefix("bookmanager://"), let slash = name.dropFirst(14).firstIndex(of: "/") {
            path = String(name[name.index(after: slash)...]).removingPercentEncoding ?? name
        }
        return StreamBook(path: path, size: -1).fileName
    }

    /// A streamed book's name as the other readers give it:
    /// bookmanager://ID/PATH, the path URL-encoded.
    /// - Parameters:
    ///   - id: the BookManager's id.
    ///   - path: the book's path there.
    /// - Returns: the name.
    static func bookName(_ id: String, _ path: String) -> String {
        "bookmanager://" + id + "/" + (path.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? path)
    }

    /// The BookManagers on the network changed, or a pairing was made: the
    /// paired ones are asked for their books (a new one at once), the ones
    /// gone are no longer reachable.
    /// - Parameter peers: every BookManager heard now.
    func peersChanged(_ peers: [LinkPeer]) {
        let paired = peers.filter { !LinkSettings.token(for: $0.name).isEmpty }
        let before = Set(upPeers.map(\.id))
        upPeers = paired
        let now = Set(paired.map(\.id))
        for id in reachable where !now.contains(id) {
            reachable.remove(id)
            debugLog("stream: " + (lists[id]?.name ?? id) + " is no longer on the network - its books faint")
        }
        for peer in paired where !before.contains(peer.id) {
            debugLog("stream: " + peer.name + " is on the network (\(peer.host):\(peer.port)) - its books asked for")
            ask(peer)
        }
        if paired.isEmpty {
            timer?.invalidate()
            timer = nil
        } else if timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: StreamLibrary.lookEvery, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.askAll()
                }
            }
        }
    }

    /// Every paired BookManager on the network asked for its books.
    private func askAll() {
        for peer in upPeers {
            ask(peer)
        }
    }

    /// Asks one BookManager for its books (GET /books with the token).
    /// - Parameter peer: the BookManager.
    private func ask(_ peer: LinkPeer) {
        let token = LinkSettings.token(for: peer.name)
        guard !token.isEmpty, !asking.contains(peer.id),
              let url = URL(string: "http://\(peer.host):\(peer.port)/books") else { return }
        asking.insert(peer.id)
        var request = URLRequest(url: url)
        request.setValue(token, forHTTPHeaderField: "X-Link-Token")
        request.setValue(LinkModel.deviceName.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
                         forHTTPHeaderField: "X-Link-Client")
        let session = self.session
        Task { [weak self] in
            var books: [StreamBook]?
            var why = ""
            do {
                let (data, response) = try await session.data(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                if status == 200 {
                    books = StreamLibrary.parseBooks(data)
                    if books == nil {
                        why = "its answer is not a list"
                    }
                } else {
                    why = "HTTP \(status) - " + StreamLibrary.errorText(data)
                }
            } catch {
                why = error.localizedDescription
            }
            self?.answered(peer, books, why)
        }
    }

    /// A list came, or did not.
    /// - Parameters:
    ///   - peer: the BookManager asked.
    ///   - books: its books (nil = no list).
    ///   - why: why not, when there is no list.
    private func answered(_ peer: LinkPeer, _ books: [StreamBook]?, _ why: String) {
        asking.remove(peer.id)
        guard let books else {
            // one failed list does not make its books unreachable (no flicker)
            debugLog("stream: " + peer.name + " gave no list - " + why)
            return
        }
        // still on the network and paired?
        guard upPeers.contains(where: { $0.id == peer.id }) else { return }
        let list = StreamList(name: peer.name, books: books)
        let changed = lists[peer.id] != list
        if changed {
            lists[peer.id] = list
            save()
            debugLog("stream: " + peer.name + " has \(books.count) book(s)")
        }
        if !reachable.contains(peer.id) {
            reachable.insert(peer.id)
            debugLog("stream: " + peer.name + " answered - its books can be read")
        }
    }

    /// /books' "books" (path, size); its "offers" wait for step 6.
    /// - Parameter data: the answer.
    /// - Returns: the books, or nil when it is not a list.
    private static func parseBooks(_ data: Data) -> [StreamBook]? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let array = json["books"] as? [[String: Any]] else {
            return nil
        }
        var books: [StreamBook] = []
        for item in array {
            guard let path = item["path"] as? String, !path.isEmpty else { continue }
            let size = (item["size"] as? NSNumber)?.int64Value ?? -1
            books.append(StreamBook(path: path, size: size))
        }
        return books
    }

    /// The "error" of a JSON error answer.
    /// - Parameter data: the answer.
    /// - Returns: its text, or "".
    private static func errorText(_ data: Data) -> String {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return "" }
        return json["error"] as? String ?? ""
    }

    /// Keeps the lists for the next run.
    private func save() {
        if let data = try? JSONEncoder().encode(lists) {
            UserDefaults.standard.set(data, forKey: StreamLibrary.listsKey)
        }
    }
}
