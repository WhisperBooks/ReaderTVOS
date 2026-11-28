// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation

/// A piece of a block's text and the ids of the elements it is in
/// (EpubBuilder's spans - the media overlay's fragments point at them: a
/// word's, or a sentence's around the words).
nonisolated struct TextSegment: Sendable, Equatable {
    /// The text (white space already made single spaces).
    var text: String
    /// The id of the nearest element with one ("" = none).
    var id: String
    /// Every enclosing element's id, the nearest first (empty = none).
    var ids: [String]

    /// The piece is inside the element `id`.
    /// - Parameter id: an element's id.
    /// - Returns: the answer.
    func isIn(_ id: String) -> Bool {
        !id.isEmpty && ids.contains(id)
    }
}

/// A block of a chapter: a heading, a paragraph, a note.
nonisolated struct TextBlock: Sendable, Equatable, Identifiable {
    /// What kind of block.
    enum Kind: Sendable, Equatable {
        /// h1 - h6 (the level).
        case heading(Int)
        /// A paragraph (and list items, quotes, table cells ...).
        case paragraph
        /// A note: an aside, a footnote or an endnote (shaded on the page).
        case note
    }

    /// Its place in the chapter.
    var id: Int
    /// What kind.
    var kind: Kind
    /// Its text.
    var segments: [TextSegment]

    /// The text in one string.
    var text: String {
        segments.map(\.text).joined()
    }
}

/// A chapter's XHTML made into blocks of text (Foundation's XMLParser; the
/// HTML entities XML does not know are made numeric first). What is not
/// text (scripts, styles, the head) is left out; white space is made
/// single. Any thread.
nonisolated enum XHTMLText {
    /// The named entities books use that XML does not define.
    private static let entities: [String: String] = [
        "nbsp": "#160", "ensp": "#8194", "emsp": "#8195", "thinsp": "#8201", "mdash": "#8212",
        "ndash": "#8211", "lsquo": "#8216", "rsquo": "#8217", "ldquo": "#8220", "rdquo": "#8221",
        "hellip": "#8230", "copy": "#169", "reg": "#174", "trade": "#8482", "deg": "#176", "middot": "#183",
        "laquo": "#171", "raquo": "#187", "eacute": "#233", "egrave": "#232", "agrave": "#224",
        "ccedil": "#231", "ouml": "#246", "uuml": "#252", "auml": "#228", "szlig": "#223", "times": "#215",
        "bull": "#8226", "dagger": "#8224", "Dagger": "#8225", "sect": "#167", "para": "#182",
    ]

    /// XHTML made safe for XMLParser: the HTML entities XML does not know
    /// made numeric (a whole-document pass, only where there is an "&").
    /// - Parameter data: the XHTML.
    /// - Returns: the same, parseable.
    static func xmlSafe(_ data: Data) -> Data {
        var text = String(decoding: data, as: UTF8.self)
        guard text.contains("&") else { return data }
        for (name, number) in entities {
            text = text.replacingOccurrences(of: "&" + name + ";", with: "&" + number + ";")
        }
        return Data(text.utf8)
    }

    /// The blocks of a chapter.
    /// - Parameter data: the XHTML.
    /// - Returns: the blocks, in order.
    static func blocks(_ data: Data) -> [TextBlock] {
        let builder = BlockBuilder()
        let parser = XMLParser(data: xmlSafe(data))
        parser.delegate = builder
        parser.shouldResolveExternalEntities = false
        parser.parse()
        builder.finishBlock()
        if let error = parser.parserError, builder.blocks.isEmpty {
            debugLog("book: a chapter's XHTML not read - \(error.localizedDescription)")
        }
        return builder.blocks
    }
}

