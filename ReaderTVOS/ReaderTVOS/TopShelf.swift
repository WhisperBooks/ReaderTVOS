// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation
import TVServices

/// One book of the Top Shelf's "Continue reading", as the app writes it
/// for the TopShelf extension (its ContentProvider reads the same keys).
nonisolated struct TopShelfBook: Codable, Equatable, Sendable {
    /// The book's name in the library (bookmanager://ID/PATH).
    var id: String
    /// Its title.
    var title: String
    /// Its author ("" = none).
    var author: String
    /// Its cover's file in the shared folder ("" = none).
    var cover: String
}

/// The list the app writes for the TopShelf extension.
nonisolated struct TopShelfList: Codable, Equatable, Sendable {
    /// The books, the one opened last first.
    var books: [TopShelfBook]
}

/// The Home screen's Top Shelf (owner 20:39: "Some apps show highlights
/// at the top of the screen, Maybe we show recently active books?"): the
/// app writes the books opened here last - at most 10, with copies of
/// their covers - into the App Group's shared folder
/// (group.com.epubunum.reader, Library/Caches/TopShelf: recent.json and
/// the covers), and asks tvOS to show them again when the list changed.
/// The TopShelf extension (ReaderTVOS/TopShelf/ContentProvider.swift)
/// shows them as "Continue reading"; choosing one opens the app with
/// epubunum-tv://open?book=<the book's name>, and the book opens (and
/// plays, as every book opened does). Main thread only.
enum TopShelf {
    /// The App Group both targets share.
    static let group = "group.com.epubunum.reader"
    /// The address scheme the Top Shelf opens the app with (CFBundleURLTypes
    /// in ReaderTVOS-Info.plist).
    static let scheme = "epubunum-tv"
    /// How many books the shelf shows.
    static let most = 10
    /// The book a Top Shelf address asked for, waiting until its BookManager
    /// answers ("" = none).
    private static var pending = ""
    /// The pending book's wait was logged.
    private static var waitLogged = false

    /// The shared folder (nil = the App Group is not there - not
    /// provisioned).
    /// - Returns: Library/Caches/TopShelf in the group's container.
    static func folder() -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("Library/Caches/TopShelf", isDirectory: true)
    }

    /// Writes the books opened last (and their covers) for the shelf, and
    /// asks tvOS to show it again - only when the list changed.
    static func write() {
        guard let folder = folder() else {
            debugLog("top shelf: no shared folder - the App Group " + group + " is not on this build")
            return
        }
        let covers = CoverStore.shared
        // the books by their name and by their identity (zip 41: "opened"
        // is kept by identity - the same book in two libraries is one, and
        // the shelf opens the copy opened last, else one that can be read)
        let copies = BookModel.openedCopies()
        var byKey: [String: LibraryEntry] = [:]
        for entry in StreamLibrary.shared.allEntries {
            byKey[entry.id] = entry
            let key = BookModel.identity(of: entry)
            guard key != entry.id else { continue }
            if let have = byKey[key] {
                if copies[key] == entry.id || (copies[key] != have.id && !have.available && entry.available) {
                    byKey[key] = entry
                }
            } else {
                byKey[key] = entry
            }
        }
        var seen: Set<String> = []
        var recent: [LibraryEntry] = []
        for (key, _) in BookModel.openedTimes().sorted(by: { $0.value > $1.value }) {
            guard recent.count < most, let entry = byKey[key],
                  seen.insert(BookModel.identity(of: entry)).inserted else { continue }
            recent.append(entry)
        }
        let files = FileManager.default
        do {
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            debugLog("top shelf: the shared folder not made - \(error.localizedDescription)")
            return
        }
        var books: [TopShelfBook] = []
        var keep: Set<String> = ["recent.json"]
        for entry in recent {
            var cover = ""
            if let source = covers.coverFile(entry.id), files.fileExists(atPath: source.path) {
                cover = source.lastPathComponent
                let target = folder.appendingPathComponent(cover)
                // a cover made again (the book re-made) replaces the shelf's
                if files.fileExists(atPath: target.path),
                   !files.contentsEqual(atPath: source.path, andPath: target.path) {
                    try? files.removeItem(at: target)
                }
                if !files.fileExists(atPath: target.path) {
                    try? files.copyItem(at: source, to: target)
                }
                keep.insert(cover)
            }
            books.append(TopShelfBook(id: entry.id, title: covers.title(of: entry),
                                      author: covers.meta[entry.id]?.author ?? "", cover: cover))
        }
        let list = folder.appendingPathComponent("recent.json")
        guard let data = try? JSONEncoder().encode(TopShelfList(books: books)) else { return }
        if let old = try? Data(contentsOf: list), old == data {
            return
        }
        do {
            try data.write(to: list, options: .atomic)
        } catch {
            debugLog("top shelf: not written - \(error.localizedDescription)")
            return
        }
        // covers of books no longer on the shelf go
        if let names = try? files.contentsOfDirectory(atPath: folder.path) {
            for name in names where !keep.contains(name) {
                try? files.removeItem(at: folder.appendingPathComponent(name))
            }
        }
        TVTopShelfContentProvider.topShelfContentDidChange()
        debugLog("top shelf: \(books.count) book(s) in Continue reading" +
            (books.first.map { " - \"" + $0.title + "\" first" } ?? ""))
    }

    /// The app was opened with an address (the Top Shelf): its book opens.
    /// - Parameter url: epubunum-tv://open?book=<name>.
    static func handle(_ url: URL) {
        guard url.scheme == scheme,
              let book = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
                .first(where: { $0.name == "book" })?.value, !book.isEmpty else {
            debugLog("top shelf: an address not for a book - " + url.absoluteString)
            return
        }
        debugLog("top shelf: chosen - " + StreamLibrary.fileName(of: book))
        pending = book
        waitLogged = false
        // a web library's book: its list asked for (it may not be shown)
        StreamLibrary.shared.look(StreamLibrary.library(of: book))
        tryOpen()
    }

    /// Opens the book a Top Shelf address asked for, once its BookManager
    /// answers, or its web library's list comes (the library's lists come
    /// from before at once; a book can be read only when its BookManager is
    /// on the network, or its library's list came this run) - called again
    /// whenever the library changes.
    static func tryOpen() {
        guard !pending.isEmpty else { return }
        guard let entry = StreamLibrary.shared.allEntries.first(where: { $0.id == pending }) else {
            debugLog("top shelf: " + StreamLibrary.fileName(of: pending) + " is not in the library now")
            pending = ""
            return
        }
        guard entry.available else {
            if !waitLogged {
                waitLogged = true
                debugLog("top shelf: " + entry.book.fileName + " waits for " +
                    (entry.isWeb ? "its library's list" : "its BookManager"))
            }
            return
        }
        pending = ""
        let book = BookModel.shared
        if book.entry?.id == entry.id {
            debugLog("top shelf: " + entry.book.fileName + " is open already")
            return
        }
        LibraryMenu.shared.close()
        LibraryChooser.shared.close()
        if LinkModel.shared.panelOpen {
            LinkModel.shared.closePanel(why: "a book chosen on the Top Shelf")
        }
        if book.isOpen {
            book.close()
        }
        book.open(entry)
    }
}
