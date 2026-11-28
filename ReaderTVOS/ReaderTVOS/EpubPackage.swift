// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation

/// An EPUB's package, as far as the library needs it so far: the title,
/// the author, the identifier, where the cover picture is, the reading
/// order - read from META-INF/container.xml and the package document
/// (the OPF). A copy-protected book is told apart here (META-INF/rights.xml,
/// or an encryption.xml that encrypts more than fonts) and refused. Any
/// thread.
nonisolated struct EpubPackage: Sendable {
    /// One item of the manifest.
    struct Item: Sendable {
        /// Its id.
        var id: String
        /// Its path in the ZIP (made from the OPF's folder and its href).
        var path: String
        /// Its media type ("application/xhtml+xml", "image/jpeg").
        var mediaType: String
        /// Its properties ("cover-image", "nav").
        var properties: String
        /// Its media overlay's item id ("" = none).
        var mediaOverlay: String
    }

    /// The package document's path in the ZIP.
    var opfPath = ""
    /// dc:title ("" = none).
    var title = ""
    /// dc:creator, the first ("" = none).
    var author = ""
    /// dc:identifier, the package's unique one ("" = none).
    var identifier = ""
    /// The manifest, by id.
    var items: [String: Item] = [:]
    /// The reading order: the items' ids.
    var spine: [String] = []
    /// The cover picture's path in the ZIP ("" = none found).
    var coverPath = ""
    /// EPUB 3's navigation document's path ("" = none).
    var navPath = ""
    /// EPUB 2's NCX's path ("" = none).
    var ncxPath = ""

    /// Fonts may be obfuscated (both ways the specifications have); any
    /// other encryption is copy protection.
    private static let fontAlgorithms = ["http://www.idpf.org/2008/embedding", "http://ns.adobe.com/pdf/enc#RC"]

    /// Reads the package of the book in `zip`.
    /// - Parameter zip: the book.
    /// - Returns: the package.
    /// - Throws: BookError when there is no package, or the book is
    ///   copy-protected.
    static func read(_ zip: ZipArchive) async throws -> EpubPackage {
        if zip.entries["META-INF/rights.xml"] != nil {
            throw BookError(text: "copy-protected (it has rights.xml): this book cannot be read here")
        }
        if zip.entries["META-INF/encryption.xml"] != nil {
            let encryption = try await zip.data("META-INF/encryption.xml")
            let parser = AlgorithmParser()
            parser.parse(encryption)
            if parser.algorithms.contains(where: { !fontAlgorithms.contains($0) }) {
                throw BookError(text: "copy-protected (encrypted): this book cannot be read here")
            }
        }
        let container = try await zip.data("META-INF/container.xml")
        let rootParser = RootfileParser()
        rootParser.parse(container)
        guard !rootParser.path.isEmpty else { throw BookError(text: "no package (container.xml names none)") }
        var package = EpubPackage()
        package.opfPath = rootParser.path
        let opf = try await zip.data(rootParser.path)
        let opfParser = OPFParser(folder: EpubPackage.folder(of: rootParser.path))
        opfParser.parse(opf)
        package.title = opfParser.title.trimmingCharacters(in: .whitespacesAndNewlines)
        // ("Andy Weir;" - a list's punctuation left in by some books)
        package.author = opfParser.author.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines
            .union(CharacterSet(charactersIn: ";,")))
        package.identifier = opfParser.identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        package.items = opfParser.items
        package.spine = opfParser.spine
        package.coverPath = package.findCover(coverId: opfParser.coverId)
        package.navPath = package.items.values.first(where: {
            $0.properties.split(separator: " ").contains("nav")
        })?.path ?? ""
        if let ncx = package.items[opfParser.tocId] {
            package.ncxPath = ncx.path
        } else if let ncx = package.items.values.first(where: { $0.mediaType == "application/x-dtbncx+xml" }) {
            package.ncxPath = ncx.path
        }
        return package
    }

    /// The cover picture: the item marked cover-image (EPUB 3), else the one
    /// the meta "cover" names (EPUB 2), else a picture whose id or name says
    /// cover.
    /// - Parameter coverId: the meta "cover"'s content.
    /// - Returns: its path, or "".
    private func findCover(coverId: String) -> String {
        if let item = items.values.first(where: { $0.properties.split(separator: " ").contains("cover-image") }) {
            return item.path
        }
        if !coverId.isEmpty, let item = items[coverId], item.mediaType.hasPrefix("image/") {
            return item.path
        }
        let pictures = items.values.filter { $0.mediaType.hasPrefix("image/") }
        if let item = pictures.first(where: { $0.id.lowercased().contains("cover") || $0.path.lowercased().contains("cover") }) {
            return item.path
        }
        return ""
    }

    /// The folder part of a path in the ZIP ("OEBPS/" of "OEBPS/content.opf").
    /// - Parameter path: the path.
    /// - Returns: the folder with its "/", or "".
    static func folder(of path: String) -> String {
        guard let slash = path.lastIndex(of: "/") else { return "" }
        return String(path[...slash])
    }

    /// An href resolved against a folder in the ZIP: %XX decoded, "./" and
    /// "../" taken out, the fragment dropped.
    /// - Parameters:
    ///   - href: the href as written.
    ///   - folder: the folder it is relative to.
    /// - Returns: the path in the ZIP.
    static func resolve(_ href: String, in folder: String) -> String {
        var text = href
        if let hash = text.firstIndex(of: "#") {
            text = String(text[..<hash])
        }
        text = text.removingPercentEncoding ?? text
        var parts = folder.split(separator: "/").map(String.init)
        for part in text.split(separator: "/", omittingEmptySubsequences: false).map(String.init) {
            if part == "." || part.isEmpty {
                continue
            }
            if part == ".." {
                if !parts.isEmpty {
                    parts.removeLast()
                }
                continue
            }
            parts.append(part)
        }
        return parts.joined(separator: "/")
    }
}

