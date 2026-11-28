// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation
import TVServices

/// One book of "Continue reading", as the app writes it (the app's
/// TopShelf.swift, TopShelfBook - the same keys).
struct ShelfBook: Decodable {
    /// The book's name in the app's library.
    var id: String
    /// Its title.
    var title: String
    /// Its author ("" = none).
    var author: String
    /// Its cover's file in the shared folder ("" = none).
    var cover: String
}

/// The list the app writes (the app's TopShelfList).
struct ShelfList: Decodable {
    /// The books, the one opened last first.
    var books: [ShelfBook]
}

/// The Top Shelf of epubunum's reader: "Continue reading" - the books
/// opened last on this Apple TV, their covers as posters, from what the app
/// wrote in the App Group's shared folder (group.com.epubunum.reader,
/// Library/Caches/TopShelf/recent.json). Choosing one (or Play on it)
/// opens the app at that book: epubunum-tv://open?book=<its name>. Nothing
/// written yet (or the folder emptied by tvOS) = no shelf.
class ContentProvider: TVTopShelfContentProvider {
    /// The App Group the app writes in.
    private static let group = "group.com.epubunum.reader"

    /// The shelf's content.
    /// - Returns: one section, "Continue reading", or nil when there is no
    ///   book to show.
    override func loadTopShelfContent() async -> (any TVTopShelfContent)? {
        guard let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: ContentProvider.group)?
            .appendingPathComponent("Library/Caches/TopShelf", isDirectory: true),
              let data = try? Data(contentsOf: folder.appendingPathComponent("recent.json")),
              let list = try? JSONDecoder().decode(ShelfList.self, from: data), !list.books.isEmpty else {
            return nil
        }
        var items: [TVTopShelfSectionedItem] = []
        for book in list.books {
            let item = TVTopShelfSectionedItem(identifier: book.id)
            item.title = book.title
            item.imageShape = .poster
            if !book.cover.isEmpty {
                let picture = folder.appendingPathComponent(book.cover)
                item.setImageURL(picture, for: .screenScale1x)
                item.setImageURL(picture, for: .screenScale2x)
            }
            if let address = ContentProvider.address(of: book.id) {
                item.displayAction = TVTopShelfAction(url: address)
                item.playAction = TVTopShelfAction(url: address)
            }
            items.append(item)
        }
        let section = TVTopShelfItemCollection(items: items)
        section.title = "Continue reading"
        return TVTopShelfSectionedContent(sections: [section])
    }

    /// The address that opens the app at a book.
    /// - Parameter id: the book's name.
    /// - Returns: epubunum-tv://open?book=<name>.
    private static func address(of id: String) -> URL? {
        var parts = URLComponents()
        parts.scheme = "epubunum-tv"
        parts.host = "open"
        parts.queryItems = [URLQueryItem(name: "book", value: id)]
        return parts.url
    }
}
