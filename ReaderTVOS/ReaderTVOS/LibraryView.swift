// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI

/// The library: the books of the library shown (Select Library -
/// BookManager's, or a web library's such as Public) as a grid of covers
/// (the title on a plain cover until the book's own cover is read), faint
/// and marked "Unavailable" while their BookManager is away or their web
/// library's list has not come. Its title names the library and counts
/// its books as the other readers' does ("BookManager - 12 books available
/// (3 unavailable)"). With no books: what to do, and the BookManagers found
/// (or why the web library did not answer). Select Library opens
/// LibraryChooser; Menu the library's menu; Select held on a cover that
/// book's menu (LibraryMenu). The order is the menu's Library order. While
/// it is shown a web library shown is asked for its list, again every
/// minute until it comes.
struct LibraryView: View {
    /// The link: the BookManagers heard.
    private let link = LinkModel.shared
    /// BookManager's books.
    private let library = StreamLibrary.shared
    /// Their covers, titles and authors.
    private let covers = CoverStore.shared
    /// The library's menu.
    private let menu = LibraryMenu.shared
    /// Select Library.
    private let chooser = LibraryChooser.shared
    /// The library's order.
    private let settings = ReaderSettings.shared
    /// The cover with the remote's focus (given back to the book whose
    /// menu closed).
    @FocusState private var focused: String?
    /// The cover that had the focus last: Down from the buttons above goes
    /// back to it (owner 20:44: "When going up it should remember where
    /// Down was").
    @State private var lastCover: String?

