// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation

/// One clip of a media overlay: a fragment of the text and the stretch of
/// audio that reads it.
nonisolated struct OverlayClip: Sendable, Equatable {
    /// The id of the text it reads (the fragment of its text src: "w12").
    var textId: String
    /// The audio's path in the ZIP.
    var audio: String
    /// Where it starts in the audio, seconds.
    var begin: Double
    /// Where it ends, seconds.
    var end: Double
}

/// A chapter's media overlay (EPUB 3's SMIL): its par elements in order,
/// each a text src and an audio src with clipBegin / clipEnd. Any thread.
nonisolated enum MediaOverlay {
    /// The clips of a SMIL document.
    /// - Parameters:
    ///   - data: the SMIL.
    ///   - folder: its folder in the ZIP (the audio's src is relative to it).
    /// - Returns: the clips, in order.
    static func clips(_ data: Data, folder: String) -> [OverlayClip] {
        let reader = SmilReader(folder: folder)
        let parser = XMLParser(data: data)
        parser.delegate = reader
        parser.parse()
        return reader.clips
    }

    /// A SMIL clock value in seconds: "1:02:03.5", "02:03.5", "3.5s",
    /// "3500ms", "0.05h", "1.5min" or a plain number of seconds.
    /// - Parameter text: the value.
    /// - Returns: seconds (0 when it cannot be read).
    static func seconds(_ text: String) -> Double {
        let value = text.trimmingCharacters(in: .whitespaces)
        if value.contains(":") {
            var total = 0.0
            for part in value.split(separator: ":") {
                total = total * 60 + (Double(part) ?? 0)
            }
            return total
        }
        if value.hasSuffix("ms") {
            return (Double(value.dropLast(2)) ?? 0) / 1000
        }
        if value.hasSuffix("min") {
            return (Double(value.dropLast(3)) ?? 0) * 60
        }
        if value.hasSuffix("h") {
            return (Double(value.dropLast()) ?? 0) * 3600
        }
        if value.hasSuffix("s") {
            return Double(value.dropLast()) ?? 0
        }
        return Double(value) ?? 0
    }
}

/// Reads a SMIL document's par elements.
nonisolated private final class SmilReader: NSObject, XMLParserDelegate {
    /// The SMIL's folder in the ZIP.
    let folder: String
    /// The clips read.
    var clips: [OverlayClip] = []
    /// The text id of the par being read ("" = none yet).
    private var textId = ""
    /// Inside a par.
    private var inPar = false

    /// A reader for the SMIL in `folder`.
    /// - Parameter folder: its folder in the ZIP.
    init(folder: String) {
        self.folder = folder
    }

    /// The local name of an element.
    /// - Parameter name: as read.
    /// - Returns: the part after any prefix.
    private static func local(_ name: String) -> String {
        if let colon = name.lastIndex(of: ":") {
            return String(name[name.index(after: colon)...])
        }
        return name
    }

    /// An element starts: a par's text and audio are read.
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        switch SmilReader.local(elementName) {
        case "par":
            inPar = true
            textId = ""
        case "text" where inPar:
            if let src = attributeDict["src"], let hash = src.firstIndex(of: "#") {
                textId = String(src[src.index(after: hash)...])
            }
        case "audio" where inPar:
            guard let src = attributeDict["src"], !textId.isEmpty else { return }
            let begin = MediaOverlay.seconds(attributeDict["clipBegin"] ?? "0")
            let end = MediaOverlay.seconds(attributeDict["clipEnd"] ?? "0")
            clips.append(OverlayClip(textId: textId, audio: EpubPackage.resolve(src, in: folder), begin: begin,
                                     end: max(end, begin)))
        default:
            break
        }
    }

    /// An element ends.
    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        if SmilReader.local(elementName) == "par" {
            inPar = false
        }
    }
}