/// A local name: the part after any prefix ("title" of "dc:title").
/// - Parameter name: the element's name.
/// - Returns: the local name.
nonisolated private func localName(_ name: String) -> String {
    if let colon = name.lastIndex(of: ":") {
        return String(name[name.index(after: colon)...])
    }
    return name
}

/// Reads container.xml's first rootfile.
nonisolated private final class RootfileParser: NSObject, XMLParserDelegate {
    /// The package document's path ("" = none).
    var path = ""

    /// Parses the document.
    /// - Parameter data: the XML.
    func parse(_ data: Data) {
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
    }

    /// An element starts: the first rootfile's full-path is kept.
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        if path.isEmpty, localName(elementName) == "rootfile", let full = attributeDict["full-path"] {
            path = full
        }
    }
}

/// Reads encryption.xml's algorithms.
nonisolated private final class AlgorithmParser: NSObject, XMLParserDelegate {
    /// Every EncryptionMethod's Algorithm.
    var algorithms: [String] = []

    /// Parses the document.
    /// - Parameter data: the XML.
    func parse(_ data: Data) {
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
    }

    /// An element starts: an EncryptionMethod's algorithm is kept.
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        if localName(elementName) == "EncryptionMethod", let algorithm = attributeDict["Algorithm"] {
            algorithms.append(algorithm)
        }
    }
}

/// Reads the package document: the metadata the library needs, the
/// manifest, the spine.
nonisolated private final class OPFParser: NSObject, XMLParserDelegate {
    /// The OPF's folder in the ZIP (hrefs are relative to it).
    let folder: String
    /// dc:title.
    var title = ""
    /// The first dc:creator.
    var author = ""
    /// dc:identifier (the unique-identifier one when it says, else the
    /// first).
    var identifier = ""
    /// The meta "cover"'s content (EPUB 2).
    var coverId = ""
    /// The manifest, by id.
    var items: [String: EpubPackage.Item] = [:]
    /// The spine's idrefs.
    var spine: [String] = []
    /// The spine's toc attribute: the NCX's item id (EPUB 2).
    var tocId = ""
    /// The package's unique-identifier attribute.
    private var uniqueId = ""
    /// The element whose text is being read ("title", "creator",
    /// "identifier"; "" = none).
    private var reading = ""
    /// The identifier being read is the unique one.
    private var readingUnique = false
    /// The text read so far.
    private var text = ""

    /// A parser for the OPF in `folder`.
    /// - Parameter folder: the OPF's folder in the ZIP.
    init(folder: String) {
        self.folder = folder
    }

    /// Parses the document.
    /// - Parameter data: the XML.
    func parse(_ data: Data) {
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
    }

    /// An element starts.
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        switch localName(elementName) {
        case "package":
            uniqueId = attributeDict["unique-identifier"] ?? ""
        case "spine":
            tocId = attributeDict["toc"] ?? ""
        case "title" where title.isEmpty:
            reading = "title"
            text = ""
        case "creator" where author.isEmpty:
            reading = "creator"
            text = ""
        case "identifier":
            readingUnique = !uniqueId.isEmpty && attributeDict["id"] == uniqueId
            if identifier.isEmpty || readingUnique {
                reading = "identifier"
                text = ""
            }
        case "meta":
            if attributeDict["name"] == "cover", let content = attributeDict["content"] {
                coverId = content
            }
        case "item":
            guard let id = attributeDict["id"], let href = attributeDict["href"] else { return }
            items[id] = EpubPackage.Item(id: id, path: EpubPackage.resolve(href, in: folder),
                                         mediaType: attributeDict["media-type"] ?? "",
                                         properties: attributeDict["properties"] ?? "",
                                         mediaOverlay: attributeDict["media-overlay"] ?? "")
        case "itemref":
            if let idref = attributeDict["idref"] {
                spine.append(idref)
            }
        default:
            break
        }
    }

    /// Text inside an element.
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if !reading.isEmpty {
            text += string
        }
    }

    /// An element ends: the text read is kept.
    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        guard !reading.isEmpty, localName(elementName) == reading else { return }
        switch reading {
        case "title":
            title = text
        case "creator":
            author = text
        case "identifier":
            identifier = text
        default:
            break
        }
        reading = ""
        readingUnique = false
    }
}
