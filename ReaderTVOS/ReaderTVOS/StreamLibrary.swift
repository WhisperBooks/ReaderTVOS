// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation
import Observation

/// A book a BookManager lists (its /books), or a web library's
/// library.json, as the library shows it.
nonisolated struct StreamBook: Codable, Equatable, Sendable {
    /// Its path on BookManager's computer (Windows' \ or a Mac's /), or in
    /// the web library's list ("a-christmas-carol.epub").
    var path: String
    /// Its size, bytes (-1 = not given).
    var size: Int64
    /// A web library's book: its address (https://...); nil = BookManager's.
    var url: String?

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

/// A BookManager's list, or a web library's, as last given, kept between
/// runs.
nonisolated struct StreamList: Codable, Equatable, Sendable {
    /// "BookManager on MONSTER", "Public".
    var name: String
    /// Its books.
    var books: [StreamBook]
}

/// One cover of the library: a book and whether it can be read now.
struct LibraryEntry: Identifiable, Equatable {
    /// bookmanager://ID/PATH (the other readers' name for a streamed book),
    /// or library://LIBRARY/PATH (a web library's).
    var id: String
    /// The BookManager's id, or the web library's.
    var managerId: String
    /// Its library: "bookmanager", or a web library's id ("public").
    var library: String
    /// The book.
    var book: StreamBook
    /// Its BookManager is on the network, paired, and has answered - or
    /// its web library's list came this run (and gave its size).
    var available: Bool

    /// It is a web library's book (read from the web, not from BookManager).
    var isWeb: Bool { library != Libraries.bookManagerId }
}

/// BookManager's books, streamed (notes/Link-protocol.md, section 7; on the
/// other readers uStreamBook and uReaderStreams). Each paired BookManager on
/// the network is asked GET /books when it comes and every 20 s after (a
/// reader with no call for 30 s is not "streaming" on BookManager's Reader
/// tab). Its books are reachable once it has ANSWERED (zip 431) until it
/// goes (10 s unheard). The lists are kept between runs in UserDefaults, so
/// the library shows them, faint, while BookManager is away.
///
/// The web libraries (Libraries.directory - Public): the library shown is
/// asked for its library.json (`look`) - never one not shown, so nothing
/// is asked of the web unless it is chosen (or a Top Shelf book is one of
/// its). Its books are reachable once the list has come this run; their
/// bytes are read by HTTP byte ranges (RemoteFile, RangeAudio). A book
/// the list gives no size for is asked its size once (a 1-byte range: R2's
/// Content-Range gives the whole). `entries` is the library shown;
/// `allEntries` every library's (the Top Shelf's). Main thread only.
@Observable
final class StreamLibrary {
    /// The app's one library of streamed books.
    static let shared = StreamLibrary()
    /// A paired BookManager is asked for its books this often, seconds.
    static let lookEvery: TimeInterval = 20
    /// UserDefaults' key of the lists.
    private static let listsKey = "streamLists"
    /// UserDefaults' key of the web libraries' lists.
    private static let webListsKey = "webLists"
    /// How long one /books may take, seconds.
    private static let listTimeout: TimeInterval = 10

    /// The lists by BookManager id, as each gave them last.
    private(set) var lists: [String: StreamList] = [:]
    /// The BookManagers whose books can be read now (ids).
    private(set) var reachable: Set<String> = []
    /// The web libraries' lists by library id, as each gave them last.
    private(set) var webLists: [String: StreamList] = [:]
    /// The web libraries whose list came this run (ids).
    private(set) var webReachable: Set<String> = []
    /// The web libraries being asked for their list now (ids).
    private(set) var webAsking: Set<String> = []
    /// Why a web library's list did not come, by its id (none = it came,
    /// or it was not asked yet).
    private(set) var webWhy: [String: String] = [:]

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
        if let data = UserDefaults.standard.data(forKey: StreamLibrary.webListsKey),
           let kept = try? JSONDecoder().decode([String: StreamList].self, from: data) {
            webLists = kept
        }
        let count = lists.values.reduce(0) { $0 + $1.books.count }
        let web = webLists.values.reduce(0) { $0 + $1.books.count }
        debugLog("stream: \(lists.count) BookManager list(s) kept from before, \(count) book(s); " +
            "\(webLists.count) web library list(s), \(web) book(s) - faint until they answer")
    }

    /// The paired BookManagers on the network whose list has not come yet
    /// (their names): the library says it is getting their books.
    var waitingFor: [String] {
        upPeers.filter { !reachable.contains($0.id) }.map(\.name)
    }

    /// The library shown's books (Select Library), by title; available or
    /// not.
    var entries: [LibraryEntry] {
        entries(of: ReaderSettings.shared.shownLibrary)
    }

    /// Every library's books (a Top Shelf book may be in one not shown).
    var allEntries: [LibraryEntry] {
        Libraries.all.flatMap { entries(of: $0.id) }
    }

    /// One library's books, by title; available or not.
    /// - Parameter library: its id.
    /// - Returns: the books.
    func entries(of library: String) -> [LibraryEntry] {
        var result: [LibraryEntry] = []
        if library == Libraries.bookManagerId {
            for (id, list) in lists {
                for book in list.books {
                    result.append(LibraryEntry(id: StreamLibrary.bookName(id, book.path), managerId: id,
                                               library: library, book: book, available: reachable.contains(id)))
                }
            }
        } else if let list = webLists[library] {
            for book in list.books {
                result.append(LibraryEntry(id: StreamLibrary.webBookName(library, book.path), managerId: library,
                                           library: library, book: book,
                                           available: webReachable.contains(library) && book.size > 0))
            }
        }
        return result.sorted {
            $0.book.title.localizedStandardCompare($1.book.title) == .orderedAscending
        }
    }

    /// The library shown is being asked for its books, and none are known
    /// yet or the ones kept are shown faint (the library's spinner).
    /// - Returns: the names being waited for ("" none).
    var shownWaitingFor: [String] {
        let shown = ReaderSettings.shared.shownLibrary
        if shown == Libraries.bookManagerId {
            return waitingFor
        }
        return webAsking.contains(shown) && !webReachable.contains(shown) ? [Libraries.name(shown)] : []
    }

    /// The bytes of a book in the library, read from its BookManager or its
    /// web library (nil when that BookManager is not on the network, or not
    /// paired; or the web library's list has not come this run).
    /// - Parameter entry: the book.
    /// - Returns: the source.
    func source(for entry: LibraryEntry) -> RemoteFile? {
        if entry.isWeb {
            guard webReachable.contains(entry.library), entry.book.size > 0,
                  let address = entry.book.url, let url = URL(string: address) else { return nil }
            return RemoteFile(url: url, size: entry.book.size)
        }
        guard reachable.contains(entry.managerId),
              let peer = upPeers.first(where: { $0.id == entry.managerId }) else { return nil }
        let token = LinkSettings.token(for: peer.name)
        guard !token.isEmpty, entry.book.size > 0 else { return nil }
        return RemoteFile(host: peer.host, port: peer.port, token: token, path: entry.book.path,
                          size: entry.book.size)
    }

    /// A streamed book's file name from its name ("Night Watch.epub").
    /// - Parameter name: bookmanager://ID/PATH or library://LIBRARY/PATH.
    /// - Returns: the file name.
    nonisolated static func fileName(of name: String) -> String {
        var path = name
        for prefix in ["bookmanager://", "library://"] where name.hasPrefix(prefix) {
            if let slash = name.dropFirst(prefix.count).firstIndex(of: "/") {
                path = String(name[name.index(after: slash)...]).removingPercentEncoding ?? name
            }
        }
        return StreamBook(path: path, size: -1).fileName
    }

    /// The library a book's name is in.
    /// - Parameter name: bookmanager://ID/PATH or library://LIBRARY/PATH.
    /// - Returns: "bookmanager", or the web library's id.
    nonisolated static func library(of name: String) -> String {
        let prefix = "library://"
        guard name.hasPrefix(prefix), let slash = name.dropFirst(prefix.count).firstIndex(of: "/") else {
            return Libraries.bookManagerId
        }
        return String(name[name.index(name.startIndex, offsetBy: prefix.count)..<slash])
    }

    /// A web library's book's name: library://LIBRARY/PATH, the path
    /// URL-encoded (as a streamed book's).
    /// - Parameters:
    ///   - library: the library's id.
    ///   - path: the book's path in its list.
    /// - Returns: the name.
    static func webBookName(_ library: String, _ path: String) -> String {
        "library://" + library + "/" + (path.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? path)
    }

    /// Asks a web library for its list (library.json), unless it has given
    /// it this run or is being asked now; nothing for BookManager's.
    /// - Parameter library: the library's id.
    func look(_ library: String) {
        guard let info = Libraries.info(library), !info.listURL.isEmpty, !webReachable.contains(library),
              !webAsking.contains(library), let url = URL(string: info.listURL) else { return }
        webAsking.insert(library)
        debugLog("stream: the " + info.name + " library's list asked for - " + info.listURL)
        let session = self.session
        let start = Date()
        Task { [weak self] in
            let answer = await StreamLibrary.readList(url, session)
            self?.webAnswered(info, answer.books, answer.why, start)
        }
    }

    /// The library shown is asked for its list when it is a web library
    /// (the library screen calls this while it is shown: again every minute
    /// until the list comes).
    func lookShown() {
        let shown = ReaderSettings.shared.shownLibrary
        if shown != Libraries.bookManagerId {
            look(shown)
        }
    }

    /// A web library's list came, or did not.
    /// - Parameters:
    ///   - info: the library.
    ///   - books: its books (nil = no list).
    ///   - why: why not, when there is no list.
    ///   - start: when it was asked.
    private func webAnswered(_ info: LibraryInfo, _ books: [StreamBook]?, _ why: String, _ start: Date) {
        webAsking.remove(info.id)
        let took = String(format: "%.1f s", Date().timeIntervalSince(start))
        guard let books else {
            webWhy[info.id] = why
            debugLog("stream: the " + info.name + " library gave no list - " + why + " (" + took + ")")
            return
        }
        webWhy[info.id] = nil
        let list = StreamList(name: info.name, books: books)
        if webLists[info.id] != list {
            webLists[info.id] = list
            if let data = try? JSONEncoder().encode(webLists) {
                UserDefaults.standard.set(data, forKey: StreamLibrary.webListsKey)
            }
        }
        webReachable.insert(info.id)
        let sized = books.filter { $0.size > 0 }.count
        debugLog("stream: the " + info.name + " library has \(books.count) book(s)" +
            (sized < books.count ? ", \(books.count - sized) with no size (unavailable)" : "") +
            " - its books can be read (" + took + ")")
    }

    /// Reads a web library's list (any thread): {"books":[{"path","size"}]},
    /// each path an address of its own or one beside the list; a book with
    /// no size is asked it (a 1-byte range). HTTPS only.
    /// - Parameters:
    ///   - url: the list's address.
    ///   - session: the calls.
    /// - Returns: the books, or nil and why not.
    nonisolated private static func readList(_ url: URL,
                                             _ session: URLSession) async -> (books: [StreamBook]?, why: String) {
        do {
            let (data, response) = try await session.data(from: url)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 else {
                return (nil, "HTTP \(status)")
            }
            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let array = json["books"] as? [[String: Any]] else {
                return (nil, "its answer is not a list")
            }
            var books: [StreamBook] = []
            for item in array {
                guard let path = item["path"] as? String, !path.isEmpty else { continue }
                guard let address = bookURL(path, beside: url) else {
                    debugLog("stream: " + path + " left out - not an https address")
                    continue
                }
                var size = (item["size"] as? NSNumber)?.int64Value ?? -1
                if size <= 0 {
                    size = await sizeOf(address, session)
                    debugLog("stream: " + path + (size > 0 ? " - its size asked: \(size) bytes" : " - no size"))
                }
                books.append(StreamBook(path: path, size: size, url: address.absoluteString))
            }
            return (books, "")
        } catch {
            return (nil, error.localizedDescription)
        }
    }

    /// A book's address from its path in a list: an address of its own
    /// (https://...), or a name beside the list.
    /// - Parameters:
    ///   - path: the path.
    ///   - list: the list's address.
    /// - Returns: the address (https only), or nil.
    nonisolated private static func bookURL(_ path: String, beside list: URL) -> URL? {
        var url: URL?
        if path.contains("://") {
            url = URL(string: path)
        } else if let encoded = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) {
            url = URL(string: encoded, relativeTo: list)?.absoluteURL
        }
        guard let url, url.scheme?.lowercased() == "https" else { return nil }
        return url
    }

    /// A web book's size: a 1-byte range asked, the whole from its
    /// Content-Range ("bytes 0-0/27390563").
    /// - Parameters:
    ///   - url: the book.
    ///   - session: the calls.
    /// - Returns: the size, or -1.
    nonisolated private static func sizeOf(_ url: URL, _ session: URLSession) async -> Int64 {
        var request = URLRequest(url: url)
        request.setValue("bytes=0-0", forHTTPHeaderField: "Range")
        guard let answer = try? await session.data(for: request),
              let http = answer.1 as? HTTPURLResponse, http.statusCode == 206,
              let range = http.value(forHTTPHeaderField: "Content-Range"),
              let slash = range.lastIndex(of: "/"),
              let size = Int64(range[range.index(after: slash)...].trimmingCharacters(in: .whitespaces)) else {
            return -1
        }
        return size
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