    /// Five covers a row.
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 48), count: 5)
    /// The first seconds after the start are over: with nothing found by
    /// then, the library stops saying it is looking.
    @State private var lookedLongEnough = false

    /// How long the empty library says it is looking for BookManager before
    /// it says there are no books, seconds.
    private static let lookingSeconds: UInt64 = 15
    /// Select held this long on a cover opens its menu, seconds (the other
    /// readers' TV: OK held).
    private static let holdSeconds = 0.5
    /// A web library's list not come is asked for again this often,
    /// seconds.
    private static let lookAgainSeconds: UInt64 = 60

    /// The title row, then the grid or the empty library.
    var body: some View {
        let shown = settings.shownLibrary
        let entries = LibraryView.ordered(library.entries, settings.librarySort, covers)
        VStack(alignment: .leading, spacing: 40) {
            HStack(alignment: .firstTextBaseline, spacing: 40) {
                Text(LibraryView.title(shown, entries))
                    .font(.title2)
                    .bold()
                // the books kept from before are shown while their list is
                // asked for: a spinner says so
                if !entries.isEmpty, !library.shownWaitingFor.isEmpty {
                    ProgressView()
                }
                Spacer()
                if !entries.isEmpty {
                    Button("Select Library") {
                        selectLibrary()
                    }
                }
                Button("Menu") {
                    menu.openLibrary()
                }
                .focused($focused, equals: LibraryMenu.menuButton)
                Text("epubunum " + Version.text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            // one focus section: Up from any cover reaches its buttons, not
            // only from the covers below them (owner 20:42: "The left ones
            // can't go UP to menu/Get Books")
            .focusSection()
            if entries.isEmpty {
                empty
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 60) {
                        ForEach(entries) { entry in
                            VStack(alignment: .leading, spacing: 16) {
                                Button {
                                    chose(entry)
                                } label: {
                                    LibraryCover(entry: entry)
                                }
                                .buttonStyle(.card)
                                .focused($focused, equals: entry.id)
                                // held: the book's menu (the press let go
                                // after it chooses nothing - the library is
                                // disabled under the menu)
                                .simultaneousGesture(LongPressGesture(minimumDuration: LibraryView.holdSeconds)
                                    .onEnded { _ in
                                        held(entry)
                                    })
                                Text(covers.title(of: entry))
                                    .font(.caption)
                                    .lineLimit(2)
                                    .foregroundStyle(entry.available ? .primary : .secondary)
                            }
                        }
                    }
                    .padding(.vertical, 40)
                }
                // the covers are one focus section: focus coming into it
                // (Down from the buttons) goes to the cover it left
                .focusSection()
                .defaultFocus($focused, lastCover, priority: .userInitiated)
            }
        }
        .padding(80)
        .onAppear {
            debugLog("library: shown - " + LibraryView.title(shown, entries))
            covers.want(entries)
        }
        .onChange(of: entries) { _, now in
            covers.want(now)
        }
        .onChange(of: focused) { _, now in
            if let now, now != LibraryMenu.menuButton {
                lastCover = now
            }
        }
        .onChange(of: menu.isOpen) { _, open in
            // the menu closed: the focus back on the book it was for
            if !open, menu.lastBook == LibraryMenu.menuButton ||
                entries.contains(where: { $0.id == menu.lastBook }) {
                focused = menu.lastBook
            }
        }
        .onPlayPauseCommand {
            debugLog("remote: Play / Pause - nothing to play in the library")
        }
        .task {
            try? await Task.sleep(nanoseconds: LibraryView.lookingSeconds * 1_000_000_000)
            lookedLongEnough = true
        }
        // a web library shown: its list asked for, again every minute until
        // it comes (nothing for BookManager's; a new task when the library
        // shown changes)
        .task(id: shown) {
            while !Task.isCancelled {
                library.lookShown()
                try? await Task.sleep(nanoseconds: LibraryView.lookAgainSeconds * 1_000_000_000)
            }
        }
    }

    /// The empty library: while BookManager is looked for, or its books (or
    /// a web library's list) asked for, a spinner and what is happening;
    /// else what to do - the BookManagers found, or why the web library did
    /// not answer - and Select Library.
    private var empty: some View {
        VStack(spacing: 30) {
            Spacer()
            if let busy = busyText {
                ProgressView()
                    .scaleEffect(1.5)
                    .padding(.bottom, 20)
                Text(busy)
                    .font(.title3)
                    .multilineTextAlignment(.center)
            } else if settings.shownLibrary == Libraries.bookManagerId {
                Text("No books yet")
                    .font(.title)
                Text("Books come from BookManager on your computer, on the same network.")
                    .foregroundStyle(.secondary)
                Text(managersText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                Text("No books yet")
                    .font(.title)
                Text(webText)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            Button("Select Library") {
                selectLibrary()
            }
            .padding(.top, 20)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    /// What the empty library is busy with: a paired BookManager's books
    /// being asked for, or (in the first seconds) BookManager being looked
    /// for; nil when it is not busy.
    private var busyText: String? {
        let waiting = library.shownWaitingFor
        if !waiting.isEmpty {
            return "Getting the books from " + waiting.joined(separator: ", ") + "..."
        }
        guard settings.shownLibrary == Libraries.bookManagerId else { return nil }
        if link.managers.isEmpty, !lookedLongEnough {
            return "Looking for BookManager on this network..."
        }
        return nil
    }

    /// What the link has found, a BookManager a line.
    private var managersText: String {
        if link.managers.isEmpty {
            return "Looking for BookManager on this network..."
        }
        return link.managers.map { peer in
            peer.name + " - " + peer.host + ":" + String(peer.port) +
                (link.isPaired(peer) ? " (paired)" : " (not paired yet)")
        }
        .joined(separator: "\n")
    }

    /// A web library shown with no books: why ("" not asked yet).
    private var webText: String {
        let shown = settings.shownLibrary
        let name = Libraries.name(shown)
        if let why = library.webWhy[shown] {
            return "The " + name + " library could not be reached (" + why + ").\n" +
                "Check this Apple TV's internet connection - it is asked again every minute."
        }
        if library.webReachable.contains(shown) {
            return "The " + name + " library has no books yet."
        }
        return "The " + name + " library will be asked for its books."
    }

    /// The library's title: its name, how many books can be read, and how
    /// many not.
    /// - Parameters:
    ///   - shown: the library shown.
    ///   - entries: the books.
    /// - Returns: "BookManager - 12 books available (3 unavailable)".
    private static func title(_ shown: String, _ entries: [LibraryEntry]) -> String {
        let name = Libraries.name(shown)
        if entries.isEmpty {
            return name + " - no books yet"
        }
        let available = entries.filter(\.available).count
        var text = name + " - \(available) book" + (available == 1 ? "" : "s") + " available"
        if available < entries.count {
            text += " (\(entries.count - available) unavailable)"
        }
        return text
    }

    /// Select Library: the libraries.
    private func selectLibrary() {
        guard !menu.isOpen, !chooser.isOpen, !link.panelOpen else { return }
        chooser.open()
    }

    /// Select held on a cover: its menu.
    /// - Parameter entry: the book.
    private func held(_ entry: LibraryEntry) {
        guard !menu.isOpen, !chooser.isOpen, !link.panelOpen else { return }
        debugLog("library: held " + entry.book.fileName)
        menu.open(for: entry)
    }

    /// The books in the library's order: Recent (opened here last first,
    /// the others after by title), Title, or Author (then title).
    /// - Parameters:
    ///   - entries: the books (by title).
    ///   - sort: the order.
    ///   - covers: the titles and authors known.
    /// - Returns: the books in that order.
    private static func ordered(_ entries: [LibraryEntry], _ sort: LibrarySort,
                                _ covers: CoverStore) -> [LibraryEntry] {
        let titled = entries.map { (entry: $0, title: covers.title(of: $0)) }
        func byTitle(_ a: (entry: LibraryEntry, title: String), _ b: (entry: LibraryEntry, title: String)) -> Bool {
            a.title.localizedStandardCompare(b.title) == .orderedAscending
        }
        switch sort {
        case .title:
            return titled.sorted(by: byTitle).map { $0.entry }
        case .author:
            return titled.sorted { a, b in
                let first = covers.meta[a.entry.id]?.author ?? ""
                let second = covers.meta[b.entry.id]?.author ?? ""
                if first != second {
                    // a book with no author known after the others
                    if first.isEmpty || second.isEmpty {
                        return !first.isEmpty
                    }
                    return first.localizedStandardCompare(second) == .orderedAscending
                }
                return byTitle(a, b)
            }
            .map { $0.entry }
        case .recent:
            // when any copy of the book was opened (its identity - zip 41)
            let opened = BookModel.openedTimes()
            let times = Dictionary(titled.map { ($0.entry.id, BookModel.openedTime(of: $0.entry, opened)) },
                                   uniquingKeysWith: { first, _ in first })
            return titled.sorted { a, b in
                let first = times[a.entry.id] ?? 0
                let second = times[b.entry.id] ?? 0
                if first != second {
                    return first > second
                }
                return byTitle(a, b)
            }
            .map { $0.entry }
        }
    }

    /// A cover chosen: the book opens (not when it is unavailable, or
    /// cannot be read; not just after its menu closed - the press let go).
    /// - Parameter entry: the book.
    private func chose(_ entry: LibraryEntry) {
        guard !menu.isOpen, !chooser.isOpen, Date().timeIntervalSince(menu.closedAt) > 0.7,
              Date().timeIntervalSince(chooser.closedAt) > 0.7 else { return }
        if let problem = covers.meta[entry.id]?.problem, !problem.isEmpty {
            debugLog("library: chose " + entry.book.fileName + " - " + problem)
            return
        }
        guard entry.available else {
            debugLog("library: chose " + entry.book.fileName + " - unavailable (" +
                (entry.isWeb ? "its library's list has not come" : "its BookManager is away") + ")")
            return
        }
        debugLog("library: chose " + entry.book.fileName)
        BookModel.shared.open(entry)
    }
}

/// One book in the library: its cover picture (the package's, once read),
/// else its title on a plain cover; faint with "Unavailable" over it while
/// its BookManager is away (or its web library's list has not come);
/// "Cannot be read" when the book says so
/// (copy-protected ...).
struct LibraryCover: View {
    /// The book.
    let entry: LibraryEntry
    /// The covers.
    private let covers = CoverStore.shared

    /// The cover, 2 : 3.
    var body: some View {
        // a book's cover is about 2 : 3; the picture fills it
        Color.clear
            .aspectRatio(2.0 / 3.0, contentMode: .fit)
            .overlay {
                ZStack {
                    if let picture = covers.image(entry.id) {
                        Image(uiImage: picture)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        LinearGradient(colors: [Color(white: 0.30), Color(white: 0.18)], startPoint: .top,
                                       endPoint: .bottom)
                        Text(covers.title(of: entry))
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white)
                            .padding(24)
                    }
                    if let problem = covers.meta[entry.id]?.problem, !problem.isEmpty {
                        Color.black.opacity(0.6)
                        Text("Cannot be read here")
                            .font(.callout)
                            .bold()
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white)
                            .padding(16)
                    } else if !entry.available {
                        Color.black.opacity(0.55)
                        Text("Unavailable")
                            .font(.callout)
                            .bold()
                            .foregroundStyle(.white)
                    }
                }
            }
            .clipped()
    }
}

#Preview {
    LibraryView()
}
