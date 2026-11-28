// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation

/// One entry of a book's contents.
nonisolated struct TocEntry: Sendable, Equatable {
    /// Its title as the contents give it.
    var title: String
    /// The document it points at, its path in the ZIP.
    var path: String
    /// The element it points at in that document ("" = its start).
    var fragment: String
    /// Its depth (0 = the top).
    var level: Int
}

/// A book's contents: EPUB 3's navigation document (its nav of
/// epub:type toc), else EPUB 2's NCX. Any thread.
nonisolated enum BookContents {
    /// The book's contents (empty when it has none, or they cannot be
    /// read).
    /// - Parameters:
    ///   - zip: the book.
    ///   - package: its package.
    /// - Returns: the entries, in order.
    static func read(_ zip: ZipArchive, _ package: EpubPackage) async -> [TocEntry] {
        if !package.navPath.isEmpty, let data = try? await zip.data(package.navPath) {
            let reader = NavReader(folder: EpubPackage.folder(of: package.navPath))
            let parser = XMLParser(data: XHTMLText.xmlSafe(data))
            parser.delegate = reader
            parser.parse()
            if !reader.entries.isEmpty {
                return reader.entries
            }
        }
        if !package.ncxPath.isEmpty, let data = try? await zip.data(package.ncxPath) {
            let reader = NcxReader(folder: EpubPackage.folder(of: package.ncxPath))
            let parser = XMLParser(data: data)
            parser.delegate = reader
            parser.parse()
            return reader.entries
        }
        return []
    }

    /// A href split into its path (resolved against `folder`) and its
    /// fragment.
    /// - Parameters:
    ///   - href: as written.
    ///   - folder: the folder it is relative to.
    /// - Returns: the path and the fragment.
    static func split(_ href: String, in folder: String) -> (String, String) {
        var fragment = ""
        if let hash = href.firstIndex(of: "#") {
            fragment = String(href[href.index(after: hash)...])
        }
        return (EpubPackage.resolve(href, in: folder), fragment)
    }

    /// The local name of an element, lower case.
    /// - Parameter name: as read.
    /// - Returns: the local name.
    static func local(_ name: String) -> String {
        if let colon = name.lastIndex(of: ":") {
            return String(name[name.index(after: colon)...]).lowercased()
        }
        return name.lowercased()
    }
}

/// Reads EPUB 3's navigation document: the a elements of the nav whose
/// epub:type is toc, their depth by the ol elements around them.
nonisolated private final class NavReader: NSObject, XMLParserDelegate {
    /// The document's folder in the ZIP.
    let folder: String
    /// The entries read.
    var entries: [TocEntry] = []
    /// Inside the toc nav.
    private var inToc = false
    /// The ol depth inside it.
    private var depth = 0
    /// The a being read: its href ("" = none).
    private var href = ""
    /// Its text so far.
    private var text = ""

    /// A reader for the document in `folder`.
    /// - Parameter folder: its folder in the ZIP.
    init(folder: String) {
        self.folder = folder
    }

    /// An element starts.
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let name = BookContents.local(elementName)
        if name == "nav", (attributeDict["epub:type"] ?? "").contains("toc") {
            inToc = true
            depth = 0
        } else if inToc, name == "ol" {
            depth += 1
        } else if inToc, name == "a" {
            href = attributeDict["href"] ?? ""
            text = ""
        }
    }

    /// Text inside an element.
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if !href.isEmpty {
            text += string
        }
    }

    /// An element ends.
    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        let name = BookContents.local(elementName)
        if inToc, name == "a", !href.isEmpty {
            let (path, fragment) = BookContents.split(href, in: folder)
            let title = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            if !title.isEmpty {
                entries.append(TocEntry(title: title, path: path, fragment: fragment, level: max(depth - 1, 0)))
            }
            href = ""
        } else if inToc, name == "ol" {
            depth -= 1
        } else if name == "nav" {
            inToc = false
        }
    }
}

/// Reads EPUB 2's NCX: each navPoint's label and content src, its depth by
/// the navPoints around it.
nonisolated private final class NcxReader: NSObject, XMLParserDelegate {
    /// The NCX's folder in the ZIP.
    let folder: String
    /// The entries read.
    var entries: [TocEntry] = []
    /// The navPoint depth.
    private var depth = 0
    /// Inside a navLabel's text.
    private var inText = false
    /// The label read for the navPoints open, the innermost last.
    private var labels: [String] = []

    /// A reader for the NCX in `folder`.
    /// - Parameter folder: its folder in the ZIP.
    init(folder: String) {
        self.folder = folder
    }

    /// An element starts.
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        switch BookContents.local(elementName) {
        case "navpoint":
            depth += 1
            labels.append("")
        case "text":
            inText = !labels.isEmpty
        case "content":
            guard let src = attributeDict["src"], let label = labels.last else { return }
            let (path, fragment) = BookContents.split(src, in: folder)
            let title = label.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            if !title.isEmpty {
                entries.append(TocEntry(title: title, path: path, fragment: fragment, level: max(depth - 1, 0)))
            }
        default:
            break
        }
    }

    /// Text inside an element.
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inText, !labels.isEmpty {
            labels[labels.count - 1] += string
        }
    }

    /// An element ends.
    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        switch BookContents.local(elementName) {
        case "navpoint":
            depth -= 1
            if !labels.isEmpty {
                labels.removeLast()
            }
        case "text":
            inText = false
        default:
            break
        }
    }
}