/// Builds the blocks while XMLParser reads.
nonisolated private final class BlockBuilder: NSObject, XMLParserDelegate {
    /// An open element: its name and id.
    private struct Open {
        /// The local name, lower case.
        var name: String
        /// Its id ("" = none).
        var id: String
        /// It is a note (aside, footnote, endnote).
        var note: Bool
    }

    /// The blocks made.
    var blocks: [TextBlock] = []
    /// The elements open now.
    private var stack: [Open] = []
    /// The block being made.
    private var segments: [TextSegment] = []
    /// Its kind.
    private var kind: TextBlock.Kind = .paragraph
    /// Inside the head, a script or a style: nothing read.
    private var skipping = 0

    /// Elements that make a block of their own.
    private static let blockNames: Set<String> = [
        "p", "h1", "h2", "h3", "h4", "h5", "h6", "li", "blockquote", "div", "pre", "dd", "dt", "figcaption",
        "td", "th", "section", "aside", "header", "footer", "article", "tr", "caption", "table",
    ]
    /// Elements whose content is not text to read.
    private static let skipNames: Set<String> = ["head", "script", "style", "title"]

    /// The local name of an element, lower case.
    /// - Parameter name: the name as read.
    /// - Returns: the local name.
    private static func local(_ name: String) -> String {
        if let colon = name.lastIndex(of: ":") {
            return String(name[name.index(after: colon)...]).lowercased()
        }
        return name.lowercased()
    }

    /// An element starts.
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let name = BlockBuilder.local(elementName)
        if BlockBuilder.skipNames.contains(name) {
            skipping += 1
        }
        let type = (attributeDict["epub:type"] ?? "") + " " + (attributeDict["class"] ?? "")
        let note = name == "aside" || type.contains("footnote") || type.contains("endnote") ||
            type.contains("rearnote")
        if BlockBuilder.blockNames.contains(name) {
            finishBlock()
            if name.count == 2, name.hasPrefix("h"), let level = Int(name.dropFirst()) {
                kind = .heading(level)
            } else if note || stack.contains(where: \.note) {
                kind = .note
            } else {
                kind = .paragraph
            }
        }
        if name == "br" {
            segments.append(TextSegment(text: "\n", id: currentId(), ids: currentIds()))
        }
        stack.append(Open(name: name, id: attributeDict["id"] ?? "", note: note))
    }

    /// Text inside an element.
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard skipping == 0, !stack.isEmpty else { return }
        segments.append(TextSegment(text: string, id: currentId(), ids: currentIds()))
    }

    /// An element ends.
    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        let name = BlockBuilder.local(elementName)
        if BlockBuilder.blockNames.contains(name) {
            finishBlock()
        }
        if BlockBuilder.skipNames.contains(name), skipping > 0 {
            skipping -= 1
        }
        if !stack.isEmpty {
            stack.removeLast()
        }
    }

    /// The id of the nearest open element that has one.
    /// - Returns: the id, or "".
    private func currentId() -> String {
        stack.last(where: { !$0.id.isEmpty })?.id ?? ""
    }

    /// The ids of every open element that has one, the nearest first.
    /// - Returns: the ids.
    private func currentIds() -> [String] {
        stack.reversed().map(\.id).filter { !$0.isEmpty }
    }

    /// The block being made is finished: white space made single, kept
    /// when it has any text.
    func finishBlock() {
        var cleaned: [TextSegment] = []
        var lastSpace = true
        for segment in segments {
            var out = ""
            for character in segment.text {
                if character == "\n" && segment.text == "\n" {
                    out.append("\n")
                    lastSpace = true
                } else if character.isWhitespace {
                    if !lastSpace {
                        out.append(" ")
                        lastSpace = true
                    }
                } else {
                    out.append(character)
                    lastSpace = false
                }
            }
            if !out.isEmpty {
                if let last = cleaned.last, last.ids == segment.ids {
                    cleaned[cleaned.count - 1].text += out
                } else {
                    cleaned.append(TextSegment(text: out, id: segment.id, ids: segment.ids))
                }
            }
        }
        // no space at the end
        while let last = cleaned.last, last.text.hasSuffix(" ") {
            cleaned[cleaned.count - 1].text.removeLast()
            if cleaned[cleaned.count - 1].text.isEmpty {
                cleaned.removeLast()
            }
        }
        segments = []
        if cleaned.contains(where: { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            blocks.append(TextBlock(id: blocks.count, kind: kind, segments: cleaned))
        }
        kind = .paragraph
    }
}
