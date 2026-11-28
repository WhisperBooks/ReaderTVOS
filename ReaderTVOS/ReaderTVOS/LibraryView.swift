// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI

/// The library: BookManager's books as a grid of covers (titles for now -
/// the covers come when the book itself is read, step 3), faint and marked
/// "Unavailable" while their BookManager is away. Its title counts them as
/// the other readers' does ("Library - 12 books available (3
/// unavailable)"). With no books: what to do, and the BookManagers found.
/// Get books from BookManager opens the link panel.
struct LibraryView: View {
    /// The link: the BookManagers heard.
    private let link = LinkModel.shared
    /// BookManager's books.
    private let library = StreamLibrary.shared
    /// Their covers, titles and authors.
    private let covers = CoverStore.shared

    /// Five covers a row.
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 48), count: 5)
    /// The first seconds after the start are over: with nothing found by
    /// then, the library stops saying it is looking.
    @State private var lookedLongEnough = false

    /// How long the empty library says it is looking for BookManager before
    /// it says there are no books, seconds.
    private static let lookingSeconds: UInt64 = 15

    /// The title row, then the grid or the empty library.
    var body: some View {
        let entries = library.entries
        VStack(alignment: .leading, spacing: 40) {
            HStack(alignment: .firstTextBaseline, spacing: 40) {
                Text(LibraryView.title(entries))
                    .font(.title2)
                    .bold()
                // the books kept from before are shown while BookManager's
                // list is asked for: a spinner says so
                if !entries.isEmpty, !library.waitingFor.isEmpty {
                    ProgressView()
                }
                Spacer()
                if !entries.isEmpty {
                    Button("Get books from BookManager") {
                        getBooks()
                    }
                }
                Text("epubunum " + Version.text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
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
                                Text(covers.title(of: entry))
                                    .font(.caption)
                                    .lineLimit(2)
                                    .foregroundStyle(entry.available ? .primary : .secondary)
                            }
                        }
                    }
                    .padding(.vertical, 40)
                }
            }
        }
        .padding(80)
        .onAppear {
            debugLog("library: shown - " + LibraryView.title(entries))
            covers.want(entries)
        }
        .onChange(of: entries) { _, now in
            covers.want(now)
        }
        .onPlayPauseCommand {
            debugLog("remote: Play / Pause - nothing to play in the library")
        }
        .task {
            try? await Task.sleep(nanoseconds: LibraryView.lookingSeconds * 1_000_000_000)
            lookedLongEnough = true
        }
    }

    /// The empty library: while BookManager is looked for, or its books
    /// asked for, a spinner and what is happening; else what to do, the
    /// BookManagers found, the button.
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
            } else {
                Text("No books yet")
                    .font(.title)
                Text("Books come from BookManager on your computer, on the same network.")
                    .foregroundStyle(.secondary)
                Text(managersText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Button("Get books from BookManager") {
                getBooks()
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
        let waiting = library.waitingFor
        if !waiting.isEmpty {
            return "Getting the books from " + waiting.joined(separator: ", ") + "..."
        }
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

    /// The library's title: how many books can be read, and how many not.
    /// - Parameter entries: the books.
    /// - Returns: "Library - 12 books available (3 unavailable)".
    private static func title(_ entries: [LibraryEntry]) -> String {
        if entries.isEmpty {
            return "Library - no books yet"
        }
        let available = entries.filter(\.available).count
        var text = "Library - \(available) book" + (available == 1 ? "" : "s") + " available"
        if available < entries.count {
            text += " (\(entries.count - available) unavailable)"
        }
        return text
    }

    /// Get books from BookManager: the link panel.
    private func getBooks() {
        debugLog("library: Get books from BookManager chosen")
        link.openPanel()
    }

    /// A cover chosen: the book opens (not when it is unavailable, or
    /// cannot be read).
    /// - Parameter entry: the book.
    private func chose(_ entry: LibraryEntry) {
        if let problem = covers.meta[entry.id]?.problem, !problem.isEmpty {
            debugLog("library: chose " + entry.book.fileName + " - " + problem)
            return
        }
        guard entry.available else {
            debugLog("library: chose " + entry.book.fileName + " - unavailable (its BookManager is away)")
            return
        }
        debugLog("library: chose " + entry.book.fileName)
        BookModel.shared.open(entry)
    }
}

/// One book in the library: its cover picture (the package's, once read),
/// else its title on a plain cover; faint with "Unavailable" over it while
/// its BookManager is away; "Cannot be read" when the book says so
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
